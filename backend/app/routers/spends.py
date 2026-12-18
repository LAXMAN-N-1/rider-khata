from datetime import UTC, date, datetime
from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.constants import MAX_FUEL_LITRES, MIN_FUEL_LITRES
from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.spend import SpendEntry
from app.models.user import User
from app.models.vehicle import FuelLog
from app.schemas.fuel import round_2
from app.schemas.spend import SpendCreate, SpendListOut, SpendOut, SpendUpdate
from app.services.categories import (
    build_category_lookup,
    resolve_spend_category,
    spend_to_out,
)
from app.services.crud import get_owned_or_404

router = APIRouter(prefix="/spends", tags=["spends"])


def _fuel_log_map_for_spends(
    db: Session,
    user_id: UUID,
    spend_ids: list[UUID],
) -> dict[UUID, UUID]:
    if not spend_ids:
        return {}
    rows = db.execute(
        select(FuelLog.spend_entry_id, FuelLog.id).where(
            FuelLog.user_id == user_id,
            FuelLog.deleted_at.is_(None),
            FuelLog.spend_entry_id.in_(spend_ids),
        )
    ).all()
    return {spend_id: fuel_id for spend_id, fuel_id in rows if spend_id is not None}


@router.get("", response_model=SpendListOut)
def list_spends(
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    category: str | None = Query(default=None),
    category_id: UUID | None = Query(default=None),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendListOut:
    """List authenticated user's active spend entries filtered by date range and category."""
    filters = [
        SpendEntry.user_id == current_user.id,
        SpendEntry.deleted_at.is_(None),
    ]
    if from_date is not None:
        filters.append(SpendEntry.entry_date >= from_date)
    if to_date is not None:
        filters.append(SpendEntry.entry_date <= to_date)
    if category_id is not None:
        filters.append(SpendEntry.category_id == category_id)
    elif category is not None:
        filters.append(SpendEntry.category == category.strip().lower())

    total = db.scalar(select(func.count()).select_from(SpendEntry).where(*filters)) or 0
    rows = db.scalars(
        select(SpendEntry)
        .where(*filters)
        .order_by(SpendEntry.entry_date.desc(), SpendEntry.created_at.desc())
        .limit(limit)
        .offset(offset)
    ).all()

    by_id, by_slug = build_category_lookup(db, current_user.id)
    fuel_map = _fuel_log_map_for_spends(db, current_user.id, [row.id for row in rows])
    return SpendListOut(
        items=[spend_to_out(row, by_id, by_slug, fuel_log_id=fuel_map.get(row.id)) for row in rows],
        total=total,
        limit=limit,
        offset=offset,
    )


@router.post("", response_model=SpendOut, status_code=status.HTTP_201_CREATED)
def create_spend(
    payload: SpendCreate,
    response: Response,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendOut:
    """Create a spend entry, returning 200 with existing row if client_id already exists."""
    by_id, by_slug = build_category_lookup(db, current_user.id)
    if payload.client_id is not None:
        existing = db.scalar(
            select(SpendEntry).where(
                SpendEntry.user_id == current_user.id,
                SpendEntry.client_id == payload.client_id,
            )
        )
        if existing is not None:
            response.status_code = status.HTTP_200_OK
            return spend_to_out(existing, by_id, by_slug)

    cat = resolve_spend_category(
        db,
        current_user.id,
        slug=payload.category,
        category_id=payload.category_id,
    )

    entry = SpendEntry(
        user_id=current_user.id,
        entry_date=payload.entry_date,
        amount=payload.amount,
        category=cat.slug,
        category_id=cat.id if cat.user_id is not None else None,
        note=payload.note,
        client_id=payload.client_id,
    )
    db.add(entry)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if payload.client_id is not None:
            existing = db.scalar(
                select(SpendEntry).where(
                    SpendEntry.user_id == current_user.id,
                    SpendEntry.client_id == payload.client_id,
                )
            )
            if existing is not None:
                response.status_code = status.HTTP_200_OK
                return spend_to_out(existing, by_id, by_slug)
        raise
    db.refresh(entry)
    return spend_to_out(entry, by_id, by_slug)


@router.get("/{spend_id}", response_model=SpendOut)
def get_spend(
    spend_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendOut:
    """Fetch a single active spend entry owned by the authenticated user."""
    entry = get_owned_or_404(db, SpendEntry, spend_id, current_user.id, "Spend entry")
    by_id, by_slug = build_category_lookup(db, current_user.id)
    fuel_map = _fuel_log_map_for_spends(db, current_user.id, [entry.id])
    return spend_to_out(entry, by_id, by_slug, fuel_log_id=fuel_map.get(entry.id))


@router.put("/{spend_id}", response_model=SpendOut)
def update_spend(
    spend_id: UUID,
    payload: SpendUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendOut:
    """Update an existing spend entry and sync any linked fuel log in one transaction."""
    entry = get_owned_or_404(db, SpendEntry, spend_id, current_user.id, "Spend entry")

    updates = payload.model_dump(exclude_unset=True)
    if ("category" in updates and updates["category"] is not None) or (
        "category_id" in updates and updates["category_id"] is not None
    ):
        cat = resolve_spend_category(
            db,
            current_user.id,
            slug=updates.get("category"),
            category_id=updates.get("category_id"),
        )
        updates["category"] = cat.slug
        updates["category_id"] = cat.id if cat.user_id is not None else None

    for field, value in updates.items():
        setattr(entry, field, value)

    db.add(entry)
    linked_log = db.scalar(
        select(FuelLog).where(
            FuelLog.user_id == current_user.id,
            FuelLog.spend_entry_id == entry.id,
            FuelLog.deleted_at.is_(None),
        )
    )
    if linked_log is not None:
        linked_log.log_date = entry.entry_date
        if "amount" in updates and linked_log.price_per_litre > Decimal("0.00"):
            new_litres = round_2(entry.amount / linked_log.price_per_litre)
            if new_litres < MIN_FUEL_LITRES or new_litres > MAX_FUEL_LITRES:
                raise AppError(
                    status_code=422,
                    detail="Updated amount results in fuel litres outside 0.5–60.0 L; edit the fuel log directly.",
                    code="validation_error",
                )
            linked_log.amount = entry.amount
            linked_log.litres = new_litres
        if "note" in updates:
            linked_log.note = entry.note
        db.add(linked_log)

    db.commit()
    db.refresh(entry)
    by_id, by_slug = build_category_lookup(db, current_user.id)
    return spend_to_out(entry, by_id, by_slug, fuel_log_id=linked_log.id if linked_log else None)


@router.delete("/{spend_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_spend(
    spend_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Soft-delete a spend entry (and linked fuel log) idempotently (204 if deleted, 404 if not owned)."""
    entry = get_owned_or_404(
        db,
        SpendEntry,
        spend_id,
        current_user.id,
        "Spend entry",
        include_deleted=True,
    )
    now = datetime.now(UTC)
    if entry.deleted_at is None:
        entry.deleted_at = now
        db.add(entry)
    linked_log = db.scalar(
        select(FuelLog).where(
            FuelLog.user_id == current_user.id,
            FuelLog.spend_entry_id == entry.id,
            FuelLog.deleted_at.is_(None),
        )
    )
    if linked_log is not None:
        linked_log.deleted_at = now
        db.add(linked_log)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/{spend_id}/restore", response_model=SpendOut)
def restore_spend(
    spend_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendOut:
    """Restore a soft-deleted spend entry and linked fuel log (supports persistent Undo)."""
    entry = get_owned_or_404(
        db,
        SpendEntry,
        spend_id,
        current_user.id,
        "Spend entry",
        include_deleted=True,
    )
    if entry.deleted_at is not None:
        entry.deleted_at = None
        db.add(entry)
    linked_log = db.scalar(
        select(FuelLog).where(
            FuelLog.user_id == current_user.id,
            FuelLog.spend_entry_id == entry.id,
            FuelLog.deleted_at.is_not(None),
        )
    )
    if linked_log is not None:
        linked_log.deleted_at = None
        db.add(linked_log)
    db.commit()
    db.refresh(entry)
    by_id, by_slug = build_category_lookup(db, current_user.id)
    active_log_id = linked_log.id if linked_log is not None else _fuel_log_map_for_spends(
        db, current_user.id, [entry.id]
    ).get(entry.id)
    return spend_to_out(entry, by_id, by_slug, fuel_log_id=active_log_id)


@router.post("/{spend_id}/dismiss-fuel", status_code=status.HTTP_204_NO_CONTENT)
def dismiss_unlinked_fuel_prompt(
    spend_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Dismiss the unlinked-fuel odometer prompt for a petrol spend without deleting the spend."""
    entry = get_owned_or_404(db, SpendEntry, spend_id, current_user.id, "Spend entry")
    if not entry.fuel_unlinked_dismissed:
        entry.fuel_unlinked_dismissed = True
        db.add(entry)
        db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
