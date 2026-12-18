from datetime import date, datetime
from decimal import Decimal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.core.constants import MAX_DAY_KM, MAX_HOURS_WORKED, MAX_ODOMETER_KM, today_ist
from app.schemas.common import MAX_MONEY, clean_optional_note, round_money, validate_not_future_date
from app.schemas.fuel import round_1


class IncomeCreate(BaseModel):
    entry_date: date = Field(default_factory=today_ist)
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

    @field_validator("entry_date")
    @classmethod
    def check_date(cls, v: date) -> date:
        return validate_not_future_date(v)

    @field_validator("order_earnings", "incentive", "tips", "hours_worked")
    @classmethod
    def quantize_decimals(cls, v: Decimal) -> Decimal:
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
    def require_earnings_or_hours(self) -> "IncomeCreate":
        total_income = self.order_earnings + self.incentive + self.tips
        if total_income <= Decimal("0.00") and self.hours_worked <= Decimal("0.00"):
            raise ValueError("Enter earnings above 0, or log hours worked")
        if self.odometer_start_km is not None and self.odometer_end_km is not None:
            if self.odometer_end_km <= self.odometer_start_km:
                raise ValueError("End odometer must be greater than start odometer")
            if (self.odometer_end_km - self.odometer_start_km) > MAX_DAY_KM:
                raise ValueError(f"Day km cannot exceed {MAX_DAY_KM:.0f} km")
        return self


class IncomeUpdate(BaseModel):
    entry_date: date | None = None
    order_earnings: Decimal | None = Field(default=None, ge=0, le=MAX_MONEY)
    incentive: Decimal | None = Field(default=None, ge=0, le=MAX_MONEY)
    tips: Decimal | None = Field(default=None, ge=0, le=MAX_MONEY)
    orders_count: int | None = Field(default=None, ge=0, le=9999)
    hours_worked: Decimal | None = Field(default=None, ge=0, le=MAX_HOURS_WORKED)
    odometer_start_km: Decimal | None = Field(default=None, ge=0, le=MAX_ODOMETER_KM)
    odometer_end_km: Decimal | None = Field(default=None, ge=0, le=MAX_ODOMETER_KM)
    duty_started_at: datetime | None = None
    duty_ended_at: datetime | None = None
    note: str | None = None

    @field_validator("entry_date")
    @classmethod
    def check_date(cls, v: date | None) -> date | None:
        return validate_not_future_date(v) if v is not None else None

    @field_validator("order_earnings", "incentive", "tips", "hours_worked")
    @classmethod
    def quantize_decimals(cls, v: Decimal | None) -> Decimal | None:
        return round_money(v) if v is not None else None

    @field_validator("odometer_start_km", "odometer_end_km")
    @classmethod
    def quantize_odo(cls, v: Decimal | None) -> Decimal | None:
        return round_1(v) if v is not None else None

    @field_validator("note")
    @classmethod
    def sanitize_note(cls, v: str | None) -> str | None:
        return clean_optional_note(v)


class IncomeOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    entry_date: date
    order_earnings: Decimal
    incentive: Decimal
    tips: Decimal
    total: Decimal
    orders_count: int
    hours_worked: Decimal
    odometer_start_km: Decimal | None = None
    odometer_end_km: Decimal | None = None
    duty_started_at: datetime | None = None
    duty_ended_at: datetime | None = None
    note: str | None
    client_id: UUID | None
    created_at: datetime
    updated_at: datetime


class IncomeListOut(BaseModel):
    items: list[IncomeOut]
    total: int
    limit: int
    offset: int
