from datetime import date, datetime
from decimal import ROUND_HALF_UP, Decimal
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.core.constants import (
    MAX_FUEL_LITRES,
    MAX_FUEL_PRICE_PER_LITRE,
    MAX_ODOMETER_KM,
    MIN_FUEL_LITRES,
    MIN_FUEL_PRICE_PER_LITRE,
    today_ist,
)
from app.schemas.common import MAX_MONEY, clean_optional_note, round_money, validate_not_future_date

FuelPeriod = Literal["week", "month", "all"]


def round_1(value: Decimal) -> Decimal:
    """Round km / mileage values to 1 decimal place."""
    return value.quantize(Decimal("0.1"), rounding=ROUND_HALF_UP)


def round_2(value: Decimal) -> Decimal:
    """Round litres / price values to 2 decimal places."""
    return value.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


class VehicleOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    name: str
    fuel_type: str
    tank_capacity_l: Decimal | None = None
    initial_odometer_km: Decimal | None = None
    archived_at: datetime | None = None
    created_at: datetime
    updated_at: datetime


class VehicleUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=60)
    fuel_type: Literal["petrol", "cng", "electric"] | None = None
    tank_capacity_l: Decimal | None = Field(default=None, gt=0, le=Decimal("100.00"))
    initial_odometer_km: Decimal | None = Field(default=None, ge=0, le=MAX_ODOMETER_KM)

    @field_validator("name")
    @classmethod
    def clean_name(cls, v: str | None) -> str | None:
        if v is None:
            return None
        cleaned = v.strip()
        if not cleaned:
            raise ValueError("Vehicle name cannot be empty")
        return cleaned

    @field_validator("tank_capacity_l")
    @classmethod
    def quantize_tank(cls, v: Decimal | None) -> Decimal | None:
        return round_2(v) if v is not None else None

    @field_validator("initial_odometer_km")
    @classmethod
    def quantize_odo(cls, v: Decimal | None) -> Decimal | None:
        return round_1(v) if v is not None else None


class FuelLogCreate(BaseModel):
    vehicle_id: UUID | None = None
    log_date: date = Field(default_factory=today_ist)
    odometer_km: Decimal = Field(..., ge=0, le=MAX_ODOMETER_KM)
    litres: Decimal = Field(..., ge=MIN_FUEL_LITRES, le=MAX_FUEL_LITRES)
    price_per_litre: Decimal = Field(
        ...,
        ge=MIN_FUEL_PRICE_PER_LITRE,
        le=MAX_FUEL_PRICE_PER_LITRE,
    )
    amount: Decimal = Field(..., gt=0, le=MAX_MONEY)
    is_full_tank: bool = True
    odometer_reset: bool = False
    spend_entry_id: UUID | None = None
    note: str | None = None
    pump: str | None = Field(default=None, max_length=80)
    client_id: UUID | None = None

    @field_validator("log_date")
    @classmethod
    def check_date(cls, v: date) -> date:
        return validate_not_future_date(v)

    @field_validator("odometer_km")
    @classmethod
    def quantize_odo(cls, v: Decimal) -> Decimal:
        return round_1(v)

    @field_validator("litres", "price_per_litre")
    @classmethod
    def quantize_two(cls, v: Decimal) -> Decimal:
        return round_2(v)

    @field_validator("amount")
    @classmethod
    def quantize_amt(cls, v: Decimal) -> Decimal:
        return round_money(v)

    @field_validator("note")
    @classmethod
    def sanitize_note(cls, v: str | None) -> str | None:
        return clean_optional_note(v)

    @field_validator("pump")
    @classmethod
    def sanitize_pump(cls, v: str | None) -> str | None:
        if v is None:
            return None
        cleaned = v.strip()
        return cleaned or None

    @model_validator(mode="after")
    def validate_amount_consistency(self) -> "FuelLogCreate":
        expected = round_money(self.litres * self.price_per_litre)
        if abs(self.amount - expected) > Decimal("1.00"):
            raise ValueError(
                f"Amount ({self.amount}) must match litres × price ({expected}) within ₹1"
            )
        return self


class FuelLogUpdate(BaseModel):
    log_date: date | None = None
    odometer_km: Decimal | None = Field(default=None, ge=0, le=MAX_ODOMETER_KM)
    litres: Decimal | None = Field(default=None, ge=MIN_FUEL_LITRES, le=MAX_FUEL_LITRES)
    price_per_litre: Decimal | None = Field(
        default=None,
        ge=MIN_FUEL_PRICE_PER_LITRE,
        le=MAX_FUEL_PRICE_PER_LITRE,
    )
    amount: Decimal | None = Field(default=None, gt=0, le=MAX_MONEY)
    is_full_tank: bool | None = None
    odometer_reset: bool | None = None
    mileage_confirmed: bool | None = None
    note: str | None = None
    pump: str | None = Field(default=None, max_length=80)

    @field_validator("log_date")
    @classmethod
    def check_date(cls, v: date | None) -> date | None:
        return validate_not_future_date(v) if v is not None else None

    @field_validator("odometer_km")
    @classmethod
    def quantize_odo(cls, v: Decimal | None) -> Decimal | None:
        return round_1(v) if v is not None else None

    @field_validator("litres", "price_per_litre")
    @classmethod
    def quantize_two(cls, v: Decimal | None) -> Decimal | None:
        return round_2(v) if v is not None else None

    @field_validator("amount")
    @classmethod
    def quantize_amt(cls, v: Decimal | None) -> Decimal | None:
        return round_money(v) if v is not None else None

    @field_validator("note")
    @classmethod
    def sanitize_note(cls, v: str | None) -> str | None:
        return clean_optional_note(v)

    @field_validator("pump")
    @classmethod
    def sanitize_pump(cls, v: str | None) -> str | None:
        if v is None:
            return None
        cleaned = v.strip()
        return cleaned or None


class FuelLogOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    vehicle_id: UUID
    log_date: date
    odometer_km: Decimal
    litres: Decimal
    price_per_litre: Decimal
    amount: Decimal
    is_full_tank: bool
    odometer_reset: bool
    mileage_confirmed: bool
    spend_entry_id: UUID | None = None
    note: str | None = None
    pump: str | None = None
    client_id: UUID | None = None
    created_at: datetime
    updated_at: datetime

    # Computed segment fields (never stored)
    mileage_km_per_l: Decimal | None = None
    cost_per_km: Decimal | None = None
    distance_since_last_fill_km: Decimal | None = None
    segment_distance_km: Decimal | None = None
    segment_litres: Decimal | None = None
    is_suspicious: bool = False
    warnings: list[str] = Field(default_factory=list)


class FuelLogListOut(BaseModel):
    items: list[FuelLogOut]
    total: int
    limit: int
    offset: int


class FuelInsightOut(BaseModel):
    code: str
    title: str
    tone: Literal["positive", "warning", "info"]


class UnlinkedPetrolSpendOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    entry_date: date
    amount: Decimal
    category: str
    category_name: str | None = None
    note: str | None = None
    created_at: datetime


class UnlinkedPetrolSpendListOut(BaseModel):
    items: list[UnlinkedPetrolSpendOut]
    total: int
    total_amount: Decimal = Decimal("0.00")


class FuelSummaryOut(BaseModel):
    period: FuelPeriod
    from_date: date | None = None
    to_date: date | None = None
    vehicle: VehicleOut
    km_ridden: Decimal
    litres: Decimal
    fuel_cost: Decimal
    petrol_bought: Decimal = Decimal("0.00")
    fuel_log_cost: Decimal = Decimal("0.00")
    fuel_used_litres: Decimal | None = None
    fuel_used_cost: Decimal | None = None
    fuel_confidence: Literal["verified", "estimated", "insufficient_data"] = "insufficient_data"
    fills_count: int
    average_mileage: Decimal | None = None
    average_price_per_litre: Decimal | None = None
    fuel_cost_per_km: Decimal | None = None
    fuel_percent_of_income: Decimal | None = None
    earnings_per_km: Decimal | None = None
    income_after_fuel: Decimal | None = None
    net_after_fuel: Decimal | None = None
    km_coverage_days: int = 0
    total_logged_days: int = 0
    unlinked_petrol_count: int = 0
    unlinked_petrol_amount: Decimal = Decimal("0.00")
    full_fills_count: int = 0
    calibration_status: Literal["ready", "need_2_full_fills"] = "need_2_full_fills"
    needs_calibration_nudge: bool = False
    lifetime_avg_mileage: Decimal | None = None
    last_5_avg_mileage: Decimal | None = None
    best_mileage: Decimal | None = None
    worst_mileage: Decimal | None = None
    last_fill_mileage: Decimal | None = None
    last_fill_vs_avg_delta: Decimal | None = None
    last_rate_per_litre: Decimal | None = None
    last_is_full_tank: bool | None = None
    last_odometer_km: Decimal | None = None
    km_since_last_fill: Decimal | None = None
    valid_segments_count: int = 0
    total_fills_count: int = 0
    insights: list[FuelInsightOut] = Field(default_factory=list)


class FuelMileagePoint(BaseModel):
    log_id: UUID
    date: date
    odometer_km: Decimal
    distance_km: Decimal
    litres: Decimal
    cost: Decimal
    mileage_km_per_l: Decimal
    cost_per_km: Decimal | None = None
    is_suspicious: bool = False
    confirmed: bool = False


class FuelMileageSeriesOut(BaseModel):
    period: FuelPeriod
    average_mileage: Decimal | None = None
    lifetime_avg_mileage: Decimal | None = None
    points: list[FuelMileagePoint]


class FuelEstimateOut(BaseModel):
    vehicle_id: UUID
    tank_capacity_l: Decimal | None = None
    average_mileage_km_l: Decimal | None = None
    last_full_odometer_km: Decimal | None = None
    latest_odometer_km: Decimal | None = None
    km_since_last_full: Decimal | None = None
    estimated_fuel_left_l: Decimal | None = None
    estimated_range_km: Decimal | None = None
    avg_km_per_day: Decimal | None = None
    next_fill_date: date | None = None
    low_range_warning: bool = False
    is_estimate: bool = True
    status_note: str | None = None


class OdometerReadingCreate(BaseModel):
    vehicle_id: UUID | None = None
    reading_date: date = Field(default_factory=today_ist)
    odometer_km: Decimal = Field(..., ge=0, le=MAX_ODOMETER_KM)
    client_id: UUID | None = None

    @field_validator("reading_date")
    @classmethod
    def check_date(cls, v: date) -> date:
        return validate_not_future_date(v)

    @field_validator("odometer_km")
    @classmethod
    def quantize_odo(cls, v: Decimal) -> Decimal:
        return round_1(v)


class OdometerReadingOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    vehicle_id: UUID
    reading_date: date
    odometer_km: Decimal
    client_id: UUID | None = None
    created_at: datetime
    updated_at: datetime
