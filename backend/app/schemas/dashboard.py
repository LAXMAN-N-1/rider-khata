from datetime import date
from decimal import Decimal
from uuid import UUID

from pydantic import BaseModel

from app.schemas.spend import SpendOut


class TodayIncomeSummary(BaseModel):
    order_earnings: Decimal
    incentive: Decimal
    tips: Decimal
    total: Decimal
    orders_count: int
    hours_worked: Decimal


class Last7DaysSummary(BaseModel):
    from_date: date
    to_date: date
    income: Decimal
    spend: Decimal
    saved: Decimal


class DashboardTargetSummary(BaseModel):
    id: UUID
    name: str
    type: str
    total_amount: Decimal
    paid: Decimal
    remaining: Decimal
    progress_percent: Decimal
    deadline: date | None


class DashboardFuelSummary(BaseModel):
    last_mileage: Decimal | None = None
    average_mileage: Decimal | None = None
    km_since_last_fill: Decimal | None = None
    fuel_cost_this_week: Decimal = Decimal("0.00")
    estimated_fuel_today: Decimal | None = None
    net_after_fuel_today: Decimal | None = None
    estimated_range_km: Decimal | None = None
    low_range_warning: bool = False
    last_odometer_km: Decimal | None = None
    last_rate_per_litre: Decimal | None = None
    unlinked_petrol_count: int = 0
    full_fills_count: int = 0
    calibration_status: str = "need_2_full_fills"
    fuel_confidence: str = "insufficient_data"


class DashboardTodayOut(BaseModel):
    date: date
    today_income: TodayIncomeSummary
    today_spend: Decimal
    net_profit: Decimal
    keep_percent: Decimal
    daily_goal: Decimal
    goal_progress_percent: Decimal
    goal_reached: bool
    last_7_days: Last7DaysSummary
    top_targets: list[DashboardTargetSummary]
    recent_spends: list[SpendOut]
    fuel: DashboardFuelSummary | None = None
