from datetime import UTC, date, datetime
from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.constants import (
    MAX_FUEL_LITRES,
    MIN_FUEL_LITRES,
    today_ist,
)
from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.spend import SpendEntry
from app.models.user import User
from app.models.vehicle import FuelLog, OdometerReading
from app.schemas.fuel import (
    FuelEstimateOut,
    FuelLogCreate,
    FuelLogListOut,
    FuelLogOut,
    FuelLogUpdate,
    FuelMileageSeriesOut,
    FuelPeriod,
    FuelSummaryOut,
    OdometerReadingCreate,
    OdometerReadingOut,
    UnlinkedPetrolSpendListOut,
    VehicleOut,
    VehicleUpdate,
    round_2,
)
from app.schemas.spend import round_money
from app.services.achievements import evaluate_user_achievements
from app.services.crud import get_owned_or_404
from app.services.day_metrics import get_unlinked_petrol_spends
from app.services.fuel import (
    build_fuel_estimate,
    build_fuel_mileage_series,
    build_fuel_summary,
    compute_vehicle_fuel_analytics,
    fuel_log_to_out,
    get_or_create_primary_vehicle,
    resolve_petrol_category,
    resolve_user_vehicle,
    validate_fuel_odometer_sequence,
)

router = APIRouter(tags=["fuel"])


@router.get("/vehicle", response_model=VehicleOut)
def get_vehicle(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> VehicleOut:
    """Return user's active vehicle, creating default 'My bike' on first access."""
    vehicle = get_or_create_primary_vehicle(db, current_user.id)
    db.commit()
    db.refresh(vehicle)
    return VehicleOut.model_validate(vehicle)


@router.put("/vehicle", response_model=VehicleOut)
def update_vehicle(
    payload: VehicleUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> VehicleOut:
    """Update primary vehicle name, fuel type, tank capacity, or initial odometer."""
    vehicle = get_or_create_primary_vehicle(db, current_user.id)
    updates = payload.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(vehicle, field, value)
    db.add(vehicle)
    db.commit()
    db.refresh(vehicle)
    return VehicleOut.model_validate(vehicle)


@router.get("/fuel-logs", response_model=FuelLogListOut)
def list_fuel_logs(
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    vehicle_id: UUID | None = Query(default=None),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FuelLogListOut:
    """List fuel logs with computed segment mileage, distance, and suspicious warnings."""
    vehicle = resolve_user_vehicle(db, current_user.id, vehicle_id)
    all_logs, meta_by_id, _ = compute_vehicle_fuel_analytics(db, current_user.id, vehicle)

    filtered = [
        log
        for log in all_logs
        if (from_date is None or log.log_date >= from_date)
        and (to_date is None or log.log_date <= to_date)
    ]
    filtered.sort(
        key=lambda x: (x.log_date, x.odometer_km, x.created_at),
        reverse=True,
    )
    page = filtered[offset : offset + limit]
    return FuelLogListOut(
        items=[fuel_log_to_out(log, meta_by_id.get(log.id)) for log in page],
        total=len(filtered),
        limit=limit,
        offset=offset,
    )


@router.post("/fuel-logs", response_model=FuelLogOut, status_code=status.HTTP_201_CREATED)
def create_fuel_log(
    payload: FuelLogCreate,
    response: Response,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FuelLogOut:
    """Log a fuel fill and automatically create its linked Petrol spend in a single transaction."""
    vehicle = resolve_user_vehicle(db, current_user.id, payload.vehicle_id)

    if payload.client_id is not None:
        existing = db.scalar(
            select(FuelLog).where(
                FuelLog.user_id == current_user.id,
                FuelLog.client_id == payload.client_id,
            )
        )
        if existing is not None:
            response.status_code = status.HTTP_200_OK
            _, meta_by_id, _ = compute_vehicle_fuel_analytics(db, current_user.id, vehicle)
            return fuel_log_to_out(existing, meta_by_id.get(existing.id))

    validate_fuel_odometer_sequence(
        db,
        current_user.id,
        vehicle.id,
        payload.log_date,
        payload.odometer_km,
        payload.odometer_reset,
    )

    petrol_cat = resolve_petrol_category(db, current_user.id)
    spend_note = payload.note or f"{payload.litres:.2f} L @ {payload.odometer_km:.1f} km"

    if payload.spend_entry_id is not None:
        spend = get_owned_or_404(
            db,
            SpendEntry,
            payload.spend_entry_id,
            current_user.id,
            "Spend entry",
        )
        already_linked = db.scalar(
            select(FuelLog).where(
                FuelLog.user_id == current_user.id,
                FuelLog.spend_entry_id == spend.id,
                FuelLog.deleted_at.is_(None),
            )
        )
        if already_linked is not None:
            raise AppError(
                status_code=status.HTTP_409_CONFLICT,
                detail="This petrol spend is already linked to a fuel log",
                code="spend_already_linked",
            )
        spend.entry_date = payload.log_date
        spend.amount = payload.amount
        spend.note = payload.note or spend.note or spend_note
        db.add(spend)
    else:
        spend = SpendEntry(
            user_id=current_user.id,
            entry_date=payload.log_date,
            amount=payload.amount,
            category=petrol_cat.slug,
            category_id=petrol_cat.id if petrol_cat.user_id is not None else None,
            note=spend_note,
        )
        db.add(spend)
        db.flush()

    log = FuelLog(
        user_id=current_user.id,
        vehicle_id=vehicle.id,
        log_date=payload.log_date,
        odometer_km=payload.odometer_km,
        litres=payload.litres,
        price_per_litre=payload.price_per_litre,
        amount=payload.amount,
        is_full_tank=payload.is_full_tank,
        odometer_reset=payload.odometer_reset,
        spend_entry_id=spend.id,
        note=payload.note,
        pump=payload.pump,
        client_id=payload.client_id,
    )
    db.add(log)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if payload.client_id is not None:
            existing = db.scalar(
                select(FuelLog).where(
                    FuelLog.user_id == current_user.id,
                    FuelLog.client_id == payload.client_id,
                )
            )
            if existing is not None:
                response.status_code = status.HTTP_200_OK
                _, meta_by_id, _ = compute_vehicle_fuel_analytics(db, current_user.id, vehicle)
                return fuel_log_to_out(existing, meta_by_id.get(existing.id))
        raise

    db.refresh(log)
    evaluate_user_achievements(db, current_user)
    _, meta_by_id, _ = compute_vehicle_fuel_analytics(db, current_user.id, vehicle)
    return fuel_log_to_out(log, meta_by_id.get(log.id))


@router.get("/fuel-logs/{log_id}", response_model=FuelLogOut)
def get_fuel_log(
    log_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FuelLogOut:
    log = get_owned_or_404(db, FuelLog, log_id, current_user.id, "Fuel log")
    vehicle = resolve_user_vehicle(db, current_user.id, log.vehicle_id)
    _, meta_by_id, _ = compute_vehicle_fuel_analytics(db, current_user.id, vehicle)
    return fuel_log_to_out(log, meta_by_id.get(log.id))


@router.put("/fuel-logs/{log_id}", response_model=FuelLogOut)
def update_fuel_log(
    log_id: UUID,
    payload: FuelLogUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FuelLogOut:
    """Update a fuel log and keep its linked Petrol spend synced in the same transaction."""
    log = get_owned_or_404(db, FuelLog, log_id, current_user.id, "Fuel log")
    vehicle = resolve_user_vehicle(db, current_user.id, log.vehicle_id)
    updates = payload.model_dump(exclude_unset=True)

    new_date = updates.get("log_date", log.log_date)
    new_odo = updates.get("odometer_km", log.odometer_km)
    new_reset = updates.get("odometer_reset", log.odometer_reset)
    new_litres = updates.get("litres", log.litres)
    new_price = updates.get("price_per_litre", log.price_per_litre)
    new_amount = updates.get("amount", log.amount)

    # Recompute 3rd value if only 1 or 2 of (amount, litres, price) were updated
    if "amount" in updates and "litres" not in updates and new_price > Decimal("0.00"):
        derived = round_2(new_amount / new_price)
        if derived < MIN_FUEL_LITRES or derived > MAX_FUEL_LITRES:
            raise AppError(
                status_code=422,
                detail="Litres must be between 0.5 and 60.0 L",
                code="validation_error",
            )
        new_litres = derived
        updates["litres"] = new_litres
    elif ("litres" in updates or "price_per_litre" in updates) and "amount" not in updates:
        new_amount = round_money(new_litres * new_price)
        updates["amount"] = new_amount

    expected = round_money(new_litres * new_price)
    if abs(new_amount - expected) > Decimal("1.00"):
        raise AppError(
            status_code=422,
            detail=f"Amount ({new_amount}) must match litres × price ({expected}) within ₹1",
            code="validation_error",
        )

    validate_fuel_odometer_sequence(
        db,
        current_user.id,
        vehicle.id,
        new_date,
        new_odo,
        new_reset,
        exclude_log_id=log.id,
    )

    for field, value in updates.items():
        setattr(log, field, value)
    db.add(log)

    if log.spend_entry_id is not None:
        linked_spend = db.scalar(
            select(SpendEntry).where(
                SpendEntry.id == log.spend_entry_id,
                SpendEntry.user_id == current_user.id,
                SpendEntry.deleted_at.is_(None),
            )
        )
        if linked_spend is not None:
            linked_spend.entry_date = log.log_date
            linked_spend.amount = log.amount
            linked_spend.note = log.note or f"{log.litres:.2f} L @ {log.odometer_km:.1f} km"
            db.add(linked_spend)

    db.commit()
    db.refresh(log)
    evaluate_user_achievements(db, current_user)
    _, meta_by_id, _ = compute_vehicle_fuel_analytics(db, current_user.id, vehicle)
    return fuel_log_to_out(log, meta_by_id.get(log.id))


@router.post("/fuel-logs/{log_id}/confirm", response_model=FuelLogOut)
def confirm_fuel_log(
    log_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FuelLogOut:
    """Confirm a suspicious mileage segment so it is included in weighted averages."""
    log = get_owned_or_404(db, FuelLog, log_id, current_user.id, "Fuel log")
    log.mileage_confirmed = True
    db.add(log)
    db.commit()
    db.refresh(log)
    evaluate_user_achievements(db, current_user)
    vehicle = resolve_user_vehicle(db, current_user.id, log.vehicle_id)
    _, meta_by_id, _ = compute_vehicle_fuel_analytics(db, current_user.id, vehicle)
    return fuel_log_to_out(log, meta_by_id.get(log.id))


@router.delete("/fuel-logs/{log_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_fuel_log(
    log_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Soft-delete fuel log and its linked Petrol spend in a single transaction."""
    log = get_owned_or_404(
        db,
        FuelLog,
        log_id,
        current_user.id,
        "Fuel log",
        include_deleted=True,
    )
    now = datetime.now(UTC)
    if log.deleted_at is None:
        log.deleted_at = now
        db.add(log)
    if log.spend_entry_id is not None:
        spend = db.scalar(
            select(SpendEntry).where(
                SpendEntry.id == log.spend_entry_id,
                SpendEntry.user_id == current_user.id,
                SpendEntry.deleted_at.is_(None),
            )
        )
        if spend is not None:
            spend.deleted_at = now
            db.add(spend)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/fuel-logs/{log_id}/restore", response_model=FuelLogOut)
def restore_fuel_log(
    log_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FuelLogOut:
    """Restore a soft-deleted fuel log and its linked Petrol spend in one transaction."""
    log = get_owned_or_404(
        db,
        FuelLog,
        log_id,
        current_user.id,
        "Fuel log",
        include_deleted=True,
    )
    if log.deleted_at is not None:
        log.deleted_at = None
        db.add(log)
    if log.spend_entry_id is not None:
        spend = db.scalar(
            select(SpendEntry).where(
                SpendEntry.id == log.spend_entry_id,
                SpendEntry.user_id == current_user.id,
                SpendEntry.deleted_at.is_not(None),
            )
        )
        if spend is not None:
            spend.deleted_at = None
            db.add(spend)
    db.commit()
    db.refresh(log)
    evaluate_user_achievements(db, current_user)
    vehicle = resolve_user_vehicle(db, current_user.id, log.vehicle_id)
    _, meta_by_id, _ = compute_vehicle_fuel_analytics(db, current_user.id, vehicle)
    return fuel_log_to_out(log, meta_by_id.get(log.id))


@router.get("/fuel/unlinked", response_model=UnlinkedPetrolSpendListOut)
def list_unlinked_petrol(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> UnlinkedPetrolSpendListOut:
    """List Petrol spends that do not yet have linked odometer/litres fuel logs."""
    items = get_unlinked_petrol_spends(db, current_user.id)
    total_amount = round_money(sum((x.amount for x in items), Decimal("0.00")))
    return UnlinkedPetrolSpendListOut(
        items=items,
        total=len(items),
        total_amount=total_amount,
    )


@router.get("/fuel/summary", response_model=FuelSummaryOut)
def get_fuel_summary(
    period: FuelPeriod = Query(default="month"),
    target_date: date | None = Query(default=None, alias="date"),
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    vehicle_id: UUID | None = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FuelSummaryOut:
    ref_date = to_date or target_date or today_ist()
    return build_fuel_summary(
        db,
        current_user.id,
        period,
        ref_date,
        vehicle_id=vehicle_id,
        custom_from=from_date,
        custom_to=to_date,
    )


@router.get("/fuel/mileage", response_model=FuelMileageSeriesOut)
def get_fuel_mileage_series(
    period: FuelPeriod = Query(default="all"),
    target_date: date | None = Query(default=None, alias="date"),
    vehicle_id: UUID | None = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FuelMileageSeriesOut:
    ref_date = target_date or today_ist()
    return build_fuel_mileage_series(
        db,
        current_user.id,
        period,
        ref_date,
        vehicle_id=vehicle_id,
    )


@router.get("/fuel/estimate", response_model=FuelEstimateOut)
def get_fuel_estimate(
    vehicle_id: UUID | None = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FuelEstimateOut:
    return build_fuel_estimate(db, current_user.id, vehicle_id=vehicle_id)


@router.get("/odometer-readings", response_model=list[OdometerReadingOut])
def list_odometer_readings(
    vehicle_id: UUID | None = Query(default=None),
    limit: int = Query(default=30, ge=1, le=200),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[OdometerReadingOut]:
    vehicle = resolve_user_vehicle(db, current_user.id, vehicle_id)
    rows = db.scalars(
        select(OdometerReading)
        .where(
            OdometerReading.user_id == current_user.id,
            OdometerReading.vehicle_id == vehicle.id,
            OdometerReading.deleted_at.is_(None),
        )
        .order_by(OdometerReading.reading_date.desc(), OdometerReading.created_at.desc())
        .limit(limit)
    ).all()
    return [OdometerReadingOut.model_validate(r) for r in rows]


@router.post(
    "/odometer-readings",
    response_model=OdometerReadingOut,
    status_code=status.HTTP_201_CREATED,
)
def create_odometer_reading(
    payload: OdometerReadingCreate,
    response: Response,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> OdometerReadingOut:
    vehicle = resolve_user_vehicle(db, current_user.id, payload.vehicle_id)
    if payload.client_id is not None:
        existing = db.scalar(
            select(OdometerReading).where(
                OdometerReading.user_id == current_user.id,
                OdometerReading.client_id == payload.client_id,
            )
        )
        if existing is not None:
            response.status_code = status.HTTP_200_OK
            return OdometerReadingOut.model_validate(existing)

    reading = OdometerReading(
        user_id=current_user.id,
        vehicle_id=vehicle.id,
        reading_date=payload.reading_date,
        odometer_km=payload.odometer_km,
        client_id=payload.client_id,
    )
    db.add(reading)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if payload.client_id is not None:
            existing = db.scalar(
                select(OdometerReading).where(
                    OdometerReading.user_id == current_user.id,
                    OdometerReading.client_id == payload.client_id,
                )
            )
            if existing is not None:
                response.status_code = status.HTTP_200_OK
                return OdometerReadingOut.model_validate(existing)
        raise
    db.refresh(reading)
    evaluate_user_achievements(db, current_user)
    return OdometerReadingOut.model_validate(reading)
