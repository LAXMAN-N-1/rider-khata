from datetime import date, timedelta
from decimal import Decimal

from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.constants import today_ist
from app.core.db import get_db
from app.core.deps import get_current_user
from app.models.spend import SpendEntry
from app.models.user import User
from app.models.vehicle import FuelLog
from app.schemas.common import round_money
from app.schemas.dashboard import (
    DashboardFuelSummary,
    DashboardTodayOut,
    Last7DaysSummary,
    TodayIncomeSummary,
)
from app.services.categories import build_category_lookup, spend_to_out
from app.services.day_metrics import (
    build_days_range,
    build_period_metrics,
    get_rolling_saved_total,
)
from app.services.fuel import (
    build_fuel_estimate,
    build_fuel_summary,
    get_or_create_primary_vehicle,
)
from app.services.targets import get_top_dashboard_targets

router = APIRouter(prefix="/dashboard", tags=["dashboard"])


@router.get("/today", response_model=DashboardTodayOut)
def get_dashboard_today(
    target_date: date | None = Query(default=None, alias="date"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DashboardTodayOut:
    """Return today's earnings/spend summary, goal progress, rolling 7-day totals, and fuel summary."""
    ref_date = target_date or today_ist()
    window_start = ref_date - timedelta(days=6)
    vehicle = get_or_create_primary_vehicle(db, current_user.id)

    today_days, _ = build_days_range(
        db,
        current_user.id,
        ref_date,
        ref_date,
        vehicle=vehicle,
        include_lists=False,
    )
    today_m = today_days[0]

    if today_m.earnings_source == "day_entry":
        order_earnings = today_m.tally.day_entry_order_earnings
        incentive = today_m.tally.day_entry_incentive
        tips = today_m.tally.day_entry_tips
    elif today_m.earnings_source == "orders":
        order_earnings = today_m.tally.orders_payout_sum
        incentive = Decimal("0.00")
        tips = today_m.tally.orders_tip_sum
    else:
        order_earnings = Decimal("0.00")
        incentive = Decimal("0.00")
        tips = Decimal("0.00")

    today_income_total = today_m.earnings
    today_spend = today_m.spend
    net_profit = today_m.net_profit
    keep_percent = today_m.keep_percent

    daily_goal = round_money(current_user.daily_goal)
    if daily_goal > Decimal("0.00"):
        goal_progress = min(
            Decimal("100.00"),
            round_money((today_income_total / daily_goal) * Decimal("100")),
        )
    else:
        goal_progress = Decimal("0.00")
    goal_reached = daily_goal > Decimal("0.00") and today_income_total >= daily_goal

    rolling_pm = build_period_metrics(
        db,
        current_user.id,
        window_start,
        ref_date,
        vehicle=vehicle,
    )
    rolling_saved = get_rolling_saved_total(db, current_user.id, window_start, ref_date)

    top_targets = get_top_dashboard_targets(
        db,
        current_user.id,
        limit=3,
        ref_date=ref_date,
    )

    recent_spend_rows = db.scalars(
        select(SpendEntry)
        .where(
            SpendEntry.user_id == current_user.id,
            SpendEntry.deleted_at.is_(None),
        )
        .order_by(SpendEntry.entry_date.desc(), SpendEntry.created_at.desc())
        .limit(5)
    ).all()

    by_id, by_slug = build_category_lookup(db, current_user.id)
    spend_ids = [row.id for row in recent_spend_rows]
    fuel_map: dict = {}
    if spend_ids:
        fuel_rows = db.execute(
            select(FuelLog.spend_entry_id, FuelLog.id).where(
                FuelLog.user_id == current_user.id,
                FuelLog.deleted_at.is_(None),
                FuelLog.spend_entry_id.in_(spend_ids),
            )
        ).all()
        fuel_map = {sid: fid for sid, fid in fuel_rows if sid is not None}

    fuel_week = build_fuel_summary(
        db,
        current_user.id,
        "week",
        ref_date,
        vehicle_id=vehicle.id,
        custom_from=window_start,
        custom_to=ref_date,
    )
    fuel_est = build_fuel_estimate(
        db,
        current_user.id,
        vehicle_id=vehicle.id,
        ref_date=ref_date,
    )

    fuel_block = DashboardFuelSummary(
        last_mileage=fuel_week.last_fill_mileage,
        average_mileage=fuel_week.lifetime_avg_mileage if fuel_week.valid_segments_count > 0 else None,
        km_since_last_fill=fuel_week.km_since_last_fill,
        fuel_cost_this_week=fuel_week.petrol_bought,
        estimated_fuel_today=today_m.fuel.fuel_used_cost,
        net_after_fuel_today=today_m.income_after_fuel,
        estimated_range_km=fuel_est.estimated_range_km,
        low_range_warning=fuel_est.low_range_warning,
        last_odometer_km=fuel_week.last_odometer_km,
        last_rate_per_litre=fuel_week.last_rate_per_litre,
        unlinked_petrol_count=fuel_week.unlinked_petrol_count,
        full_fills_count=fuel_week.full_fills_count,
        calibration_status=fuel_week.calibration_status,
        fuel_confidence=today_m.fuel.confidence,
    )

    return DashboardTodayOut(
        date=ref_date,
        today_income=TodayIncomeSummary(
            order_earnings=order_earnings,
            incentive=incentive,
            tips=tips,
            total=today_income_total,
            orders_count=today_m.orders_count,
            hours_worked=today_m.hours_worked,
        ),
        today_spend=today_spend,
        net_profit=net_profit,
        keep_percent=keep_percent,
        daily_goal=daily_goal,
        goal_progress_percent=goal_progress,
        goal_reached=goal_reached,
        last_7_days=Last7DaysSummary(
            from_date=window_start,
            to_date=ref_date,
            income=rolling_pm.earnings_total,
            spend=rolling_pm.spend_total,
            saved=rolling_saved,
        ),
        top_targets=top_targets,
        recent_spends=[
            spend_to_out(row, by_id, by_slug, fuel_log_id=fuel_map.get(row.id))
            for row in recent_spend_rows
        ],
        fuel=fuel_block,
    )
