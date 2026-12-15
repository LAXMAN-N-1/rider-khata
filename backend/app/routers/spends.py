from datetime import date
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.deps import get_current_user
from app.models.spend import SpendEntry
from app.models.user import User
from app.schemas.spend import SpendCreate, SpendListOut, SpendOut, SpendUpdate
from app.services.categories import validate_spend_category
from app.services.crud import get_owned_or_404, soft_delete_owned

router = APIRouter(prefix="/spends", tags=["spends"])


@router.get("", response_model=SpendListOut)
def list_spends(
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    category: str | None = Query(default=None),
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
    if category is not None:
        filters.append(SpendEntry.category == category.strip().lower())

    total = db.scalar(select(func.count()).select_from(SpendEntry).where(*filters)) or 0
    rows = db.scalars(
        select(SpendEntry)
        .where(*filters)
        .order_by(SpendEntry.entry_date.desc(), SpendEntry.created_at.desc())
        .limit(limit)
        .offset(offset)
    ).all()

    return SpendListOut(
        items=[SpendOut.model_validate(row) for row in rows],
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
    if payload.client_id is not None:
        existing = db.scalar(
            select(SpendEntry).where(
                SpendEntry.user_id == current_user.id,
                SpendEntry.client_id == payload.client_id,
            )
        )
        if existing is not None:
            response.status_code = status.HTTP_200_OK
            return SpendOut.model_validate(existing)

    category_slug = validate_spend_category(db, payload.category, current_user.id)

    entry = SpendEntry(
        user_id=current_user.id,
        entry_date=payload.entry_date,
        amount=payload.amount,
        category=category_slug,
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
                return SpendOut.model_validate(existing)
        raise
    db.refresh(entry)
    return SpendOut.model_validate(entry)


@router.get("/{spend_id}", response_model=SpendOut)
def get_spend(
    spend_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendOut:
    """Fetch a single active spend entry owned by the authenticated user."""
    entry = get_owned_or_404(db, SpendEntry, spend_id, current_user.id, "Spend entry")
    return SpendOut.model_validate(entry)


@router.put("/{spend_id}", response_model=SpendOut)
def update_spend(
    spend_id: UUID,
    payload: SpendUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendOut:
    """Update an existing spend entry owned by the authenticated user."""
    entry = get_owned_or_404(db, SpendEntry, spend_id, current_user.id, "Spend entry")

    updates = payload.model_dump(exclude_unset=True)
    if "category" in updates and updates["category"] is not None:
        updates["category"] = validate_spend_category(db, updates["category"], current_user.id)

    for field, value in updates.items():
        setattr(entry, field, value)

    db.add(entry)
    db.commit()
    db.refresh(entry)
    return SpendOut.model_validate(entry)


@router.delete("/{spend_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_spend(
    spend_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Soft-delete a spend entry idempotently (204 if deleted, 404 if not owned)."""
    soft_delete_owned(db, SpendEntry, spend_id, current_user.id, "Spend entry")
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/{spend_id}/restore", response_model=SpendOut)
def restore_spend(
    spend_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendOut:
    """Restore a soft-deleted spend entry (supports persistent Undo)."""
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
        db.commit()
        db.refresh(entry)
    return SpendOut.model_validate(entry)
