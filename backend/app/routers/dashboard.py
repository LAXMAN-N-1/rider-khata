from datetime import date, timedelta
from decimal import Decimal

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.constants import today_ist
from app.core.db import get_db
from app.core.deps import get_current_user
from app.models.income import IncomeEntry
from app.models.spend import SpendEntry
from app.models.target import TargetContribution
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
from app.services.fuel import (
    build_fuel_estimate,
    build_fuel_summary,
    compute_daily_km_map,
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
    """Return today's earnings/spend summary, goal progress, rolling 7-day totals, and recent spends."""
    ref_date = target_date or today_ist()
    window_start = ref_date - timedelta(days=6)

    today_income_row = db.execute(
        select(
            func.coalesce(func.sum(IncomeEntry.order_earnings), 0),
            func.coalesce(func.sum(IncomeEntry.incentive), 0),
            func.coalesce(func.sum(IncomeEntry.tips), 0),
            func.coalesce(func.sum(IncomeEntry.orders_count), 0),
            func.coalesce(func.sum(IncomeEntry.hours_worked), 0),
        ).where(
            IncomeEntry.user_id == current_user.id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date == ref_date,
        )
    ).one()

    order_earnings = round_money(Decimal(today_income_row[0]))
    incentive = round_money(Decimal(today_income_row[1]))
    tips = round_money(Decimal(today_income_row[2]))
    orders_count = int(today_income_row[3])
    hours_worked = round_money(Decimal(today_income_row[4]))
    today_income_total = round_money(order_earnings + incentive + tips)

    today_spend_raw = db.scalar(
        select(func.coalesce(func.sum(SpendEntry.amount), 0)).where(
            SpendEntry.user_id == current_user.id,
            SpendEntry.deleted_at.is_(None),
            SpendEntry.entry_date == ref_date,
        )
    )
    today_spend = round_money(Decimal(today_spend_raw or 0))
    net_profit = round_money(today_income_total - today_spend)

    if today_income_total > Decimal("0.00"):
        keep_percent = round_money((net_profit / today_income_total) * Decimal("100"))
    else:
        keep_percent = Decimal("0.00")

    daily_goal = round_money(current_user.daily_goal)
    if daily_goal > Decimal("0.00"):
        goal_progress = min(
            Decimal("100.00"),
            round_money((today_income_total / daily_goal) * Decimal("100")),
        )
    else:
        goal_progress = Decimal("0.00")
    goal_reached = daily_goal > Decimal("0.00") and today_income_total >= daily_goal

    rolling_income_raw = db.scalar(
        select(
            func.coalesce(
                func.sum(IncomeEntry.order_earnings + IncomeEntry.incentive + IncomeEntry.tips),
                0,
            )
        ).where(
            IncomeEntry.user_id == current_user.id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date >= window_start,
            IncomeEntry.entry_date <= ref_date,
        )
    )
    rolling_spend_raw = db.scalar(
        select(func.coalesce(func.sum(SpendEntry.amount), 0)).where(
            SpendEntry.user_id == current_user.id,
            SpendEntry.deleted_at.is_(None),
            SpendEntry.entry_date >= window_start,
            SpendEntry.entry_date <= ref_date,
        )
    )
    rolling_saved_raw = db.scalar(
        select(func.coalesce(func.sum(TargetContribution.amount), 0)).where(
            TargetContribution.user_id == current_user.id,
            TargetContribution.deleted_at.is_(None),
            TargetContribution.contribution_date >= window_start,
            TargetContribution.contribution_date <= ref_date,
        )
    )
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

    vehicle = get_or_create_primary_vehicle(db, current_user.id)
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
    today_km_map = compute_daily_km_map(db, current_user.id, vehicle.id, ref_date, ref_date)
    today_km = today_km_map.get(ref_date)
    est_fuel_today: Decimal | None = None
    net_after_fuel_today: Decimal | None = None
    if today_km is not None and today_km > Decimal("0.0") and fuel_week.fuel_cost_per_km is not None:
        est_fuel_today = round_money(today_km * fuel_week.fuel_cost_per_km)
        net_after_fuel_today = round_money(today_income_total - est_fuel_today)

    fuel_block = DashboardFuelSummary(
        last_mileage=fuel_week.last_fill_mileage,
        average_mileage=fuel_week.lifetime_avg_mileage or fuel_week.average_mileage,
        km_since_last_fill=fuel_week.km_since_last_fill,
        fuel_cost_this_week=fuel_week.fuel_cost,
        estimated_fuel_today=est_fuel_today,
        net_after_fuel_today=net_after_fuel_today,
        estimated_range_km=fuel_est.estimated_range_km,
        low_range_warning=fuel_est.low_range_warning,
        last_odometer_km=fuel_week.last_odometer_km,
        last_rate_per_litre=fuel_week.last_rate_per_litre,
    )

    return DashboardTodayOut(
        date=ref_date,
        today_income=TodayIncomeSummary(
            order_earnings=order_earnings,
            incentive=incentive,
            tips=tips,
            total=today_income_total,
            orders_count=orders_count,
            hours_worked=hours_worked,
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
            income=round_money(Decimal(rolling_income_raw or 0)),
            spend=round_money(Decimal(rolling_spend_raw or 0)),
            saved=round_money(Decimal(rolling_saved_raw or 0)),
        ),
        top_targets=top_targets,
        recent_spends=[
            spend_to_out(row, by_id, by_slug, fuel_log_id=fuel_map.get(row.id))
            for row in recent_spend_rows
        ],
        fuel=fuel_block,
    )
