from datetime import date
from decimal import Decimal
from typing import Literal
from uuid import UUID

from pydantic import BaseModel

ReportPeriod = Literal["week", "month"]


class IncomeSplitTotals(BaseModel):
    order_earnings: Decimal
    incentive: Decimal
    tips: Decimal
    total: Decimal


class IncomeSplitPercentages(BaseModel):
    order_earnings: Decimal
    incentive: Decimal
    tips: Decimal


class BestDayOut(BaseModel):
    date: date
    income: Decimal


class TopSpendCategoryOut(BaseModel):
    category: str
    category_id: UUID | None = None
    category_name: str | None = None
    color: str | None = None
    icon: str | None = None
    amount: Decimal
    percent: Decimal


class PeriodChangeOut(BaseModel):
    income_percent: Decimal | None
    spend_percent: Decimal | None
    net_percent: Decimal | None


class SmartInsightOut(BaseModel):
    code: str
    title: str
    tone: Literal["positive", "warning", "info"]


class ReportFuelSummary(BaseModel):
    km_ridden: Decimal = Decimal("0.0")
    litres: Decimal = Decimal("0.00")
    fuel_cost: Decimal = Decimal("0.00")
    petrol_bought: Decimal = Decimal("0.00")
    fuel_log_cost: Decimal = Decimal("0.00")
    fuel_used_litres: Decimal | None = None
    fuel_used_cost: Decimal | None = None
    fuel_confidence: Literal["verified", "estimated", "insufficient_data"] = "insufficient_data"
    average_mileage: Decimal | None = None
    average_price_per_litre: Decimal | None = None
    fuel_cost_per_km: Decimal | None = None
    earnings_per_km: Decimal | None = None
    income_after_fuel: Decimal | None = None
    net_after_fuel: Decimal | None = None
    fuel_percent_of_income: Decimal | None = None
    km_coverage_days: int = 0
    total_logged_days: int = 0
    unlinked_petrol_count: int = 0
    full_fills_count: int = 0
    calibration_status: Literal["ready", "need_2_full_fills"] = "need_2_full_fills"


class ReportSummaryOut(BaseModel):
    period: ReportPeriod
    from_date: date
    to_date: date
    prev_from_date: date
    prev_to_date: date
    income: IncomeSplitTotals
    spend_total: Decimal
    net_profit: Decimal
    contributions_total: Decimal
    orders_count: int
    hours_worked: Decimal
    per_order: Decimal | None
    per_hour: Decimal | None
    best_day: BestDayOut | None
    top_spend_category: TopSpendCategoryOut | None
    change_vs_previous: PeriodChangeOut
    insights: list[SmartInsightOut]
    fuel: ReportFuelSummary | None = None


class DailyIncomePoint(BaseModel):
    date: date
    order_earnings: Decimal
    incentive: Decimal
    tips: Decimal
    total: Decimal
    orders_count: int
    hours_worked: Decimal


class BestWeekdayOut(BaseModel):
    weekday: int
    weekday_name: str
    average_income: Decimal
    days_logged: int


class HourlyEarningSlotOut(BaseModel):
    hour: int
    label: str
    earnings: Decimal
    orders_count: int
    hours_logged: int = 1


class OrderMixItemOut(BaseModel):
    order_count: int
    label: str
    trips_count: int
    orders_count: int
    share_percent: Decimal
    total_payout: Decimal
    avg_payout_per_trip: Decimal
    avg_payout_per_order: Decimal
    avg_pay_per_km: Decimal | None = None


class IncomeAnalysisOut(BaseModel):
    period: ReportPeriod
    from_date: date
    to_date: date
    total_income: Decimal
    daily_series: list[DailyIncomePoint]
    split_percentages: IncomeSplitPercentages
    best_weekday: BestWeekdayOut | None
    per_order: Decimal | None
    per_hour: Decimal | None
    previous_income_total: Decimal
    change_percent: Decimal | None
    order_km: Decimal = Decimal("0.0")
    day_km: Decimal = Decimal("0.0")
    dead_km: Decimal = Decimal("0.0")
    productive_km_percent: Decimal | None = None
    pay_per_order_km: Decimal | None = None
    earnings_per_km: Decimal | None = None
    km_coverage_days: int = 0
    total_logged_days: int = 0
    best_time_slot: HourlyEarningSlotOut | None = None
    hourly_slots: list[HourlyEarningSlotOut] = []
    order_mix: list[OrderMixItemOut] = []
    order_mix_insight: str | None = None


class SpendCategoryBreakdownItem(BaseModel):
    category: str
    category_id: UUID | None = None
    category_name: str | None = None
    color: str | None = None
    icon: str | None = None
    amount: Decimal
    percent: Decimal


class DailySpendPoint(BaseModel):
    date: date
    amount: Decimal


class SpendAnalysisOut(BaseModel):
    period: ReportPeriod
    from_date: date
    to_date: date
    total: Decimal
    categories: list[SpendCategoryBreakdownItem]
    daily_series: list[DailySpendPoint]
    previous_spend_total: Decimal
    change_percent: Decimal | None
