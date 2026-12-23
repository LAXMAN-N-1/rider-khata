from datetime import UTC, date, datetime
from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.constants import MAX_DAY_KM, MAX_HOURS_WORKED
from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.income import IncomeEntry
from app.models.user import User
from app.models.vehicle import OdometerReading
from app.schemas.income import IncomeCreate, IncomeListOut, IncomeOut, IncomeUpdate
from app.services.achievements import evaluate_user_achievements
from app.services.crud import get_owned_or_404
from app.services.fuel import get_or_create_primary_vehicle

router = APIRouter(prefix="/income", tags=["income"])


def sync_duty_odometer_readings(db: Session, user_id: UUID, entry: IncomeEntry) -> None:
    """Keep odometer_readings in sync with an IncomeEntry's duty start/end odometer."""
    if entry.odometer_start_km is None and entry.odometer_end_km is None:
        return
    veh = get_or_create_primary_vehicle(db, user_id)
    existing = list(
        db.scalars(
            select(OdometerReading).where(
                OdometerReading.user_id == user_id,
                OdometerReading.income_entry_id == entry.id,
            )
        ).all()
    )
    by_src = {r.source: r for r in existing}

    for src, km_val in (
        ("duty_start", entry.odometer_start_km),
        ("duty_end", entry.odometer_end_km),
    ):
        row = by_src.get(src)
        if km_val is not None:
            if row is None:
                row = OdometerReading(
                    user_id=user_id,
                    vehicle_id=veh.id,
                    reading_date=entry.entry_date,
                    odometer_km=km_val,
                    source=src,
                    income_entry_id=entry.id,
                )
            else:
                row.reading_date = entry.entry_date
                row.odometer_km = km_val
                row.deleted_at = None
            db.add(row)
        elif row is not None and row.deleted_at is None:
            row.deleted_at = datetime.now(UTC)
            db.add(row)


@router.get("", response_model=IncomeListOut)
def list_income(
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> IncomeListOut:
    """List authenticated user's active income entries filtered by optional date range."""
    filters = [
        IncomeEntry.user_id == current_user.id,
        IncomeEntry.deleted_at.is_(None),
    ]
    if from_date is not None:
        filters.append(IncomeEntry.entry_date >= from_date)
    if to_date is not None:
        filters.append(IncomeEntry.entry_date <= to_date)

    total = db.scalar(select(func.count()).select_from(IncomeEntry).where(*filters)) or 0
    rows = db.scalars(
        select(IncomeEntry)
        .where(*filters)
        .order_by(IncomeEntry.entry_date.desc(), IncomeEntry.created_at.desc())
        .limit(limit)
        .offset(offset)
    ).all()

    return IncomeListOut(
        items=[IncomeOut.model_validate(row) for row in rows],
        total=total,
        limit=limit,
        offset=offset,
    )


@router.post("", response_model=IncomeOut, status_code=status.HTTP_201_CREATED)
def create_income(
    payload: IncomeCreate,
    response: Response,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> IncomeOut:
    """Create an income entry, returning 200 with existing row if client_id already exists."""
    if payload.client_id is not None:
        existing = db.scalar(
            select(IncomeEntry).where(
                IncomeEntry.user_id == current_user.id,
                IncomeEntry.client_id == payload.client_id,
            )
        )
        if existing is not None:
            response.status_code = status.HTTP_200_OK
            return IncomeOut.model_validate(existing)

    # One day entry per user and date: replace existing active row instead of inserting a duplicate.
    existing_for_date = db.scalar(
        select(IncomeEntry)
        .where(
            IncomeEntry.user_id == current_user.id,
            IncomeEntry.entry_date == payload.entry_date,
            IncomeEntry.deleted_at.is_(None),
        )
        .order_by(IncomeEntry.updated_at.desc(), IncomeEntry.created_at.desc())
    )
    if existing_for_date is not None:
        existing_for_date.order_earnings = payload.order_earnings
        existing_for_date.incentive = payload.incentive
        existing_for_date.tips = payload.tips
        existing_for_date.orders_count = payload.orders_count
        existing_for_date.hours_worked = payload.hours_worked
        if payload.odometer_start_km is not None:
            existing_for_date.odometer_start_km = payload.odometer_start_km
        if payload.odometer_end_km is not None:
            existing_for_date.odometer_end_km = payload.odometer_end_km
        if payload.duty_started_at is not None:
            existing_for_date.duty_started_at = payload.duty_started_at
        if payload.duty_ended_at is not None:
            existing_for_date.duty_ended_at = payload.duty_ended_at
        existing_for_date.note = payload.note
        db.add(existing_for_date)
        db.flush()
        sync_duty_odometer_readings(db, current_user.id, existing_for_date)
        db.commit()
        db.refresh(existing_for_date)
        evaluate_user_achievements(db, current_user)
        response.status_code = status.HTTP_200_OK
        return IncomeOut.model_validate(existing_for_date)

    entry = IncomeEntry(
        user_id=current_user.id,
        entry_date=payload.entry_date,
        order_earnings=payload.order_earnings,
        incentive=payload.incentive,
        tips=payload.tips,
        orders_count=payload.orders_count,
        hours_worked=payload.hours_worked,
        odometer_start_km=payload.odometer_start_km,
        odometer_end_km=payload.odometer_end_km,
        duty_started_at=payload.duty_started_at,
        duty_ended_at=payload.duty_ended_at,
        note=payload.note,
        client_id=payload.client_id,
    )
    db.add(entry)
    try:
        db.flush()
        sync_duty_odometer_readings(db, current_user.id, entry)
        db.commit()
    except IntegrityError:
        db.rollback()
        if payload.client_id is not None:
            existing = db.scalar(
                select(IncomeEntry).where(
                    IncomeEntry.user_id == current_user.id,
                    IncomeEntry.client_id == payload.client_id,
                )
            )
            if existing is not None:
                response.status_code = status.HTTP_200_OK
                return IncomeOut.model_validate(existing)
        raise
    db.refresh(entry)
    evaluate_user_achievements(db, current_user)
    return IncomeOut.model_validate(entry)


@router.get("/{income_id}", response_model=IncomeOut)
def get_income(
    income_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> IncomeOut:
    """Fetch a single active income entry owned by the authenticated user."""
    entry = get_owned_or_404(db, IncomeEntry, income_id, current_user.id, "Income entry")
    return IncomeOut.model_validate(entry)


@router.put("/{income_id}", response_model=IncomeOut)
def update_income(
    income_id: UUID,
    payload: IncomeUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> IncomeOut:
    """Update an existing income entry owned by the authenticated user."""
    entry = get_owned_or_404(db, IncomeEntry, income_id, current_user.id, "Income entry")

    updates = payload.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(entry, field, value)

    if entry.hours_worked > MAX_HOURS_WORKED:
        raise AppError(
            status_code=422,
            detail=f"Hours worked cannot exceed {MAX_HOURS_WORKED:.0f} hours in a day",
            code="validation_error",
        )
    if (
        entry.order_earnings + entry.incentive + entry.tips <= Decimal("0.00")
        and entry.hours_worked <= Decimal("0.00")
    ):
        raise AppError(
            status_code=422,
            detail="Enter earnings above 0, or log hours worked",
            code="validation_error",
        )
    if entry.odometer_start_km is not None and entry.odometer_end_km is not None:
        if entry.odometer_end_km <= entry.odometer_start_km:
            raise AppError(
                status_code=422,
                detail="End odometer must be greater than start odometer",
                code="validation_error",
            )
        if (entry.odometer_end_km - entry.odometer_start_km) > MAX_DAY_KM:
            raise AppError(
                status_code=422,
                detail=f"Day km cannot exceed {MAX_DAY_KM:.0f} km",
                code="validation_error",
            )

    db.add(entry)
    try:
        db.flush()
        sync_duty_odometer_readings(db, current_user.id, entry)
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise AppError(
            status_code=409,
            detail="Another day entry already exists for that date. Edit that date's entry instead.",
            code="duplicate_day_entry",
        ) from exc
    db.refresh(entry)
    evaluate_user_achievements(db, current_user)
    return IncomeOut.model_validate(entry)


@router.delete("/{income_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_income(
    income_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Soft-delete an income entry (and linked duty odometer snapshots) idempotently."""
    entry = get_owned_or_404(
        db,
        IncomeEntry,
        income_id,
        current_user.id,
        "Income entry",
        include_deleted=True,
    )
    now = datetime.now(UTC)
    if entry.deleted_at is None:
        entry.deleted_at = now
        db.add(entry)
    linked_readings = db.scalars(
        select(OdometerReading).where(
            OdometerReading.user_id == current_user.id,
            OdometerReading.income_entry_id == entry.id,
            OdometerReading.deleted_at.is_(None),
        )
    ).all()
    for rd in linked_readings:
        rd.deleted_at = now
        db.add(rd)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/{income_id}/restore", response_model=IncomeOut)
def restore_income(
    income_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> IncomeOut:
    """Restore a soft-deleted income entry and linked duty odometer snapshots."""
    entry = get_owned_or_404(
        db,
        IncomeEntry,
        income_id,
        current_user.id,
        "Income entry",
        include_deleted=True,
    )
    if entry.deleted_at is not None:
        conflict = db.scalar(
            select(IncomeEntry).where(
                IncomeEntry.user_id == current_user.id,
                IncomeEntry.entry_date == entry.entry_date,
                IncomeEntry.deleted_at.is_(None),
                IncomeEntry.id != entry.id,
            )
        )
        if conflict is not None:
            raise AppError(
                status_code=409,
                detail="This date already has an active day entry.",
                code="duplicate_day_entry",
            )
        entry.deleted_at = None
        db.add(entry)
    linked_readings = db.scalars(
        select(OdometerReading).where(
            OdometerReading.user_id == current_user.id,
            OdometerReading.income_entry_id == entry.id,
            OdometerReading.deleted_at.is_not(None),
        )
    ).all()
    for rd in linked_readings:
        rd.deleted_at = None
        db.add(rd)
    db.commit()
    db.refresh(entry)
    return IncomeOut.model_validate(entry)
