from datetime import date
from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.income import IncomeEntry
from app.models.user import User
from app.schemas.income import IncomeCreate, IncomeListOut, IncomeOut, IncomeUpdate
from app.services.crud import get_owned_or_404, soft_delete_owned

router = APIRouter(prefix="/income", tags=["income"])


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

    entry = IncomeEntry(
        user_id=current_user.id,
        entry_date=payload.entry_date,
        order_earnings=payload.order_earnings,
        incentive=payload.incentive,
        tips=payload.tips,
        orders_count=payload.orders_count,
        hours_worked=payload.hours_worked,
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

    if (
        entry.order_earnings + entry.incentive + entry.tips <= Decimal("0.00")
        and entry.hours_worked <= Decimal("0.00")
    ):
        raise AppError(
            status_code=422,
            detail="Enter earnings above 0, or log hours worked",
            code="validation_error",
        )

    db.add(entry)
    db.commit()
    db.refresh(entry)
    return IncomeOut.model_validate(entry)


@router.delete("/{income_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_income(
    income_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Soft-delete an income entry idempotently (204 if deleted, 404 if not owned)."""
    soft_delete_owned(db, IncomeEntry, income_id, current_user.id, "Income entry")
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/{income_id}/restore", response_model=IncomeOut)
def restore_income(
    income_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> IncomeOut:
    """Restore a soft-deleted income entry (supports persistent Undo)."""
    entry = get_owned_or_404(
        db,
        IncomeEntry,
        income_id,
        current_user.id,
        "Income entry",
        include_deleted=True,
    )
    if entry.deleted_at is not None:
        entry.deleted_at = None
        db.add(entry)
        db.commit()
        db.refresh(entry)
    return IncomeOut.model_validate(entry)
