import uuid
from datetime import UTC, datetime
from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.constants import today_ist
from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.income import IncomeEntry
from app.models.target import Target, TargetContribution
from app.models.user import User
from app.schemas.common import round_money
from app.schemas.target import (
    ContributionCreate,
    ContributionOut,
    ContributionUpdate,
    SmartSetAsidePreviewOut,
    SmartSetAsideRequest,
    TargetCreate,
    TargetOrderRequest,
    TargetOut,
    TargetUpdate,
)
from app.services.achievements import evaluate_user_achievements
from app.services.crud import get_owned_or_404
from app.services.targets import (
    advance_monthly_due_date,
    build_smart_set_aside_preview,
    compute_target_metrics,
    resolve_initial_monthly_due_date,
    sync_target_status,
)

router = APIRouter(prefix="/targets", tags=["targets"])


@router.get("", response_model=list[TargetOut])
def list_targets(
    include_archived: bool = Query(default=False),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[TargetOut]:
    """List active and completed targets ordered by status, pause state, priority, and deadline."""
    query = select(Target).where(
        Target.user_id == current_user.id,
        Target.deleted_at.is_(None),
    )
    if not include_archived:
        query = query.where(Target.archived_at.is_(None))
    rows = db.scalars(
        query.order_by(
            Target.status.asc(),
            Target.paused_at.is_not(None).asc(),
            Target.priority.asc(),
            func.coalesce(Target.next_due_date, Target.deadline).asc().nulls_last(),
            Target.created_at.asc(),
        )
    ).all()
    return [
        compute_target_metrics(db, row, daily_goal=current_user.daily_goal)
        for row in rows
    ]


@router.post("", response_model=TargetOut, status_code=status.HTTP_201_CREATED)
def create_target(
    payload: TargetCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> TargetOut:
    """Create a new loan, EMI, recurring monthly EMI, or savings target."""
    today = today_ist()
    recurrence_day = payload.recurrence_day
    next_due = payload.next_due_date
    deadline = payload.deadline

    if payload.recurrence == "monthly":
        if recurrence_day is None:
            recurrence_day = (next_due or deadline or today).day
        if next_due is None:
            next_due = resolve_initial_monthly_due_date(today, recurrence_day)
        if deadline is None:
            deadline = next_due

    target = Target(
        user_id=current_user.id,
        name=payload.name,
        type=payload.type,
        total_amount=payload.total_amount,
        deadline=deadline,
        priority=payload.priority,
        icon_key=payload.icon_key,
        recurrence=payload.recurrence,
        recurrence_day=recurrence_day,
        next_due_date=next_due,
        status="active",
    )
    db.add(target)
    db.commit()
    db.refresh(target)
    return compute_target_metrics(db, target, daily_goal=current_user.daily_goal)


@router.put("/order", response_model=list[TargetOut])
def reorder_targets(
    payload: TargetOrderRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[TargetOut]:
    """Persist priority ordering across the rider's targets."""
    owned = list(
        db.scalars(
            select(Target).where(
                Target.user_id == current_user.id,
                Target.deleted_at.is_(None),
            )
        ).all()
    )
    by_id = {t.id: t for t in owned}
    for tid in payload.ids:
        if tid not in by_id:
            raise AppError(status_code=404, detail="Target not found", code="not_found")

    for idx, tid in enumerate(payload.ids):
        by_id[tid].priority = idx
        db.add(by_id[tid])
    db.commit()
    return list_targets(include_archived=False, current_user=current_user, db=db)


@router.post("/smart-set-aside/preview", response_model=SmartSetAsidePreviewOut)
def preview_smart_set_aside(
    payload: SmartSetAsideRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SmartSetAsidePreviewOut:
    """Preview an automatic split across active unpaused targets."""
    return build_smart_set_aside_preview(
        db,
        current_user.id,
        total_amount=payload.total_amount,
        ref_date=today_ist(),
    )


@router.post(
    "/smart-set-aside",
    response_model=list[ContributionOut],
    status_code=status.HTTP_201_CREATED,
)
def commit_smart_set_aside(
    payload: SmartSetAsideRequest,
    response: Response,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[ContributionOut]:
    """Atomically save a multi-target set-aside split (auto or user-edited allocations)."""
    if payload.client_id is not None:
        user_target_ids = list(
            db.scalars(
                select(Target.id).where(Target.user_id == current_user.id)
            ).all()
        )
        expected_cids = [uuid.uuid5(payload.client_id, str(tid)) for tid in user_target_ids]
        if expected_cids:
            prior = list(
                db.scalars(
                    select(TargetContribution)
                    .where(
                        TargetContribution.user_id == current_user.id,
                        TargetContribution.client_id.in_(expected_cids),
                        TargetContribution.deleted_at.is_(None),
                    )
                    .order_by(TargetContribution.created_at.asc())
                ).all()
            )
            if prior:
                response.status_code = status.HTTP_200_OK
                return [ContributionOut.model_validate(r) for r in prior]

    if payload.income_entry_id is not None:
        get_owned_or_404(
            db,
            IncomeEntry,
            payload.income_entry_id,
            current_user.id,
            "Income entry",
        )

    plan_items: list[tuple[Target, Decimal]] = []
    if payload.allocations:
        for alloc in payload.allocations:
            t = get_owned_or_404(db, Target, alloc.target_id, current_user.id, "Target")
            metrics = compute_target_metrics(db, t)
            if alloc.amount > metrics.remaining:
                raise AppError(
                    status_code=422,
                    detail=f"Amount for {t.name} exceeds remaining ({metrics.remaining})",
                    code="exceeds_remaining",
                )
            plan_items.append((t, alloc.amount))
    else:
        preview = build_smart_set_aside_preview(
            db,
            current_user.id,
            total_amount=payload.total_amount,
            ref_date=today_ist(),
        )
        for item in preview.allocations:
            t = get_owned_or_404(db, Target, item.target_id, current_user.id, "Target")
            plan_items.append((t, item.amount))

    if not plan_items:
        raise AppError(
            status_code=422,
            detail="No active targets with remaining balance to allocate",
            code="no_eligible_targets",
        )

    created_rows: list[TargetContribution] = []
    for t, amt in plan_items:
        item_cid = (
            uuid.uuid5(payload.client_id, str(t.id))
            if payload.client_id is not None
            else None
        )
        if item_cid is not None:
            existing = db.scalar(
                select(TargetContribution).where(
                    TargetContribution.user_id == current_user.id,
                    TargetContribution.client_id == item_cid,
                )
            )
            if existing is not None:
                created_rows.append(existing)
                continue

        contrib = TargetContribution(
            target_id=t.id,
            user_id=current_user.id,
            contribution_date=payload.contribution_date,
            amount=amt,
            income_entry_id=payload.income_entry_id,
            client_id=item_cid,
        )
        db.add(contrib)
        created_rows.append(contrib)

    db.commit()
    for row in created_rows:
        db.refresh(row)
    for t, _ in plan_items:
        sync_target_status(db, t)
    evaluate_user_achievements(db, current_user)
    return [ContributionOut.model_validate(r) for r in created_rows]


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

    if target.recurrence == "monthly":
        if target.recurrence_day is None:
            target.recurrence_day = (target.next_due_date or target.deadline or today_ist()).day
        if target.next_due_date is None:
            target.next_due_date = resolve_initial_monthly_due_date(
                today_ist(),
                target.recurrence_day,
            )
        if target.deadline is None:
            target.deadline = target.next_due_date

    db.add(target)
    db.commit()
    db.refresh(target)
    sync_target_status(db, target)
    evaluate_user_achievements(db, current_user)
    return compute_target_metrics(db, target, daily_goal=current_user.daily_goal)


@router.post("/{target_id}/pause", response_model=TargetOut)
def pause_target(
    target_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> TargetOut:
    """Pause a target without deleting history."""
    target = get_owned_or_404(db, Target, target_id, current_user.id, "Target")
    if target.paused_at is None:
        target.paused_at = datetime.now(UTC)
        db.add(target)
        db.commit()
        db.refresh(target)
    return compute_target_metrics(db, target, daily_goal=current_user.daily_goal)


@router.post("/{target_id}/resume", response_model=TargetOut)
def resume_target(
    target_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> TargetOut:
    """Resume a previously paused target."""
    target = get_owned_or_404(db, Target, target_id, current_user.id, "Target")
    if target.paused_at is not None:
        target.paused_at = None
        db.add(target)
        db.commit()
        db.refresh(target)
    return compute_target_metrics(db, target, daily_goal=current_user.daily_goal)


@router.post("/{target_id}/archive", response_model=TargetOut)
def archive_target(
    target_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> TargetOut:
    """Archive a completed or shelved target out of the main view."""
    target = get_owned_or_404(db, Target, target_id, current_user.id, "Target")
    if target.archived_at is None:
        target.archived_at = datetime.now(UTC)
        db.add(target)
        db.commit()
        db.refresh(target)
    return compute_target_metrics(db, target, daily_goal=current_user.daily_goal)


@router.post("/{target_id}/unarchive", response_model=TargetOut)
def unarchive_target(
    target_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> TargetOut:
    """Restore an archived target back into the main Targets list."""
    target = get_owned_or_404(db, Target, target_id, current_user.id, "Target")
    if target.archived_at is not None:
        target.archived_at = None
        db.add(target)
        db.commit()
        db.refresh(target)
    return compute_target_metrics(db, target, daily_goal=current_user.daily_goal)


@router.post("/{target_id}/mark-paid", response_model=TargetOut)
def mark_target_paid(
    target_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> TargetOut:
    """Complete current target balance OR advance a recurring monthly EMI to next cycle."""
    target = get_owned_or_404(db, Target, target_id, current_user.id, "Target")
    metrics = compute_target_metrics(db, target, daily_goal=current_user.daily_goal)

    if metrics.remaining > Decimal("0.00"):
        contrib = TargetContribution(
            target_id=target.id,
            user_id=current_user.id,
            contribution_date=today_ist(),
            amount=metrics.remaining,
        )
        db.add(contrib)
        db.flush()

    if target.recurrence == "monthly":
        base_due = target.next_due_date or target.deadline or today_ist()
        next_due = advance_monthly_due_date(base_due, target.recurrence_day)
        target.next_due_date = next_due
        target.deadline = next_due
        target.status = "completed"
        db.add(target)
        db.commit()
    else:
        db.commit()
        sync_target_status(db, target)

    db.refresh(target)
    evaluate_user_achievements(db, current_user)
    return compute_target_metrics(db, target, daily_goal=current_user.daily_goal)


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
    evaluate_user_achievements(db, current_user)
    return ContributionOut.model_validate(contrib)


@router.put("/{target_id}/contributions/{contribution_id}", response_model=ContributionOut)
def update_contribution(
    target_id: UUID,
    contribution_id: UUID,
    payload: ContributionUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ContributionOut:
    """Update a contribution's amount or date and sync target completion status."""
    target = get_owned_or_404(db, Target, target_id, current_user.id, "Target")
    contrib = db.scalar(
        select(TargetContribution).where(
            TargetContribution.id == contribution_id,
            TargetContribution.target_id == target.id,
            TargetContribution.user_id == current_user.id,
            TargetContribution.deleted_at.is_(None),
        )
    )
    if contrib is None:
        raise AppError(status_code=404, detail="Contribution not found", code="not_found")

    if payload.amount is not None:
        other_paid_raw = db.scalar(
            select(func.coalesce(func.sum(TargetContribution.amount), 0)).where(
                TargetContribution.target_id == target.id,
                TargetContribution.user_id == current_user.id,
                TargetContribution.id != contrib.id,
                TargetContribution.deleted_at.is_(None),
            )
        )
        other_paid = round_money(Decimal(other_paid_raw or 0))
        max_allowed = max(Decimal("0.00"), round_money(target.total_amount - other_paid))
        if payload.amount > max_allowed:
            raise AppError(
                status_code=422,
                detail=f"Amount exceeds remaining target balance ({max_allowed})",
                code="exceeds_remaining",
            )
        contrib.amount = payload.amount

    if payload.contribution_date is not None:
        contrib.contribution_date = payload.contribution_date

    db.add(contrib)
    db.commit()
    db.refresh(contrib)
    sync_target_status(db, target)
    evaluate_user_achievements(db, current_user)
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
