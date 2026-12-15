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
