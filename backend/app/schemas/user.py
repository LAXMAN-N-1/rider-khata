from datetime import datetime, time
from decimal import ROUND_HALF_UP, Decimal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.security import normalize_phone


def _strip_non_empty(value: str, field_name: str, max_len: int) -> str:
    cleaned = value.strip()
    if not cleaned:
        raise ValueError(f"{field_name} cannot be empty")
    if len(cleaned) > max_len:
        raise ValueError(f"{field_name} must be at most {max_len} characters")
    return cleaned


class UserOut(BaseModel):
    """Public user profile returned by auth and /me endpoints."""

    model_config = ConfigDict(from_attributes=True)

    id: UUID
    name: str
    phone: str
    zomato_id: str
    daily_goal: Decimal
    reminder_enabled: bool
    reminder_time: time
    created_at: datetime
    updated_at: datetime


class RegisterRequest(BaseModel):
    name: str = Field(..., min_length=1, max_length=100)
    phone: str
    password: str = Field(..., min_length=6, max_length=128)
    zomato_id: str = Field(..., min_length=1, max_length=30)

    @field_validator("name")
    @classmethod
    def validate_name(cls, v: str) -> str:
        return _strip_non_empty(v, "Name", 100)

    @field_validator("phone")
    @classmethod
    def validate_phone(cls, v: str) -> str:
        return normalize_phone(v)

    @field_validator("zomato_id")
    @classmethod
    def validate_zomato_id(cls, v: str) -> str:
        return _strip_non_empty(v, "Zomato ID", 30)


class LoginRequest(BaseModel):
    phone: str
    password: str = Field(..., min_length=1, max_length=128)

    @field_validator("phone")
    @classmethod
    def validate_phone(cls, v: str) -> str:
        return normalize_phone(v)


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


class UpdateMeRequest(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=100)
    zomato_id: str | None = Field(default=None, min_length=1, max_length=30)
    daily_goal: Decimal | None = Field(default=None, gt=0, le=Decimal("99999.00"))
    reminder_enabled: bool | None = None
    reminder_time: time | None = None

    @field_validator("name")
    @classmethod
    def validate_name(cls, v: str | None) -> str | None:
        if v is None:
            return None
        return _strip_non_empty(v, "Name", 100)

    @field_validator("zomato_id")
    @classmethod
    def validate_zomato_id(cls, v: str | None) -> str | None:
        if v is None:
            return None
        return _strip_non_empty(v, "Zomato ID", 30)

    @field_validator("daily_goal")
    @classmethod
    def round_daily_goal(cls, v: Decimal | None) -> Decimal | None:
        if v is None:
            return None
        return v.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


class ChangePasswordRequest(BaseModel):
    old_password: str = Field(..., min_length=1, max_length=128)
    new_password: str = Field(..., min_length=6, max_length=128)


class DeleteMeRequest(BaseModel):
    password: str = Field(..., min_length=1, max_length=128)


class MessageResponse(BaseModel):
    detail: str
