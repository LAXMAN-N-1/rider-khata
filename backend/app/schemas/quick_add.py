from datetime import datetime
from decimal import Decimal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.constants import MIN_SPEND_AMOUNT
from app.schemas.common import MAX_MONEY, round_money


def _clean_label(value: str) -> str:
    cleaned = value.strip()
    if not cleaned:
        raise ValueError("Label cannot be empty")
    if len(cleaned) > 40:
        raise ValueError("Label must be at most 40 characters")
    return cleaned


def _clean_category(value: str) -> str:
    cleaned = value.strip().lower()
    if not cleaned:
        raise ValueError("Category cannot be empty")
    return cleaned


class QuickAddCreate(BaseModel):
    label: str = Field(..., min_length=1, max_length=40)
    amount: Decimal = Field(..., ge=MIN_SPEND_AMOUNT, le=MAX_MONEY)
    category: str = Field(..., min_length=1, max_length=50)
    category_id: UUID | None = None
    sort_order: int = Field(default=0, ge=0, le=100)

    @field_validator("label")
    @classmethod
    def validate_label(cls, v: str) -> str:
        return _clean_label(v)

    @field_validator("amount")
    @classmethod
    def quantize_amount(cls, v: Decimal) -> Decimal:
        return round_money(v)

    @field_validator("category")
    @classmethod
    def normalize_category(cls, v: str) -> str:
        return _clean_category(v)


class QuickAddUpdate(BaseModel):
    label: str | None = Field(default=None, min_length=1, max_length=40)
    amount: Decimal | None = Field(default=None, ge=MIN_SPEND_AMOUNT, le=MAX_MONEY)
    category: str | None = Field(default=None, min_length=1, max_length=50)
    category_id: UUID | None = None
    sort_order: int | None = Field(default=None, ge=0, le=100)

    @field_validator("label")
    @classmethod
    def validate_label(cls, v: str | None) -> str | None:
        return _clean_label(v) if v is not None else None

    @field_validator("amount")
    @classmethod
    def quantize_amount(cls, v: Decimal | None) -> Decimal | None:
        return round_money(v) if v is not None else None

    @field_validator("category")
    @classmethod
    def normalize_category(cls, v: str | None) -> str | None:
        return _clean_category(v) if v is not None else None


class QuickAddOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    label: str
    amount: Decimal
    category: str
    category_id: UUID | None = None
    sort_order: int
    created_at: datetime
    updated_at: datetime
