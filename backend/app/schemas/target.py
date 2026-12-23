from datetime import date, datetime
from decimal import Decimal
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.constants import MAX_TARGET_AMOUNT, today_ist
from app.schemas.common import round_money, validate_not_future_date

TargetType = Literal["loan", "emi", "savings", "other"]
TargetRecurrence = Literal["none", "monthly"]
TargetPaceStatus = Literal["ahead", "on_track", "tight", "over", "paused", "completed"]


def _clean_target_name(value: str) -> str:
    cleaned = value.strip()
    if not cleaned:
        raise ValueError("Target name cannot be empty")
    if len(cleaned) > 80:
        raise ValueError("Target name must be at most 80 characters")
    return cleaned


class TargetCreate(BaseModel):
    name: str = Field(..., min_length=1, max_length=80)
    type: TargetType
    total_amount: Decimal = Field(..., ge=Decimal("1.00"), le=MAX_TARGET_AMOUNT)
    deadline: date | None = None
    priority: int = Field(default=0, ge=0, le=1000)
    icon_key: str = Field(default="flag", max_length=32)
    recurrence: TargetRecurrence = "none"
    recurrence_day: int | None = Field(default=None, ge=1, le=31)
    next_due_date: date | None = None

    @field_validator("name")
    @classmethod
    def validate_name(cls, v: str) -> str:
        return _clean_target_name(v)

    @field_validator("total_amount")
    @classmethod
    def quantize_total(cls, v: Decimal) -> Decimal:
        return round_money(v)

    @field_validator("deadline")
    @classmethod
    def validate_deadline_not_past(cls, v: date | None) -> date | None:
        if v is not None and v < today_ist():
            raise ValueError("Deadline cannot be in the past")
        return v


class TargetUpdate(BaseModel):
    """Editing an existing target allows setting a past deadline."""

    name: str | None = Field(default=None, min_length=1, max_length=80)
    type: TargetType | None = None
    total_amount: Decimal | None = Field(default=None, ge=Decimal("1.00"), le=MAX_TARGET_AMOUNT)
    deadline: date | None = None
    priority: int | None = Field(default=None, ge=0, le=1000)
    icon_key: str | None = Field(default=None, max_length=32)
    recurrence: TargetRecurrence | None = None
    recurrence_day: int | None = Field(default=None, ge=1, le=31)
    next_due_date: date | None = None

    @field_validator("name")
    @classmethod
    def validate_name(cls, v: str | None) -> str | None:
        return _clean_target_name(v) if v is not None else None

    @field_validator("total_amount")
    @classmethod
    def quantize_total(cls, v: Decimal | None) -> Decimal | None:
        return round_money(v) if v is not None else None


class TargetOut(BaseModel):
    id: UUID
    name: str
    type: TargetType
    total_amount: Decimal
    paid: Decimal
    remaining: Decimal
    progress_percent: Decimal
    daily_needed: Decimal | None
    estimated_finish_date: date | None
    deadline: date | None
    status: Literal["active", "completed"]
    priority: int = 0
    paused_at: datetime | None = None
    archived_at: datetime | None = None
    icon_key: str = "flag"
    recurrence: TargetRecurrence = "none"
    recurrence_day: int | None = None
    next_due_date: date | None = None
    pace_status: TargetPaceStatus = "on_track"
    due_days_remaining: int | None = None
    created_at: datetime
    updated_at: datetime


class TargetOrderRequest(BaseModel):
    ids: list[UUID] = Field(..., min_length=1)


class ContributionCreate(BaseModel):
    amount: Decimal = Field(..., ge=Decimal("1.00"), le=MAX_TARGET_AMOUNT)
    contribution_date: date = Field(default_factory=today_ist)
    income_entry_id: UUID | None = None
    client_id: UUID | None = None

    @field_validator("amount")
    @classmethod
    def quantize_amount(cls, v: Decimal) -> Decimal:
        return round_money(v)

    @field_validator("contribution_date")
    @classmethod
    def check_date(cls, v: date) -> date:
        return validate_not_future_date(v)


class ContributionUpdate(BaseModel):
    amount: Decimal | None = Field(default=None, ge=Decimal("1.00"), le=MAX_TARGET_AMOUNT)
    contribution_date: date | None = None

    @field_validator("amount")
    @classmethod
    def quantize_amount(cls, v: Decimal | None) -> Decimal | None:
        return round_money(v) if v is not None else None

    @field_validator("contribution_date")
    @classmethod
    def check_date(cls, v: date | None) -> date | None:
        return validate_not_future_date(v) if v is not None else None


class ContributionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    target_id: UUID
    contribution_date: date
    amount: Decimal
    income_entry_id: UUID | None
    client_id: UUID | None
    created_at: datetime


class SmartSetAsideAllocationInput(BaseModel):
    target_id: UUID
    amount: Decimal = Field(..., ge=Decimal("1.00"), le=MAX_TARGET_AMOUNT)

    @field_validator("amount")
    @classmethod
    def quantize_amount(cls, v: Decimal) -> Decimal:
        return round_money(v)


class SmartSetAsideRequest(BaseModel):
    total_amount: Decimal = Field(..., ge=Decimal("1.00"), le=MAX_TARGET_AMOUNT)
    contribution_date: date = Field(default_factory=today_ist)
    income_entry_id: UUID | None = None
    client_id: UUID | None = None
    allocations: list[SmartSetAsideAllocationInput] | None = None

    @field_validator("total_amount")
    @classmethod
    def quantize_total(cls, v: Decimal) -> Decimal:
        return round_money(v)

    @field_validator("contribution_date")
    @classmethod
    def check_date(cls, v: date) -> date:
        return validate_not_future_date(v)


class SmartSetAsideItem(BaseModel):
    target_id: UUID
    target_name: str
    amount: Decimal
    remaining_after: Decimal
    reason: str


class SmartSetAsidePreviewOut(BaseModel):
    total_amount: Decimal
    allocated_total: Decimal
    unallocated_amount: Decimal
    allocations: list[SmartSetAsideItem]
