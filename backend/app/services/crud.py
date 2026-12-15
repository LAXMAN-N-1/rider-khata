from datetime import UTC, datetime
from typing import TypeVar
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.errors import AppError

ModelT = TypeVar("ModelT")


def get_owned_or_404(
    db: Session,
    model: type[ModelT],
    row_id: UUID,
    user_id: UUID,
    entity_name: str = "Record",
    *,
    include_deleted: bool = False,
) -> ModelT:
    """Fetch a user-owned row by primary key and user_id, or raise 404."""
    filters = [
        model.id == row_id,  # type: ignore[attr-defined]
        model.user_id == user_id,  # type: ignore[attr-defined]
    ]
    if not include_deleted and hasattr(model, "deleted_at"):
        filters.append(model.deleted_at.is_(None))  # type: ignore[attr-defined]

    row = db.scalar(select(model).where(*filters))
    if row is None:
        raise AppError(status_code=404, detail=f"{entity_name} not found", code="not_found")
    return row


def soft_delete_owned(
    db: Session,
    model: type[ModelT],
    row_id: UUID,
    user_id: UUID,
    entity_name: str = "Record",
) -> None:
    """Soft-delete a user-owned row; idempotent if already deleted by this user, 404 otherwise."""
    row = get_owned_or_404(
        db,
        model,
        row_id,
        user_id,
        entity_name,
        include_deleted=True,
    )
    if getattr(row, "deleted_at", None) is None:
        setattr(row, "deleted_at", datetime.now(UTC))
        db.add(row)
        db.commit()
