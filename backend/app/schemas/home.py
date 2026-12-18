from datetime import date
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, Field

from app.schemas.dashboard import DashboardFuelSummary, DashboardTargetSummary
from app.schemas.report import SmartInsightOut
from app.schemas.spend import SpendOut

HomePeriod = Literal["today", "week", "month"]
HomeMetric = Literal["earnings", "profit"]


class HomeMoneyOut(BaseModel):
    period: HomePeriod
    metric: HomeMetric
    from_date: date
    to_date: date
    prev_from_date: date
    prev_to_date: date
    headline_amount: Decimal
    earned: Decimal
    spent: Decimal
    net_profit: Decimal
    keep_percent: Decimal
    previous_headline_amount: Decimal
    change_percent: Decimal | None = None
    daily_goal: Decimal
    goal_target_for_period: Decimal
    goal_progress_percent: Decimal
    goal_reached: bool
    days_elapsed: int
    total_days_in_period: int
    orders_count: int
    hours_worked: Decimal
    per_order: Decimal | None = None
    day_km: Decimal | None = None
    earnings_per_km: Decimal | None = None
    km_coverage_days: int = 0
    total_logged_days: int = 0
    today_duty_state: Literal["not_started", "in_progress", "closed"] = "not_started"
    today_tally_status: Literal[
        "no_data",
        "open",
        "day_entry_only",
        "matched",
        "missing",
        "check",
    ] = "no_data"
    today_tally_label: str = "No entries"
    today_tally_note: str | None = None
    today_earnings_source: Literal["day_entry", "orders", "none"] = "none"
    today_orders_count: int = 0
    today_hours_worked: Decimal = Decimal("0.00")
    today_day_km: Decimal | None = None
    today_order_km: Decimal = Decimal("0.0")
    today_per_order: Decimal | None = None
    monday_recap: str | None = None
    due_soon_targets_count: int = 0
    fuel: DashboardFuelSummary | None = None
    insights: list[SmartInsightOut] = Field(default_factory=list)
    top_targets: list[DashboardTargetSummary] = Field(default_factory=list)
    recent_spends: list[SpendOut] = Field(default_factory=list)
