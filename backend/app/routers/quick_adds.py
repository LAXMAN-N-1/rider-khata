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
from app.services.categories import validate_spend_category
from app.services.crud import get_owned_or_404, soft_delete_owned

router = APIRouter(prefix="/quick-adds", tags=["quick-adds"])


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
    """Create a custom quick-add chip (maximum 8 active per user)."""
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

    category_slug = validate_spend_category(db, payload.category, current_user.id)

    item = QuickAdd(
        user_id=current_user.id,
        label=payload.label,
        amount=payload.amount,
        category=category_slug,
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
    if "category" in updates and updates["category"] is not None:
        updates["category"] = validate_spend_category(db, updates["category"], current_user.id)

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
