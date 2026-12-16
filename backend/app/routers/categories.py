import re
from datetime import UTC, datetime
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.category import SpendCategoryModel
from app.models.quick_add import QuickAdd
from app.models.spend import SpendEntry
from app.models.user import User
from app.schemas.category import (
    CategoryCreate,
    CategoryOrderUpdate,
    CategoryOut,
    CategoryUpdate,
)
from app.services.categories import list_user_categories, to_category_out

router = APIRouter(prefix="/categories", tags=["categories"])

_NON_SLUG_RE = re.compile(r"[^a-z0-9]+")


def _get_owned_category_or_404(
    db: Session,
    category_id: UUID,
    user_id: UUID,
) -> SpendCategoryModel:
    cat = db.scalar(
        select(SpendCategoryModel).where(
            SpendCategoryModel.id == category_id,
            SpendCategoryModel.user_id == user_id,
        )
    )
    if cat is None:
        raise AppError(status_code=404, detail="Category not found", code="not_found")
    return cat


def _ensure_unique_name(
    db: Session,
    user_id: UUID,
    name: str,
    *,
    exclude_id: UUID | None = None,
) -> None:
    filters = [
        SpendCategoryModel.user_id == user_id,
        func.lower(SpendCategoryModel.name) == name.lower(),
    ]
    if exclude_id is not None:
        filters.append(SpendCategoryModel.id != exclude_id)
    dup = db.scalar(select(SpendCategoryModel).where(*filters))
    if dup is not None:
        raise AppError(
            status_code=status.HTTP_409_CONFLICT,
            detail="A category with this name already exists",
            code="category_name_exists",
        )


def _active_category_count(db: Session, user_id: UUID) -> int:
    return (
        db.scalar(
            select(func.count())
            .select_from(SpendCategoryModel)
            .where(
                SpendCategoryModel.user_id == user_id,
                SpendCategoryModel.is_active.is_(True),
                SpendCategoryModel.archived_at.is_(None),
            )
        )
        or 0
    )


@router.get("", response_model=list[CategoryOut])
def get_categories(
    include_archived: bool = Query(default=False),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[CategoryOut]:
    """List the rider's spend categories (optionally including archived ones)."""
    rows = list_user_categories(db, current_user.id, include_archived=include_archived)
    return [to_category_out(row) for row in rows]


@router.post("", response_model=CategoryOut, status_code=status.HTTP_201_CREATED)
def create_custom_category(
    payload: CategoryCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> CategoryOut:
    """Create a custom editable spend category for the authenticated rider."""
    _ensure_unique_name(db, current_user.id, payload.name)

    base_slug = payload.slug or _NON_SLUG_RE.sub("_", payload.name.lower()).strip("_") or "custom"
    slug = base_slug
    existing_slug = db.scalar(
        select(SpendCategoryModel).where(
            SpendCategoryModel.user_id == current_user.id,
            SpendCategoryModel.slug == slug,
        )
    )
    if existing_slug is not None:
        if not existing_slug.is_active or existing_slug.archived_at is not None:
            existing_slug.is_active = True
            existing_slug.archived_at = None
            existing_slug.name = payload.name
            existing_slug.icon = payload.icon
            existing_slug.color = payload.color
            existing_slug.sort_order = payload.sort_order
            db.add(existing_slug)
            db.commit()
            db.refresh(existing_slug)
            return to_category_out(existing_slug)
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
        archived_at=None,
    )
    db.add(cat)
    db.commit()
    db.refresh(cat)
    return to_category_out(cat)


@router.put("/order", response_model=list[CategoryOut])
def reorder_categories(
    payload: CategoryOrderUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[CategoryOut]:
    """Persist drag-and-drop sort order for the rider's categories."""
    rows = list_user_categories(db, current_user.id, include_archived=True)
    by_id = {row.id: row for row in rows}
    if any(cid not in by_id for cid in payload.ordered_ids):
        raise AppError(
            status_code=404,
            detail="Category not found",
            code="not_found",
        )

    for index, cid in enumerate(payload.ordered_ids):
        row = by_id[cid]
        row.sort_order = index
        db.add(row)

    next_order = len(payload.ordered_ids)
    for row in rows:
        if row.id not in payload.ordered_ids:
            row.sort_order = next_order
            next_order += 1
            db.add(row)

    db.commit()
    refreshed = list_user_categories(db, current_user.id, include_archived=False)
    return [to_category_out(row) for row in refreshed]


@router.patch("/{category_id}", response_model=CategoryOut)
def update_category(
    category_id: UUID,
    payload: CategoryUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> CategoryOut:
    """Edit category name, palette color, icon, or sort order for the owner."""
    cat = _get_owned_category_or_404(db, category_id, current_user.id)
    updates = payload.model_dump(exclude_unset=True)
    if "name" in updates and updates["name"] is not None:
        _ensure_unique_name(db, current_user.id, updates["name"], exclude_id=cat.id)

    for field, value in updates.items():
        if value is not None:
            setattr(cat, field, value)

    db.add(cat)
    db.commit()
    db.refresh(cat)
    return to_category_out(cat)


@router.post("/{category_id}/archive", response_model=CategoryOut)
def archive_category(
    category_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> CategoryOut:
    """Archive a spend category (hides from picker while preserving old history)."""
    cat = _get_owned_category_or_404(db, category_id, current_user.id)
    if cat.system_key == "other":
        raise AppError(
            status_code=422,
            detail="Fallback category 'Other' cannot be archived",
            code="validation_error",
        )
    if cat.archived_at is None and _active_category_count(db, current_user.id) <= 1:
        raise AppError(
            status_code=422,
            detail="Cannot archive the last active category",
            code="last_category_protected",
        )

    cat.archived_at = datetime.now(UTC)
    cat.is_active = False
    db.add(cat)
    db.commit()
    db.refresh(cat)
    return to_category_out(cat)


@router.post("/{category_id}/restore", response_model=CategoryOut)
def restore_category(
    category_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> CategoryOut:
    """Restore an archived spend category back into the picker."""
    cat = _get_owned_category_or_404(db, category_id, current_user.id)
    cat.archived_at = None
    cat.is_active = True
    db.add(cat)
    db.commit()
    db.refresh(cat)
    return to_category_out(cat)


@router.delete("/{category_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_or_archive_category(
    category_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Delete category if never used; otherwise archive so history stays intact."""
    cat = _get_owned_category_or_404(db, category_id, current_user.id)
    if cat.system_key == "other":
        raise AppError(
            status_code=422,
            detail="Fallback category 'Other' cannot be deleted",
            code="validation_error",
        )
    if cat.archived_at is None and _active_category_count(db, current_user.id) <= 1:
        raise AppError(
            status_code=422,
            detail="Cannot remove the last active category",
            code="last_category_protected",
        )

    used_in_spends = db.scalar(
        select(SpendEntry.id)
        .where(
            SpendEntry.user_id == current_user.id,
            SpendEntry.category_id == cat.id,
        )
        .limit(1)
    )
    used_in_quick_adds = db.scalar(
        select(QuickAdd.id)
        .where(
            QuickAdd.user_id == current_user.id,
            QuickAdd.category_id == cat.id,
        )
        .limit(1)
    )

    if used_in_spends is not None or used_in_quick_adds is not None:
        cat.archived_at = datetime.now(UTC)
        cat.is_active = False
        db.add(cat)
    else:
        db.delete(cat)

    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
