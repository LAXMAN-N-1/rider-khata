from __future__ import annotations

from dataclasses import dataclass
from datetime import date, timedelta
from decimal import Decimal
from typing import Any
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.orm import Session

from app.models.achievement import Achievement
from app.models.income import IncomeEntry
from app.models.order import Order
from app.models.target import Target, TargetContribution
from app.models.user import User
from app.models.vehicle import FuelLog, OdometerReading
from app.schemas.achievement import AchievementOut, AchievementTier
from app.services.day_metrics import build_days_range
from app.services.fuel import compute_vehicle_fuel_analytics, get_or_create_primary_vehicle


@dataclass(frozen=True)
class AchievementDefinition:
    key: str
    title: str
    description: str
    tier: AchievementTier
    category: str
    icon_key: str
    target_value: int
    unit: str = ""


ACHIEVEMENT_CATALOG: tuple[AchievementDefinition, ...] = (
    AchievementDefinition(
        key="daily_goal_reached",
        title="Daily Goal Hit",
        description="Earn 100% of your daily goal in a single shift.",
        tier="big",
        category="goals",
        icon_key="trophy",
        target_value=100,
        unit="%",
    ),
    AchievementDefinition(
        key="daily_goal_20_plus",
        title="120% Overdrive",
        description="Beat your daily goal by at least 20% in one day.",
        tier="medium",
        category="goals",
        icon_key="sparkles",
        target_value=120,
        unit="%",
    ),
    AchievementDefinition(
        key="best_day_ever",
        title="Best Day Ever",
        description="Set a new personal single-day earnings record.",
        tier="big",
        category="records",
        icon_key="award",
        target_value=1,
        unit="record",
    ),
    AchievementDefinition(
        key="best_week_ever",
        title="Best Week Ever",
        description="Set a new Mon-Sun calendar week earnings record.",
        tier="medium",
        category="records",
        icon_key="trending_up",
        target_value=1,
        unit="record",
    ),
    AchievementDefinition(
        key="best_month_ever",
        title="Best Month Ever",
        description="Set a new calendar month earnings record.",
        tier="big",
        category="records",
        icon_key="trophy",
        target_value=1,
        unit="record",
    ),
    AchievementDefinition(
        key="best_per_hour",
        title="Fast Hour Record",
        description="Beat your own best earnings/hr on a 3h+ shift.",
        tier="small",
        category="efficiency",
        icon_key="clock",
        target_value=1,
        unit="record",
    ),
    AchievementDefinition(
        key="best_per_km",
        title="Sharp Per-KM Record",
        description="Beat your own best ₹/km on a 20+ km shift.",
        tier="small",
        category="efficiency",
        icon_key="route",
        target_value=1,
        unit="record",
    ),
    AchievementDefinition(
        key="best_mileage",
        title="Top Mileage Run",
        description="Beat your previous full-tank km/l mileage record.",
        tier="medium",
        category="efficiency",
        icon_key="fuel",
        target_value=1,
        unit="record",
    ),
    AchievementDefinition(
        key="first_week_rider",
        title="First 7 Days",
        description="Log earnings or orders across 7 separate days.",
        tier="medium",
        category="consistency",
        icon_key="calendar",
        target_value=7,
        unit="days",
    ),
    AchievementDefinition(
        key="streak_3_days",
        title="3-Day Ride Streak",
        description="Log active shifts 3 days in a row.",
        tier="small",
        category="consistency",
        icon_key="flame",
        target_value=3,
        unit="days",
    ),
    AchievementDefinition(
        key="streak_7_days",
        title="7-Day Ride Streak",
        description="Log active shifts 7 days in a row.",
        tier="medium",
        category="consistency",
        icon_key="flame",
        target_value=7,
        unit="days",
    ),
    AchievementDefinition(
        key="streak_14_days",
        title="14-Day Ride Streak",
        description="Log active shifts 14 days in a row.",
        tier="medium",
        category="consistency",
        icon_key="flame",
        target_value=14,
        unit="days",
    ),
    AchievementDefinition(
        key="streak_30_days",
        title="30-Day Iron Rider",
        description="Log active shifts 30 days in a row.",
        tier="big",
        category="consistency",
        icon_key="award",
        target_value=30,
        unit="days",
    ),
    AchievementDefinition(
        key="tally_matched_streak_5",
        title="5-Day Clean Tally",
        description="Match your orders and Zomato day entry 5 days in a row.",
        tier="medium",
        category="consistency",
        icon_key="check",
        target_value=5,
        unit="days",
    ),
    AchievementDefinition(
        key="orders_100",
        title="100 Orders Club",
        description="Complete and log 100 lifetime orders.",
        tier="small",
        category="volume",
        icon_key="package",
        target_value=100,
        unit="orders",
    ),
    AchievementDefinition(
        key="orders_500",
        title="500 Orders Veteran",
        description="Complete and log 500 lifetime orders.",
        tier="big",
        category="volume",
        icon_key="package",
        target_value=500,
        unit="orders",
    ),
    AchievementDefinition(
        key="km_500",
        title="500 KM Covered",
        description="Log 500 km of riding distance on your meter.",
        tier="small",
        category="volume",
        icon_key="bike",
        target_value=500,
        unit="km",
    ),
    AchievementDefinition(
        key="km_1000",
        title="1,000 KM Road Master",
        description="Log 1,000 km of riding distance on your meter.",
        tier="medium",
        category="volume",
        icon_key="bike",
        target_value=1000,
        unit="km",
    ),
    AchievementDefinition(
        key="target_25",
        title="Quarter Funded",
        description="Reach 25% saved on any active goal.",
        tier="small",
        category="targets",
        icon_key="flag",
        target_value=25,
        unit="%",
    ),
    AchievementDefinition(
        key="target_50",
        title="Halfway Saved",
        description="Reach 50% saved on any active goal.",
        tier="small",
        category="targets",
        icon_key="flag",
        target_value=50,
        unit="%",
    ),
    AchievementDefinition(
        key="target_75",
        title="Almost Paid Off",
        description="Reach 75% saved on any active goal.",
        tier="medium",
        category="targets",
        icon_key="flag",
        target_value=75,
        unit="%",
    ),
    AchievementDefinition(
        key="target_100",
        title="100% Funded",
        description="Fully fund any goal to 100%.",
        tier="big",
        category="targets",
        icon_key="award",
        target_value=100,
        unit="%",
    ),
    AchievementDefinition(
        key="target_completed",
        title="Goal Completed",
        description="Finish your first savings, loan, or EMI goal.",
        tier="big",
        category="targets",
        icon_key="trophy",
        target_value=1,
        unit="goal",
    ),
    AchievementDefinition(
        key="loan_emi_cleared",
        title="Debt Cleared",
        description="Completely pay off a loan or EMI target.",
        tier="big",
        category="targets",
        icon_key="shield_check",
        target_value=1,
        unit="goal",
    ),
)

CATALOG_BY_KEY: dict[str, AchievementDefinition] = {
    item.key: item for item in ACHIEVEMENT_CATALOG
}


@dataclass
class _RuleEval:
    unlocked: bool
    current_value: int
    metadata: dict[str, Any]


def _max_consecutive_streak(dates: list[date]) -> int:
    if not dates:
        return 0
    ordered = sorted(set(dates))
    best = 1
    run = 1
    for i in range(1, len(ordered)):
        if ordered[i] == ordered[i - 1] + timedelta(days=1):
            run += 1
            if run > best:
                best = run
        else:
            run = 1
    return best


def _collect_user_dates(db: Session, user_id: UUID) -> list[date]:
    inc_dates = list(
        db.scalars(
            select(IncomeEntry.entry_date).where(
                IncomeEntry.user_id == user_id,
                IncomeEntry.deleted_at.is_(None),
            )
        ).all()
    )
    ord_dates = list(
        db.scalars(
            select(Order.order_date).where(
                Order.user_id == user_id,
                Order.deleted_at.is_(None),
            )
        ).all()
    )
    odo_dates = list(
        db.scalars(
            select(OdometerReading.reading_date).where(
                OdometerReading.user_id == user_id,
                OdometerReading.deleted_at.is_(None),
            )
        ).all()
    )
    fuel_dates = list(
        db.scalars(
            select(FuelLog.log_date).where(
                FuelLog.user_id == user_id,
                FuelLog.deleted_at.is_(None),
            )
        ).all()
    )
    all_dates = sorted(set(inc_dates + ord_dates + odo_dates + fuel_dates))
    return all_dates


def _compute_rule_evaluations(
    db: Session,
    user: User,
) -> dict[str, _RuleEval]:
    all_dates = _collect_user_dates(db, user.id)
    daily_goal = user.daily_goal or Decimal("1000.00")

    days_list = []
    if all_dates:
        min_d, max_d = all_dates[0], all_dates[-1]
        all_range, _ = build_days_range(db, user.id, min_d, max_d, include_lists=False)
        active_set = set(all_dates)
        days_list = [d for d in all_range if d.date in active_set]

    # Sort chronologically for personal-best progression checks
    days_list.sort(key=lambda d: d.date)

    earning_days = [d for d in days_list if d.earnings > Decimal("0.00")]
    earning_dates = [d.date for d in earning_days]
    matched_dates = [d.date for d in days_list if d.tally.status == "matched"]

    best_goal_pct = 0
    goal_hit_meta: dict[str, Any] = {}
    goal_120_meta: dict[str, Any] = {}
    for d in earning_days:
        if daily_goal > Decimal("0.00"):
            pct = int((d.earnings * Decimal("100")) / daily_goal)
            if pct > best_goal_pct:
                best_goal_pct = pct
            if pct >= 100:
                goal_hit_meta = {"date": d.date.isoformat(), "earnings": str(d.earnings)}
            if pct >= 120:
                goal_120_meta = {"date": d.date.isoformat(), "earnings": str(d.earnings)}

    # Best day ever: requires at least 2 distinct earning days where latest exceeds prior peak
    best_day_unlocked = False
    best_day_meta: dict[str, Any] = {}
    if len(earning_days) >= 2:
        prior_peak = Decimal("0.00")
        for idx, d in enumerate(earning_days):
            if idx > 0 and d.earnings > prior_peak:
                best_day_unlocked = True
                best_day_meta = {"date": d.date.isoformat(), "earnings": str(d.earnings)}
            if d.earnings > prior_peak:
                prior_peak = d.earnings

    # Calendar week (Mon-Sun) and Calendar month totals
    week_totals: dict[date, Decimal] = {}
    month_totals: dict[tuple[int, int], Decimal] = {}
    for d in earning_days:
        mon = d.date - timedelta(days=d.date.weekday())
        week_totals[mon] = week_totals.get(mon, Decimal("0.00")) + d.earnings
        mk = (d.date.year, d.date.month)
        month_totals[mk] = month_totals.get(mk, Decimal("0.00")) + d.earnings

    best_week_unlocked = False
    best_week_meta: dict[str, Any] = {}
    ordered_weeks = sorted(week_totals.keys())
    if len(ordered_weeks) >= 2:
        prior_peak_w = Decimal("0.00")
        for idx, wk in enumerate(ordered_weeks):
            val = week_totals[wk]
            if idx > 0 and val > prior_peak_w:
                best_week_unlocked = True
                best_week_meta = {"week_start": wk.isoformat(), "earnings": str(val)}
            if val > prior_peak_w:
                prior_peak_w = val

    best_month_unlocked = False
    best_month_meta: dict[str, Any] = {}
    ordered_months = sorted(month_totals.keys())
    if len(ordered_months) >= 2:
        prior_peak_m = Decimal("0.00")
        for idx, mk in enumerate(ordered_months):
            val = month_totals[mk]
            if idx > 0 and val > prior_peak_m:
                best_month_unlocked = True
                best_month_meta = {"month": f"{mk[0]}-{mk[1]:02d}", "earnings": str(val)}
            if val > prior_peak_m:
                prior_peak_m = val

    # Best per hour (>= 3h shift, >= ₹150/h, beats prior qualifying shift)
    best_hr_unlocked = False
    best_hr_meta: dict[str, Any] = {}
    hr_days = [
        d
        for d in earning_days
        if d.hours_worked >= Decimal("3.0")
        and d.per_hour is not None
        and d.per_hour >= Decimal("150.00")
    ]
    if len(hr_days) >= 2:
        prior_peak_hr = Decimal("0.00")
        for idx, d in enumerate(hr_days):
            val = d.per_hour or Decimal("0.00")
            if idx > 0 and val > prior_peak_hr:
                best_hr_unlocked = True
                best_hr_meta = {"date": d.date.isoformat(), "per_hour": str(val)}
            if val > prior_peak_hr:
                prior_peak_hr = val

    # Best per km (>= 20km day, >= ₹20/km, beats prior qualifying shift)
    best_km_unlocked = False
    best_km_meta: dict[str, Any] = {}
    km_days = [
        d
        for d in earning_days
        if (d.day_km or Decimal("0.0")) >= Decimal("20.0")
        and d.earnings_per_km is not None
        and d.earnings_per_km >= Decimal("20.00")
    ]
    if len(km_days) >= 2:
        prior_peak_km = Decimal("0.00")
        for idx, d in enumerate(km_days):
            val = d.earnings_per_km or Decimal("0.00")
            if idx > 0 and val > prior_peak_km:
                best_km_unlocked = True
                best_km_meta = {"date": d.date.isoformat(), "per_km": str(val)}
            if val > prior_peak_km:
                prior_peak_km = val

    # Best mileage (>= 2 valid segments, latest beats prior peak, >= 40 km/l)
    veh = get_or_create_primary_vehicle(db, user.id)
    _, _, segments = compute_vehicle_fuel_analytics(db, user.id, veh)
    valid_segs = sorted(
        [s for s in segments if s.is_valid_for_average],
        key=lambda s: (s.log_date, s.odometer_km),
    )
    best_mileage_unlocked = False
    best_mileage_meta: dict[str, Any] = {}
    if len(valid_segs) >= 2:
        prior_peak_mil = Decimal("0.0")
        for idx, seg in enumerate(valid_segs):
            if idx > 0 and seg.mileage_km_per_l > prior_peak_mil and seg.mileage_km_per_l >= Decimal("40.0"):
                best_mileage_unlocked = True
                best_mileage_meta = {"date": seg.log_date.isoformat(), "mileage": str(seg.mileage_km_per_l)}
            if seg.mileage_km_per_l > prior_peak_mil:
                prior_peak_mil = seg.mileage_km_per_l

    # Streaks & lifetime volume (single source of truth across active days)
    longest_streak = _max_consecutive_streak(earning_dates)
    longest_matched_streak = _max_consecutive_streak(matched_dates)
    total_orders = sum(d.orders_count for d in days_list)
    total_km_int = int(sum((d.day_km or Decimal("0.0") for d in days_list), Decimal("0.0")))
    distinct_earning_days = len(set(earning_dates))

    # Targets & contributions
    targets = list(
        db.scalars(
            select(Target).where(
                Target.user_id == user.id,
                Target.deleted_at.is_(None),
            )
        ).all()
    )
    contrib_rows = db.execute(
        select(TargetContribution.target_id, TargetContribution.amount).where(
            TargetContribution.user_id == user.id,
            TargetContribution.deleted_at.is_(None),
        )
    ).all()
    paid_by_target: dict[UUID, Decimal] = {}
    for tid, amt in contrib_rows:
        paid_by_target[tid] = paid_by_target.get(tid, Decimal("0.00")) + Decimal(amt)

    max_target_pct = 0
    completed_count = 0
    cleared_debt_count = 0
    best_target_meta: dict[str, Any] = {}
    cleared_meta: dict[str, Any] = {}
    for t in targets:
        paid = paid_by_target.get(t.id, Decimal("0.00"))
        if t.total_amount > Decimal("0.00"):
            pct = int(min(Decimal("100"), (paid * Decimal("100")) / t.total_amount))
            if pct > max_target_pct:
                max_target_pct = pct
                best_target_meta = {"target_name": t.name, "progress": pct}
        if t.status == "completed" or (t.total_amount > 0 and paid >= t.total_amount):
            completed_count += 1
            if t.type in ("loan", "emi"):
                cleared_debt_count += 1
                cleared_meta = {"target_name": t.name}

    return {
        "daily_goal_reached": _RuleEval(best_goal_pct >= 100, min(100, best_goal_pct), goal_hit_meta),
        "daily_goal_20_plus": _RuleEval(best_goal_pct >= 120, min(120, best_goal_pct), goal_120_meta),
        "best_day_ever": _RuleEval(best_day_unlocked, 1 if best_day_unlocked else 0, best_day_meta),
        "best_week_ever": _RuleEval(best_week_unlocked, 1 if best_week_unlocked else 0, best_week_meta),
        "best_month_ever": _RuleEval(best_month_unlocked, 1 if best_month_unlocked else 0, best_month_meta),
        "best_per_hour": _RuleEval(best_hr_unlocked, 1 if best_hr_unlocked else 0, best_hr_meta),
        "best_per_km": _RuleEval(best_km_unlocked, 1 if best_km_unlocked else 0, best_km_meta),
        "best_mileage": _RuleEval(best_mileage_unlocked, 1 if best_mileage_unlocked else 0, best_mileage_meta),
        "first_week_rider": _RuleEval(distinct_earning_days >= 7, min(7, distinct_earning_days), {}),
        "streak_3_days": _RuleEval(longest_streak >= 3, min(3, longest_streak), {"days": longest_streak}),
        "streak_7_days": _RuleEval(longest_streak >= 7, min(7, longest_streak), {"days": longest_streak}),
        "streak_14_days": _RuleEval(longest_streak >= 14, min(14, longest_streak), {"days": longest_streak}),
        "streak_30_days": _RuleEval(longest_streak >= 30, min(30, longest_streak), {"days": longest_streak}),
        "tally_matched_streak_5": _RuleEval(
            longest_matched_streak >= 5,
            min(5, longest_matched_streak),
            {"days": longest_matched_streak},
        ),
        "orders_100": _RuleEval(total_orders >= 100, min(100, total_orders), {"orders": total_orders}),
        "orders_500": _RuleEval(total_orders >= 500, min(500, total_orders), {"orders": total_orders}),
        "km_500": _RuleEval(total_km_int >= 500, min(500, total_km_int), {"km": total_km_int}),
        "km_1000": _RuleEval(total_km_int >= 1000, min(1000, total_km_int), {"km": total_km_int}),
        "target_25": _RuleEval(max_target_pct >= 25, min(25, max_target_pct), best_target_meta),
        "target_50": _RuleEval(max_target_pct >= 50, min(50, max_target_pct), best_target_meta),
        "target_75": _RuleEval(max_target_pct >= 75, min(75, max_target_pct), best_target_meta),
        "target_100": _RuleEval(max_target_pct >= 100, min(100, max_target_pct), best_target_meta),
        "target_completed": _RuleEval(completed_count >= 1, min(1, completed_count), best_target_meta),
        "loan_emi_cleared": _RuleEval(cleared_debt_count >= 1, min(1, cleared_debt_count), cleared_meta),
    }


def evaluate_user_achievements(db: Session, user: User) -> list[Achievement]:
    """Evaluate all catalog rules for user and idempotently insert newly unlocked rows."""
    existing_keys = set(
        db.scalars(
            select(Achievement.key).where(Achievement.user_id == user.id)
        ).all()
    )
    evals = _compute_rule_evaluations(db, user)

    newly_unlocked_keys: list[str] = []
    for defn in ACHIEVEMENT_CATALOG:
        if defn.key in existing_keys:
            continue
        ev = evals.get(defn.key)
        if ev is not None and ev.unlocked:
            stmt = (
                pg_insert(Achievement)
                .values(
                    user_id=user.id,
                    key=defn.key,
                    tier=defn.tier,
                    metadata_json=ev.metadata,
                )
                .on_conflict_do_nothing(constraint="uq_achievement_user_key")
            )
            res = db.execute(stmt)
            if (res.rowcount or 0) > 0:
                newly_unlocked_keys.append(defn.key)

    if newly_unlocked_keys:
        db.commit()
        return list(
            db.scalars(
                select(Achievement).where(
                    Achievement.user_id == user.id,
                    Achievement.key.in_(newly_unlocked_keys),
                )
            ).all()
        )
    return []


def list_user_achievements(db: Session, user: User) -> list[AchievementOut]:
    """Return all catalog achievements merged with earned rows and live locked progress."""
    earned_rows = {
        row.key: row
        for row in db.scalars(
            select(Achievement).where(Achievement.user_id == user.id)
        ).all()
    }
    evals = _compute_rule_evaluations(db, user)

    out: list[AchievementOut] = []
    for defn in ACHIEVEMENT_CATALOG:
        earned = earned_rows.get(defn.key)
        ev = evals.get(defn.key)
        if earned is not None:
            out.append(
                AchievementOut(
                    id=earned.id,
                    key=defn.key,
                    title=defn.title,
                    description=defn.description,
                    tier=defn.tier,
                    category=defn.category,
                    icon_key=defn.icon_key,
                    unlocked=True,
                    earned_at=earned.earned_at,
                    seen_at=earned.seen_at,
                    current_value=defn.target_value,
                    target_value=defn.target_value,
                    progress_percent=100,
                    unit=defn.unit,
                    metadata=earned.metadata_json or {},
                )
            )
        else:
            cur = max(0, min(defn.target_value, ev.current_value if ev else 0))
            pct = int((cur * 100) / defn.target_value) if defn.target_value > 0 else 0
            out.append(
                AchievementOut(
                    id=None,
                    key=defn.key,
                    title=defn.title,
                    description=defn.description,
                    tier=defn.tier,
                    category=defn.category,
                    icon_key=defn.icon_key,
                    unlocked=False,
                    earned_at=None,
                    seen_at=None,
                    current_value=cur,
                    target_value=defn.target_value,
                    progress_percent=min(99, pct),
                    unit=defn.unit,
                    metadata=ev.metadata if ev else {},
                )
            )

    # Sort unlocked first (newest earned first), then locked (closest to completion first)
    out.sort(
        key=lambda a: (
            0 if a.unlocked else 1,
            -(a.earned_at.timestamp() if a.earned_at else 0),
            -a.progress_percent,
        )
    )
    return out


def list_pending_achievements(db: Session, user: User) -> list[AchievementOut]:
    """Return unlocked achievements where seen_at is null, ordered oldest first."""
    rows = db.scalars(
        select(Achievement)
        .where(
            Achievement.user_id == user.id,
            Achievement.seen_at.is_(None),
        )
        .order_by(Achievement.earned_at.asc())
    ).all()

    out: list[AchievementOut] = []
    for row in rows:
        defn = CATALOG_BY_KEY.get(row.key)
        if defn is None:
            continue
        out.append(
            AchievementOut(
                id=row.id,
                key=row.key,
                title=defn.title,
                description=defn.description,
                tier=defn.tier,
                category=defn.category,
                icon_key=defn.icon_key,
                unlocked=True,
                earned_at=row.earned_at,
                seen_at=row.seen_at,
                current_value=defn.target_value,
                target_value=defn.target_value,
                progress_percent=100,
                unit=defn.unit,
                metadata=row.metadata_json or {},
            )
        )
    return out


def mark_achievement_seen(db: Session, user: User, achievement_id: UUID) -> AchievementOut:
    """Mark one earned achievement as seen, enforcing 404 isolation across users."""
    row = db.scalar(
        select(Achievement).where(
            Achievement.id == achievement_id,
            Achievement.user_id == user.id,
        )
    )
    if row is None:
        from app.core.errors import AppError

        raise AppError(status_code=404, detail="Achievement not found", code="not_found")

    if row.seen_at is None:
        from datetime import UTC, datetime

        row.seen_at = datetime.now(UTC)
        db.add(row)
        db.commit()
        db.refresh(row)

    defn = CATALOG_BY_KEY.get(row.key)
    return AchievementOut(
        id=row.id,
        key=row.key,
        title=defn.title if defn else row.key,
        description=defn.description if defn else "",
        tier=defn.tier if defn else row.tier,  # type: ignore[arg-type]
        category=defn.category if defn else "general",
        icon_key=defn.icon_key if defn else "trophy",
        unlocked=True,
        earned_at=row.earned_at,
        seen_at=row.seen_at,
        current_value=defn.target_value if defn else 1,
        target_value=defn.target_value if defn else 1,
        progress_percent=100,
        unit=defn.unit if defn else "",
        metadata=row.metadata_json or {},
    )
