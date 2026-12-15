from datetime import date, timedelta
from decimal import ROUND_CEILING, Decimal
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.constants import today_ist
from app.models.target import Target, TargetContribution
from app.schemas.common import round_money
from app.schemas.dashboard import DashboardTargetSummary
from app.schemas.target import TargetOut


def compute_target_metrics(
    db: Session,
    target: Target,
    *,
    ref_date: date | None = None,
) -> TargetOut:
    """Compute live paid, remaining, progress_percent, daily_needed, and estimated_finish_date."""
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

    daily_needed: Decimal | None = None
    if target.deadline is not None and target.deadline >= today:
        days_left = max(1, (target.deadline - today).days)
        daily_needed = round_money(remaining / Decimal(days_left))

    estimated_finish_date: date | None = None
    sum_14d = round_money(Decimal(sum_14d_raw or 0))
    if remaining > Decimal("0.00") and sum_14d > Decimal("0.00"):
        avg_daily = sum_14d / Decimal("14")
        days_needed = int((remaining / avg_daily).to_integral_value(rounding=ROUND_CEILING))
        estimated_finish_date = today + timedelta(days=days_needed)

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
    """Return up to 3 active targets ordered by nearest deadline first."""
    rows = db.scalars(
        select(Target)
        .where(
            Target.user_id == user_id,
            Target.deleted_at.is_(None),
            Target.status == "active",
        )
        .order_by(Target.deadline.asc().nulls_last(), Target.created_at.asc())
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
                deadline=metrics.deadline,
            )
        )
    return summaries
