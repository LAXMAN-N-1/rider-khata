from datetime import UTC, datetime
from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Depends, Response, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.income import IncomeEntry
from app.models.target import Target, TargetContribution
from app.models.user import User
from app.schemas.target import (
    ContributionCreate,
    ContributionOut,
    TargetCreate,
    TargetOut,
    TargetUpdate,
)
from app.services.crud import get_owned_or_404
from app.services.targets import compute_target_metrics, sync_target_status

router = APIRouter(prefix="/targets", tags=["targets"])


@router.get("", response_model=list[TargetOut])
def list_targets(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[TargetOut]:
    """List active and completed targets with live progress calculations."""
    rows = db.scalars(
        select(Target)
        .where(Target.user_id == current_user.id, Target.deleted_at.is_(None))
        .order_by(Target.status.asc(), Target.deadline.asc().nulls_last(), Target.created_at.asc())
    ).all()
    return [compute_target_metrics(db, row) for row in rows]


@router.post("", response_model=TargetOut, status_code=status.HTTP_201_CREATED)
def create_target(
    payload: TargetCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> TargetOut:
    """Create a new loan, EMI, or savings target."""
    target = Target(
        user_id=current_user.id,
        name=payload.name,
        type=payload.type,
        total_amount=payload.total_amount,
        deadline=payload.deadline,
        status="active",
    )
    db.add(target)
    db.commit()
    db.refresh(target)
    return compute_target_metrics(db, target)


@router.put("/{target_id}", response_model=TargetOut)
def update_target(
    target_id: UUID,
    payload: TargetUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> TargetOut:
    """Update an existing target and recompute completion status."""
    target = get_owned_or_404(db, Target, target_id, current_user.id, "Target")
    updates = payload.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(target, field, value)

    db.add(target)
    db.commit()
    db.refresh(target)
    sync_target_status(db, target)
    return compute_target_metrics(db, target)


@router.delete("/{target_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_target(
    target_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Soft-delete a target and its contributions idempotently (204)."""
    target = get_owned_or_404(
        db,
        Target,
        target_id,
        current_user.id,
        "Target",
        include_deleted=True,
    )
    if target.deleted_at is None:
        now = datetime.now(UTC)
        target.deleted_at = now
        contributions = db.scalars(
            select(TargetContribution).where(
                TargetContribution.target_id == target.id,
                TargetContribution.user_id == current_user.id,
                TargetContribution.deleted_at.is_(None),
            )
        ).all()
        for contrib in contributions:
            contrib.deleted_at = now
            db.add(contrib)
        db.add(target)
        db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/{target_id}/contributions", response_model=list[ContributionOut])
def list_contributions(
    target_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[ContributionOut]:
    """List active contributions for a target owned by the authenticated user."""
    get_owned_or_404(db, Target, target_id, current_user.id, "Target")
    rows = db.scalars(
        select(TargetContribution)
        .where(
            TargetContribution.target_id == target_id,
            TargetContribution.user_id == current_user.id,
            TargetContribution.deleted_at.is_(None),
        )
        .order_by(TargetContribution.contribution_date.desc(), TargetContribution.created_at.desc())
    ).all()
    return [ContributionOut.model_validate(row) for row in rows]


@router.post(
    "/{target_id}/contributions",
    response_model=ContributionOut,
    status_code=status.HTTP_201_CREATED,
)
def add_contribution(
    target_id: UUID,
    payload: ContributionCreate,
    response: Response,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ContributionOut:
    """Set money aside toward a target, with client_id idempotency and auto-completion."""
    target = get_owned_or_404(db, Target, target_id, current_user.id, "Target")

    if payload.client_id is not None:
        existing = db.scalar(
            select(TargetContribution).where(
                TargetContribution.user_id == current_user.id,
                TargetContribution.client_id == payload.client_id,
            )
        )
        if existing is not None:
            response.status_code = status.HTTP_200_OK
            return ContributionOut.model_validate(existing)

    if payload.income_entry_id is not None:
        get_owned_or_404(
            db,
            IncomeEntry,
            payload.income_entry_id,
            current_user.id,
            "Income entry",
        )

    metrics = compute_target_metrics(db, target)
    if metrics.remaining <= Decimal("0.00"):
        raise AppError(
            status_code=422,
            detail="This target is already completed",
            code="target_already_completed",
        )
    if payload.amount > metrics.remaining:
        raise AppError(
            status_code=422,
            detail=f"Amount exceeds remaining target balance ({metrics.remaining})",
            code="exceeds_remaining",
        )

    contrib = TargetContribution(
        target_id=target.id,
        user_id=current_user.id,
        contribution_date=payload.contribution_date,
        amount=payload.amount,
        income_entry_id=payload.income_entry_id,
        client_id=payload.client_id,
    )
    db.add(contrib)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if payload.client_id is not None:
            existing = db.scalar(
                select(TargetContribution).where(
                    TargetContribution.user_id == current_user.id,
                    TargetContribution.client_id == payload.client_id,
                )
            )
            if existing is not None:
                response.status_code = status.HTTP_200_OK
                return ContributionOut.model_validate(existing)
        raise
    db.refresh(contrib)
    sync_target_status(db, target)
    return ContributionOut.model_validate(contrib)


@router.delete("/{target_id}/contributions/{contribution_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_contribution(
    target_id: UUID,
    contribution_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Soft-delete a contribution idempotently and reopen target if remaining > 0."""
    target = get_owned_or_404(db, Target, target_id, current_user.id, "Target")
    contrib = db.scalar(
        select(TargetContribution).where(
            TargetContribution.id == contribution_id,
            TargetContribution.target_id == target.id,
            TargetContribution.user_id == current_user.id,
        )
    )
    if contrib is None:
        raise AppError(status_code=404, detail="Contribution not found", code="not_found")

    if contrib.deleted_at is None:
        contrib.deleted_at = datetime.now(UTC)
        db.add(contrib)
        db.commit()
        sync_target_status(db, target)

    return Response(status_code=status.HTTP_204_NO_CONTENT)
