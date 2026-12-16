from datetime import date, datetime
from decimal import Decimal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.constants import MIN_SPEND_AMOUNT, today_ist
from app.schemas.common import MAX_MONEY, clean_optional_note, round_money, validate_not_future_date


def _clean_category_slug(value: str) -> str:
    cleaned = value.strip().lower()
    if not cleaned:
        raise ValueError("Category cannot be empty")
    if len(cleaned) > 50:
        raise ValueError("Category must be at most 50 characters")
    return cleaned


class SpendCreate(BaseModel):
    entry_date: date = Field(default_factory=today_ist)
    amount: Decimal = Field(..., ge=MIN_SPEND_AMOUNT, le=MAX_MONEY)
    category: str = Field(..., min_length=1, max_length=50)
    category_id: UUID | None = None
    note: str | None = None
    client_id: UUID | None = None

    @field_validator("entry_date")
    @classmethod
    def check_date(cls, v: date) -> date:
        return validate_not_future_date(v)

    @field_validator("amount")
    @classmethod
    def quantize_amount(cls, v: Decimal) -> Decimal:
        return round_money(v)

    @field_validator("category")
    @classmethod
    def normalize_category(cls, v: str) -> str:
        return _clean_category_slug(v)

    @field_validator("note")
    @classmethod
    def sanitize_note(cls, v: str | None) -> str | None:
        return clean_optional_note(v)


class SpendUpdate(BaseModel):
    entry_date: date | None = None
    amount: Decimal | None = Field(default=None, ge=MIN_SPEND_AMOUNT, le=MAX_MONEY)
    category: str | None = Field(default=None, min_length=1, max_length=50)
    category_id: UUID | None = None
    note: str | None = None

    @field_validator("entry_date")
    @classmethod
    def check_date(cls, v: date | None) -> date | None:
        return validate_not_future_date(v) if v is not None else None

    @field_validator("amount")
    @classmethod
    def quantize_amount(cls, v: Decimal | None) -> Decimal | None:
        return round_money(v) if v is not None else None

    @field_validator("category")
    @classmethod
    def normalize_category(cls, v: str | None) -> str | None:
        return _clean_category_slug(v) if v is not None else None

    @field_validator("note")
    @classmethod
    def sanitize_note(cls, v: str | None) -> str | None:
        return clean_optional_note(v)


class SpendOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    entry_date: date
    amount: Decimal
    category: str
    category_id: UUID | None = None
    category_name: str | None = None
    category_color: str | None = None
    category_icon: str | None = None
    note: str | None
    client_id: UUID | None
    fuel_log_id: UUID | None = None
    created_at: datetime
    updated_at: datetime


class SpendListOut(BaseModel):
    items: list[SpendOut]
    total: int
    limit: int
    offset: int
