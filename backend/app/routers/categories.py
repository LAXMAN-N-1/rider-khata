import re
from uuid import UUID

from fastapi import APIRouter, Depends, Response, status
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.category import SpendCategoryModel
from app.models.user import User
from app.schemas.category import CategoryCreate, CategoryOut
from app.services.categories import list_active_categories

router = APIRouter(prefix="/categories", tags=["categories"])

_NON_SLUG_RE = re.compile(r"[^a-z0-9]+")


def _to_category_out(row: SpendCategoryModel) -> CategoryOut:
    return CategoryOut(
        id=row.id,
        slug=row.slug,
        name=row.name,
        icon=row.icon,
        color=row.color,
        sort_order=row.sort_order,
        is_default=row.user_id is None,
        created_at=row.created_at,
    )


@router.get("", response_model=list[CategoryOut])
def get_categories(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[CategoryOut]:
    """List system default categories plus the user's custom spend categories."""
    rows = list_active_categories(db, current_user.id)
    return [_to_category_out(row) for row in rows]


@router.post("", response_model=CategoryOut, status_code=status.HTTP_201_CREATED)
def create_custom_category(
    payload: CategoryCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> CategoryOut:
    """Create a custom spend category for the authenticated rider."""
    slug = payload.slug or _NON_SLUG_RE.sub("_", payload.name.lower()).strip("_")
    if not slug:
        slug = "custom"

    existing = db.scalar(
        select(SpendCategoryModel).where(
            SpendCategoryModel.slug == slug,
            or_(
                SpendCategoryModel.user_id.is_(None),
                SpendCategoryModel.user_id == current_user.id,
            ),
        )
    )
    if existing is not None:
        if existing.user_id == current_user.id and not existing.is_active:
            existing.is_active = True
            existing.name = payload.name
            existing.icon = payload.icon
            existing.color = payload.color
            existing.sort_order = payload.sort_order
            db.add(existing)
            db.commit()
            db.refresh(existing)
            return _to_category_out(existing)
        raise AppError(
            status_code=status.HTTP_409_CONFLICT,
            detail="Category slug already exists",
            code="category_already_exists",
        )

    cat = SpendCategoryModel(
        user_id=current_user.id,
        slug=slug,
        name=payload.name,
        icon=payload.icon,
        color=payload.color,
        sort_order=payload.sort_order,
        is_active=True,
    )
    db.add(cat)
    db.commit()
    db.refresh(cat)
    return _to_category_out(cat)


@router.delete("/{category_id}", status_code=status.HTTP_204_NO_CONTENT)
def deactivate_custom_category(
    category_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Deactivate a user-owned custom category (system defaults cannot be deleted)."""
    cat = db.scalar(
        select(SpendCategoryModel).where(
            SpendCategoryModel.id == category_id,
            SpendCategoryModel.user_id == current_user.id,
        )
    )
    if cat is None:
        raise AppError(status_code=404, detail="Category not found", code="not_found")
    if cat.is_active:
        cat.is_active = False
        db.add(cat)
        db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
