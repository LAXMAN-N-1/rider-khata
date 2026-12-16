from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Depends, Response, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.constants import MAX_QUICK_ADDS_PER_USER
from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.quick_add import QuickAdd
from app.models.user import User
from app.schemas.quick_add import QuickAddCreate, QuickAddOut, QuickAddUpdate
from app.services.categories import resolve_spend_category
from app.services.crud import get_owned_or_404, soft_delete_owned

router = APIRouter(prefix="/quick-adds", tags=["quick-adds"])


def _ensure_no_duplicate_quick_add(
    db: Session,
    user_id: UUID,
    label: str,
    amount: Decimal,
    category: str,
    *,
    exclude_id: UUID | None = None,
) -> None:
    filters = [
        QuickAdd.user_id == user_id,
        QuickAdd.deleted_at.is_(None),
        func.lower(func.trim(QuickAdd.label)) == label.strip().lower(),
        QuickAdd.amount == amount,
        QuickAdd.category == category,
    ]
    if exclude_id is not None:
        filters.append(QuickAdd.id != exclude_id)
    dup = db.scalar(select(QuickAdd).where(*filters))
    if dup is not None:
        raise AppError(
            status_code=status.HTTP_409_CONFLICT,
            detail="A quick add with this label, amount, and category already exists",
            code="duplicate_quick_add",
        )


@router.get("", response_model=list[QuickAddOut])
def list_quick_adds(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[QuickAddOut]:
    """List active quick-add chips for the authenticated user ordered by sort_order."""
    rows = db.scalars(
        select(QuickAdd)
        .where(QuickAdd.user_id == current_user.id, QuickAdd.deleted_at.is_(None))
        .order_by(QuickAdd.sort_order.asc(), QuickAdd.created_at.asc())
    ).all()
    return [QuickAddOut.model_validate(row) for row in rows]


@router.post("", response_model=QuickAddOut, status_code=status.HTTP_201_CREATED)
def create_quick_add(
    payload: QuickAddCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> QuickAddOut:
    """Create a custom quick-add chip (maximum 8 active, blocking exact duplicates)."""
    count = (
        db.scalar(
            select(func.count())
            .select_from(QuickAdd)
            .where(QuickAdd.user_id == current_user.id, QuickAdd.deleted_at.is_(None))
        )
        or 0
    )
    if count >= MAX_QUICK_ADDS_PER_USER:
        raise AppError(
            status_code=400,
            detail=f"Maximum of {MAX_QUICK_ADDS_PER_USER} quick adds allowed",
            code="quick_add_limit_reached",
        )

    cat = resolve_spend_category(
        db,
        current_user.id,
        slug=payload.category,
        category_id=payload.category_id,
    )
    _ensure_no_duplicate_quick_add(db, current_user.id, payload.label, payload.amount, cat.slug)

    item = QuickAdd(
        user_id=current_user.id,
        label=payload.label,
        amount=payload.amount,
        category=cat.slug,
        category_id=cat.id if cat.user_id is not None else None,
        sort_order=payload.sort_order,
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return QuickAddOut.model_validate(item)


@router.put("/{quick_add_id}", response_model=QuickAddOut)
def update_quick_add(
    quick_add_id: UUID,
    payload: QuickAddUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> QuickAddOut:
    """Update a quick-add chip owned by the authenticated user."""
    item = get_owned_or_404(db, QuickAdd, quick_add_id, current_user.id, "Quick add")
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

    new_label = updates.get("label", item.label)
    new_amount = updates.get("amount", item.amount)
    new_category = updates.get("category", item.category)
    _ensure_no_duplicate_quick_add(
        db,
        current_user.id,
        new_label,
        new_amount,
        new_category,
        exclude_id=item.id,
    )

    for field, value in updates.items():
        setattr(item, field, value)

    db.add(item)
    db.commit()
    db.refresh(item)
    return QuickAddOut.model_validate(item)


@router.delete("/{quick_add_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_quick_add(
    quick_add_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Soft-delete a quick-add chip idempotently (204 if deleted, 404 if not owned)."""
    soft_delete_owned(db, QuickAdd, quick_add_id, current_user.id, "Quick add")
    return Response(status_code=status.HTTP_204_NO_CONTENT)
