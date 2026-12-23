import calendar
from datetime import date, timedelta
from decimal import ROUND_CEILING, Decimal
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.constants import today_ist
from app.models.target import Target, TargetContribution
from app.schemas.common import round_money
from app.schemas.dashboard import DashboardTargetSummary
from app.schemas.target import (
    SmartSetAsideItem,
    SmartSetAsidePreviewOut,
    TargetOut,
    TargetPaceStatus,
)


def compute_due_date_for_day(year: int, month: int, day_of_month: int) -> date:
    last_day = calendar.monthrange(year, month)[1]
    return date(year, month, min(max(1, day_of_month), last_day))


def advance_monthly_due_date(current_due: date, recurrence_day: int | None = None) -> date:
    """Advance a monthly EMI due date by one calendar month, clamping month-end safely."""
    day_target = recurrence_day or current_due.day
    if current_due.month == 12:
        return compute_due_date_for_day(current_due.year + 1, 1, day_target)
    return compute_due_date_for_day(current_due.year, current_due.month + 1, day_target)


def resolve_initial_monthly_due_date(ref_date: date, recurrence_day: int) -> date:
    """Return current month's due date if upcoming/today, else next month's due date."""
    candidate = compute_due_date_for_day(ref_date.year, ref_date.month, recurrence_day)
    if candidate >= ref_date:
        return candidate
    return advance_monthly_due_date(candidate, recurrence_day)


def compute_target_metrics(
    db: Session,
    target: Target,
    *,
    ref_date: date | None = None,
    daily_goal: Decimal | None = None,
) -> TargetOut:
    """Compute live paid, remaining, progress, pace status, and monthly recurrence fields."""
    today = ref_date or today_ist()
    window_start = today - timedelta(days=13)

    paid_raw = db.scalar(
        select(func.coalesce(func.sum(TargetContribution.amount), 0)).where(
            TargetContribution.target_id == target.id,
            TargetContribution.user_id == target.user_id,
            TargetContribution.deleted_at.is_(None),
        )
    )
    sum_14d_raw = db.scalar(
        select(func.coalesce(func.sum(TargetContribution.amount), 0)).where(
            TargetContribution.target_id == target.id,
            TargetContribution.user_id == target.user_id,
            TargetContribution.deleted_at.is_(None),
            TargetContribution.contribution_date >= window_start,
            TargetContribution.contribution_date <= today,
        )
    )

    total_amount = round_money(target.total_amount)
    paid = round_money(Decimal(paid_raw or 0))
    remaining = max(Decimal("0.00"), round_money(total_amount - paid))
    progress_percent = (
        min(Decimal("100.00"), round_money((paid / total_amount) * Decimal("100")))
        if total_amount > Decimal("0.00")
        else Decimal("0.00")
    )

    effective_due = (
        target.next_due_date
        if target.recurrence == "monthly" and target.next_due_date is not None
        else target.deadline
    )
    due_days_remaining: int | None = None
    if effective_due is not None:
        due_days_remaining = (effective_due - today).days

    is_paused = target.paused_at is not None
    daily_needed: Decimal | None = None
    if not is_paused and effective_due is not None and effective_due >= today:
        days_left = max(1, (effective_due - today).days)
        daily_needed = round_money(remaining / Decimal(days_left))

    estimated_finish_date: date | None = None
    sum_14d = round_money(Decimal(sum_14d_raw or 0))
    if remaining > Decimal("0.00") and sum_14d > Decimal("0.00"):
        avg_daily = sum_14d / Decimal("14")
        days_needed = int((remaining / avg_daily).to_integral_value(rounding=ROUND_CEILING))
        estimated_finish_date = today + timedelta(days=days_needed)

    pace_status: TargetPaceStatus
    if target.status == "completed" or remaining <= Decimal("0.00"):
        pace_status = "completed"
    elif is_paused:
        pace_status = "paused"
    elif effective_due is not None and effective_due < today:
        pace_status = "over"
    elif daily_goal is not None and daily_goal > Decimal("0.00") and daily_needed is not None and daily_needed > daily_goal:
        pace_status = "over"
    elif (
        effective_due is not None
        and estimated_finish_date is not None
        and estimated_finish_date > effective_due
    ) or (daily_goal is not None and daily_goal > Decimal("0.00") and daily_needed is not None and daily_needed > (daily_goal * Decimal("0.45"))):
        pace_status = "tight"
    elif (
        effective_due is not None
        and estimated_finish_date is not None
        and estimated_finish_date < effective_due
    ):
        pace_status = "ahead"
    else:
        pace_status = "on_track"

    return TargetOut(
        id=target.id,
        name=target.name,
        type=target.type,  # type: ignore[arg-type]
        total_amount=total_amount,
        paid=paid,
        remaining=remaining,
        progress_percent=progress_percent,
        daily_needed=daily_needed,
        estimated_finish_date=estimated_finish_date,
        deadline=target.deadline,
        status=target.status,  # type: ignore[arg-type]
        priority=target.priority,
        paused_at=target.paused_at,
        archived_at=target.archived_at,
        icon_key=target.icon_key,
        recurrence=target.recurrence,  # type: ignore[arg-type]
        recurrence_day=target.recurrence_day,
        next_due_date=target.next_due_date,
        pace_status=pace_status,
        due_days_remaining=due_days_remaining,
        created_at=target.created_at,
        updated_at=target.updated_at,
    )


def sync_target_status(db: Session, target: Target) -> Decimal:
    """Recompute remaining and auto-flip target.status between active and completed."""
    paid_raw = db.scalar(
        select(func.coalesce(func.sum(TargetContribution.amount), 0)).where(
            TargetContribution.target_id == target.id,
            TargetContribution.user_id == target.user_id,
            TargetContribution.deleted_at.is_(None),
        )
    )
    paid = round_money(Decimal(paid_raw or 0))
    remaining = max(Decimal("0.00"), round_money(target.total_amount - paid))
    new_status = "completed" if remaining <= Decimal("0.00") else "active"
    if target.status != new_status:
        target.status = new_status
        db.add(target)
        db.commit()
        db.refresh(target)
    return remaining


def get_top_dashboard_targets(
    db: Session,
    user_id: UUID,
    *,
    limit: int = 3,
    ref_date: date | None = None,
) -> list[DashboardTargetSummary]:
    """Return up to 3 active, unpaused, unarchived targets ordered by priority and due date."""
    rows = db.scalars(
        select(Target)
        .where(
            Target.user_id == user_id,
            Target.deleted_at.is_(None),
            Target.archived_at.is_(None),
            Target.paused_at.is_(None),
            Target.status == "active",
        )
        .order_by(
            Target.priority.asc(),
            func.coalesce(Target.next_due_date, Target.deadline).asc().nulls_last(),
            Target.created_at.asc(),
        )
        .limit(limit)
    ).all()

    summaries: list[DashboardTargetSummary] = []
    for row in rows:
        metrics = compute_target_metrics(db, row, ref_date=ref_date)
        summaries.append(
            DashboardTargetSummary(
                id=metrics.id,
                name=metrics.name,
                type=metrics.type,
                total_amount=metrics.total_amount,
                paid=metrics.paid,
                remaining=metrics.remaining,
                progress_percent=metrics.progress_percent,
                deadline=metrics.next_due_date or metrics.deadline,
            )
        )
    return summaries


def build_smart_set_aside_preview(
    db: Session,
    user_id: UUID,
    *,
    total_amount: Decimal,
    ref_date: date | None = None,
) -> SmartSetAsidePreviewOut:
    """Split `total_amount` cleanly across unpaused active targets by nearest deadline & priority."""
    today = ref_date or today_ist()
    rows = list(
        db.scalars(
            select(Target)
            .where(
                Target.user_id == user_id,
                Target.deleted_at.is_(None),
                Target.archived_at.is_(None),
                Target.paused_at.is_(None),
                Target.status == "active",
            )
        ).all()
    )

    candidates: list[tuple[Target, TargetOut]] = []
    for row in rows:
        metrics = compute_target_metrics(db, row, ref_date=today)
        if metrics.remaining > Decimal("0.00"):
            candidates.append((row, metrics))

    # Order by nearest due date (overdue/upcoming first), then priority ascending, then created_at
    candidates.sort(
        key=lambda pair: (
            0 if (pair[1].next_due_date or pair[1].deadline) is not None else 1,
            (pair[1].next_due_date or pair[1].deadline or date.max),
            pair[0].priority,
            pair[0].created_at,
        )
    )

    budget = round_money(total_amount)
    allocated = Decimal("0.00")
    items: list[SmartSetAsideItem] = []

    for row, metrics in candidates:
        if budget <= Decimal("0.00"):
            break
        take = min(budget, metrics.remaining)
        take = round_money(take)
        if take <= Decimal("0.00"):
            continue
        due = metrics.next_due_date or metrics.deadline
        if due is not None:
            days_left = (due - today).days
            reason = (
                "Overdue — top priority"
                if days_left < 0
                else ("Due today" if days_left == 0 else f"Due in {days_left}d")
            )
        elif row.priority > 0:
            reason = f"Priority #{row.priority}"
        else:
            reason = "Active goal"

        items.append(
            SmartSetAsideItem(
                target_id=row.id,
                target_name=row.name,
                amount=take,
                remaining_after=round_money(metrics.remaining - take),
                reason=reason,
            )
        )
        allocated = round_money(allocated + take)
        budget = round_money(budget - take)

    return SmartSetAsidePreviewOut(
        total_amount=round_money(total_amount),
        allocated_total=allocated,
        unallocated_amount=max(Decimal("0.00"), round_money(total_amount - allocated)),
        allocations=items,
    )
