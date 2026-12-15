from uuid import UUID

from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.errors import AppError
from app.models.category import SpendCategoryModel


def list_active_categories(db: Session, user_id: UUID | None = None) -> list[SpendCategoryModel]:
    """Return system-default categories plus optional user-defined active categories."""
    ownership_filter = (
        SpendCategoryModel.user_id.is_(None)
        if user_id is None
        else or_(
            SpendCategoryModel.user_id.is_(None),
            SpendCategoryModel.user_id == user_id,
        )
    )
    return list(
        db.scalars(
            select(SpendCategoryModel)
            .where(ownership_filter, SpendCategoryModel.is_active.is_(True))
            .order_by(SpendCategoryModel.sort_order.asc(), SpendCategoryModel.created_at.asc())
        ).all()
    )


def validate_spend_category(db: Session, slug: str, user_id: UUID) -> str:
    """Ensure category slug exists as an active system or user category."""
    cleaned = slug.strip().lower()
    row = db.scalar(
        select(SpendCategoryModel).where(
            SpendCategoryModel.slug == cleaned,
            SpendCategoryModel.is_active.is_(True),
            or_(
                SpendCategoryModel.user_id.is_(None),
                SpendCategoryModel.user_id == user_id,
            ),
        )
    )
    if row is None:
        raise AppError(
            status_code=422,
            detail=f"Unknown spend category: {slug}",
            code="validation_error",
        )
    return cleaned
