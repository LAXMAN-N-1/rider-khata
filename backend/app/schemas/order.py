from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.core.constants import (
    MAX_DAY_KM,
    MAX_DROP_KM,
    MAX_HOURS_WORKED,
    MAX_ODOMETER_KM,
    MAX_ORDER_PAYOUT,
    MAX_PICKUP_KM,
    MAX_TRIP_ORDER_COUNT,
    today_ist,
)
from app.schemas.common import MAX_MONEY, clean_optional_note, round_money, validate_not_future_date
from app.schemas.fuel import round_1
from app.schemas.income import IncomeOut

OrderKind = Literal["delivered", "cancelled_paid", "other", "bulk"]
KmMode = Literal["split", "total"]
TallyStatus = Literal["no_data", "open", "day_entry_only", "matched", "missing", "check"]
KmTallyStatus = Literal["ok", "check", "no_km"]


class OrderCreate(BaseModel):
    order_date: date = Field(default_factory=today_ist)
    ordered_at: datetime = Field(default_factory=lambda: datetime.now(UTC))
    payout: Decimal = Field(..., ge=0, le=MAX_MONEY)
    tip: Decimal = Field(default=Decimal("0.00"), ge=0, le=MAX_MONEY)
    pickup_km: Decimal = Field(default=Decimal("0.0"), ge=0, le=MAX_PICKUP_KM)
    drop_km: Decimal = Field(default=Decimal("0.0"), ge=0, le=MAX_DROP_KM)
    order_count: int = Field(default=1, ge=0, le=500)
    kind: OrderKind = "delivered"
    km_mode: KmMode = "split"
    restaurant: str | None = Field(default=None, max_length=100)
    note: str | None = None
    client_id: UUID | None = None

    @field_validator("order_date")
    @classmethod
    def check_date(cls, v: date) -> date:
        return validate_not_future_date(v)

    @field_validator("ordered_at")
    @classmethod
    def check_ordered_at(cls, v: datetime) -> datetime:
        dt = v if v.tzinfo is not None else v.replace(tzinfo=UTC)
        if dt > datetime.now(UTC) + timedelta(minutes=10):
            raise ValueError("Order time cannot be in the future")
        return dt

    @field_validator("payout", "tip")
    @classmethod
    def quantize_money(cls, v: Decimal) -> Decimal:
        return round_money(v)

    @field_validator("pickup_km", "drop_km")
    @classmethod
    def quantize_km(cls, v: Decimal) -> Decimal:
        return round_1(v)

    @field_validator("restaurant")
    @classmethod
    def sanitize_restaurant(cls, v: str | None) -> str | None:
        if v is None:
            return None
        cleaned = v.strip()
        return cleaned or None

    @field_validator("note")
    @classmethod
    def sanitize_note(cls, v: str | None) -> str | None:
        return clean_optional_note(v)

    @model_validator(mode="after")
    def validate_bounds(self) -> "OrderCreate":
        if self.km_mode == "total":
            self.pickup_km = Decimal("0.0")
        if self.kind != "bulk":
            if not (1 <= self.order_count <= MAX_TRIP_ORDER_COUNT):
                raise ValueError(
                    f"Order count must be 1 to {MAX_TRIP_ORDER_COUNT} (Single, Double, or Triple)"
                )
            if self.payout > MAX_ORDER_PAYOUT:
                raise ValueError(f"Trip payout cannot exceed ₹{MAX_ORDER_PAYOUT:.0f}")
            if self.tip > MAX_ORDER_PAYOUT:
                raise ValueError(f"Trip tip cannot exceed ₹{MAX_ORDER_PAYOUT:.0f}")
        if self.payout + self.tip <= Decimal("0.00"):
            raise ValueError("Enter payout or tip above 0")
        return self


class OrderUpdate(BaseModel):
    order_date: date | None = None
    ordered_at: datetime | None = None
    payout: Decimal | None = Field(default=None, ge=0, le=MAX_MONEY)
    tip: Decimal | None = Field(default=None, ge=0, le=MAX_MONEY)
    pickup_km: Decimal | None = Field(default=None, ge=0, le=MAX_PICKUP_KM)
    drop_km: Decimal | None = Field(default=None, ge=0, le=MAX_DROP_KM)
    order_count: int | None = Field(default=None, ge=0, le=500)
    kind: OrderKind | None = None
    km_mode: KmMode | None = None
    restaurant: str | None = Field(default=None, max_length=100)
    note: str | None = None

    @field_validator("order_date")
    @classmethod
    def check_date(cls, v: date | None) -> date | None:
        return validate_not_future_date(v) if v is not None else None

    @field_validator("payout", "tip")
    @classmethod
    def quantize_money(cls, v: Decimal | None) -> Decimal | None:
        return round_money(v) if v is not None else None

    @field_validator("pickup_km", "drop_km")
    @classmethod
    def quantize_km(cls, v: Decimal | None) -> Decimal | None:
        return round_1(v) if v is not None else None

    @field_validator("restaurant")
    @classmethod
    def sanitize_restaurant(cls, v: str | None) -> str | None:
        if v is None:
            return None
        cleaned = v.strip()
        return cleaned or None

    @field_validator("note")
    @classmethod
    def sanitize_note(cls, v: str | None) -> str | None:
        return clean_optional_note(v)


class OrderOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    order_date: date
    ordered_at: datetime
    payout: Decimal
    tip: Decimal
    total: Decimal
    pickup_km: Decimal
    drop_km: Decimal
    order_km: Decimal
    order_count: int
    kind: OrderKind
    km_mode: KmMode = "split"
    restaurant: str | None = None
    note: str | None = None
    client_id: UUID | None = None
    per_order: Decimal | None = None
    pay_per_km: Decimal | None = None
    is_low_pay: bool = False
    created_at: datetime
    updated_at: datetime


class OrderListOut(BaseModel):
    items: list[OrderOut]
    total: int
    limit: int
    offset: int
    running_payout: Decimal = Decimal("0.00")
    running_tip: Decimal = Decimal("0.00")
    running_total: Decimal = Decimal("0.00")
    running_orders_count: int = 0
    running_order_km: Decimal = Decimal("0.0")


class DutyStartRequest(BaseModel):
    entry_date: date = Field(default_factory=today_ist)
    odometer_start_km: Decimal = Field(..., ge=0, le=MAX_ODOMETER_KM)
    started_at: datetime = Field(default_factory=lambda: datetime.now(UTC))
    client_id: UUID | None = None

    @field_validator("entry_date")
    @classmethod
    def check_date(cls, v: date) -> date:
        return validate_not_future_date(v)

    @field_validator("odometer_start_km")
    @classmethod
    def quantize_odo(cls, v: Decimal) -> Decimal:
        return round_1(v)


class DutyEndRequest(BaseModel):
    entry_date: date = Field(default_factory=today_ist)
    order_earnings: Decimal = Field(default=Decimal("0.00"), ge=0, le=MAX_MONEY)
    incentive: Decimal = Field(default=Decimal("0.00"), ge=0, le=MAX_MONEY)
    tips: Decimal = Field(default=Decimal("0.00"), ge=0, le=MAX_MONEY)
    orders_count: int = Field(default=0, ge=0, le=9999)
    hours_worked: Decimal = Field(default=Decimal("0.00"), ge=0, le=MAX_HOURS_WORKED)
    odometer_start_km: Decimal | None = Field(default=None, ge=0, le=MAX_ODOMETER_KM)
    odometer_end_km: Decimal | None = Field(default=None, ge=0, le=MAX_ODOMETER_KM)
    duty_started_at: datetime | None = None
    duty_ended_at: datetime = Field(default_factory=lambda: datetime.now(UTC))
    note: str | None = None
    client_id: UUID | None = None

    @field_validator("entry_date")
    @classmethod
    def check_date(cls, v: date) -> date:
        return validate_not_future_date(v)

    @field_validator("order_earnings", "incentive", "tips", "hours_worked")
    @classmethod
    def quantize_money_fields(cls, v: Decimal) -> Decimal:
        return round_money(v)

    @field_validator("odometer_start_km", "odometer_end_km")
    @classmethod
    def quantize_odo(cls, v: Decimal | None) -> Decimal | None:
        return round_1(v) if v is not None else None

    @field_validator("note")
    @classmethod
    def sanitize_note(cls, v: str | None) -> str | None:
        return clean_optional_note(v)

    @model_validator(mode="after")
    def validate_duty_end(self) -> "DutyEndRequest":
        if (self.order_earnings + self.incentive + self.tips) <= Decimal("0.00") and (
            self.hours_worked <= Decimal("0.00")
        ):
            raise ValueError("Enter earnings above 0, or log hours worked")
        if self.odometer_start_km is not None and self.odometer_end_km is not None:
            if self.odometer_end_km <= self.odometer_start_km:
                raise ValueError("End odometer must be greater than start odometer")
            if (self.odometer_end_km - self.odometer_start_km) > MAX_DAY_KM:
                raise ValueError(f"Day km cannot exceed {MAX_DAY_KM:.0f} km")
        return self


class DayEntryUpsertRequest(BaseModel):
    order_earnings: Decimal = Field(default=Decimal("0.00"), ge=0, le=MAX_MONEY)
    incentive: Decimal = Field(default=Decimal("0.00"), ge=0, le=MAX_MONEY)
    tips: Decimal = Field(default=Decimal("0.00"), ge=0, le=MAX_MONEY)
    orders_count: int = Field(default=0, ge=0, le=9999)
    hours_worked: Decimal = Field(default=Decimal("0.00"), ge=0, le=MAX_HOURS_WORKED)
    odometer_start_km: Decimal | None = Field(default=None, ge=0, le=MAX_ODOMETER_KM)
    odometer_end_km: Decimal | None = Field(default=None, ge=0, le=MAX_ODOMETER_KM)
    duty_started_at: datetime | None = None
    duty_ended_at: datetime | None = None
    note: str | None = None
    client_id: UUID | None = None

    @field_validator("order_earnings", "incentive", "tips", "hours_worked")
    @classmethod
    def quantize_money_fields(cls, v: Decimal) -> Decimal:
        return round_money(v)

    @field_validator("odometer_start_km", "odometer_end_km")
    @classmethod
    def quantize_odo(cls, v: Decimal | None) -> Decimal | None:
        return round_1(v) if v is not None else None

    @field_validator("note")
    @classmethod
    def sanitize_note(cls, v: str | None) -> str | None:
        return clean_optional_note(v)

    @model_validator(mode="after")
    def validate_day_entry(self) -> "DayEntryUpsertRequest":
        if (self.order_earnings + self.incentive + self.tips) <= Decimal("0.00") and (
            self.hours_worked <= Decimal("0.00")
        ):
            raise ValueError("Enter earnings above 0, or log hours worked")
        if self.odometer_start_km is not None and self.odometer_end_km is not None:
            if self.odometer_end_km <= self.odometer_start_km:
                raise ValueError("End odometer must be greater than start odometer")
            if (self.odometer_end_km - self.odometer_start_km) > MAX_DAY_KM:
                raise ValueError(f"Day km cannot exceed {MAX_DAY_KM:.0f} km")
        return self


class DuplicateBackupItemOut(BaseModel):
    backup_id: UUID
    order_earnings: Decimal
    incentive: Decimal
    tips: Decimal
    total: Decimal
    orders_count: int
    hours_worked: Decimal
    archived_at: datetime


class DuplicateNoticeOut(BaseModel):
    entry_date: date
    removed_count: int
    message: str
    items: list[DuplicateBackupItemOut] = Field(default_factory=list)


class BulkMissingRequest(BaseModel):
    client_id: UUID | None = None


class DayTallySummary(BaseModel):
    status: TallyStatus = "no_data"
    badge_label: str = "No entries"
    tally_note: str | None = None
    action_label: str | None = None
    earnings_diff: Decimal = Decimal("0.00")
    tips_diff: Decimal = Decimal("0.00")
    count_diff: int = 0
    km_status: KmTallyStatus = "no_km"
    can_resolve_missing: bool = False
    missing_payout: Decimal = Decimal("0.00")
    missing_orders_count: int = 0
    orders_payout_sum: Decimal = Decimal("0.00")
    orders_tip_sum: Decimal = Decimal("0.00")
    orders_count_sum: int = 0
    day_entry_order_earnings: Decimal = Decimal("0.00")
    day_entry_incentive: Decimal = Decimal("0.00")
    day_entry_tips: Decimal = Decimal("0.00")
    day_entry_orders_count: int = 0


class DayFuelMetrics(BaseModel):
    litres: Decimal | None = None
    fuel_used_cost: Decimal | None = None
    petrol_bought: Decimal = Decimal("0.00")
    day_mileage_km_l: Decimal | None = None
    cost_per_km: Decimal | None = None
    confidence: Literal["verified", "estimated", "insufficient_data"] = "insufficient_data"
    calibration_status: Literal["ready", "need_2_full_fills"] = "need_2_full_fills"
    full_fills_count: int = 0


class DayMetricsOut(BaseModel):
    date: date
    earnings: Decimal = Decimal("0.00")
    earnings_source: Literal["day_entry", "orders", "none"] = "none"
    spend: Decimal = Decimal("0.00")
    net_profit: Decimal = Decimal("0.00")
    keep_percent: Decimal = Decimal("0.00")
    orders_count: int = 0
    hours_worked: Decimal = Decimal("0.00")
    per_order: Decimal | None = None
    per_hour: Decimal | None = None
    order_km: Decimal = Decimal("0.0")
    day_km: Decimal | None = None
    dead_km: Decimal | None = None
    productive_km_percent: Decimal | None = None
    earnings_per_km: Decimal | None = None
    pay_per_order_km: Decimal | None = None
    income_after_fuel: Decimal | None = None
    income_after_fuel_per_km: Decimal | None = None
    duty_state: Literal["not_started", "in_progress", "closed"] = "not_started"
    odometer_start_km: Decimal | None = None
    odometer_end_km: Decimal | None = None
    duty_started_at: datetime | None = None
    duty_ended_at: datetime | None = None
    day_entry_id: UUID | None = None
    day_entry_client_id: UUID | None = None
    duplicate_notice: DuplicateNoticeOut | None = None
    tally: DayTallySummary
    fuel: DayFuelMetrics
    warnings: list[str] = Field(default_factory=list)
    orders: list[OrderOut] = Field(default_factory=list)
    day_entries: list[IncomeOut] = Field(default_factory=list)


class DayMetricsListOut(BaseModel):
    from_date: date
    to_date: date
    items: list[DayMetricsOut]
