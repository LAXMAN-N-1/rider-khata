import re
from datetime import datetime
from uuid import UUID

from pydantic import AliasChoices, BaseModel, ConfigDict, Field, field_validator

from app.core.constants import CATEGORY_COLOR_PALETTE, CATEGORY_ICON_KEYS, LEGACY_CATEGORY_COLORS

_HEX_COLOR_RE = re.compile(r"^#[0-9A-Fa-f]{6}$")
_SLUG_RE = re.compile(r"^[a-z0-9_]+$")


def _validate_palette_color(v: str) -> str:
    cleaned = v.strip().upper()
    if not _HEX_COLOR_RE.match(cleaned):
        raise ValueError("Color must be a hex code like #E23744")
    if cleaned not in CATEGORY_COLOR_PALETTE and cleaned not in LEGACY_CATEGORY_COLORS:
        raise ValueError("Color must be selected from the app palette")
    return cleaned


def _validate_icon_key(v: str) -> str:
    cleaned = v.strip()
    if cleaned not in CATEGORY_ICON_KEYS:
        raise ValueError(f"Unsupported category icon: {cleaned}")
    return cleaned


class CategoryCreate(BaseModel):
    name: str = Field(..., min_length=1, max_length=30)
    slug: str | None = Field(default=None, min_length=1, max_length=50)
    icon: str = Field(
        default="category",
        min_length=1,
        max_length=40,
        validation_alias=AliasChoices("icon", "icon_key"),
    )
    color: str = Field(default="#6B7280")
    sort_order: int = Field(default=50, ge=0, le=500)

    @field_validator("name")
    @classmethod
    def clean_name(cls, v: str) -> str:
        cleaned = v.strip()
        if not cleaned:
            raise ValueError("Category name cannot be empty")
        return cleaned

    @field_validator("slug")
    @classmethod
    def clean_slug(cls, v: str | None) -> str | None:
        if v is None:
            return None
        cleaned = v.strip().lower().replace(" ", "_")
        if not _SLUG_RE.match(cleaned):
            raise ValueError("Slug must contain lowercase letters, numbers, or underscores")
        return cleaned

    @field_validator("color")
    @classmethod
    def validate_color(cls, v: str) -> str:
        return _validate_palette_color(v)

    @field_validator("icon")
    @classmethod
    def validate_icon(cls, v: str) -> str:
        return _validate_icon_key(v)


class CategoryUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=30)
    icon: str | None = Field(
        default=None,
        min_length=1,
        max_length=40,
        validation_alias=AliasChoices("icon", "icon_key"),
    )
    color: str | None = Field(default=None)
    sort_order: int | None = Field(default=None, ge=0, le=500)

    @field_validator("name")
    @classmethod
    def clean_name(cls, v: str | None) -> str | None:
        if v is None:
            return None
        cleaned = v.strip()
        if not cleaned:
            raise ValueError("Category name cannot be empty")
        return cleaned

    @field_validator("color")
    @classmethod
    def validate_color(cls, v: str | None) -> str | None:
        return _validate_palette_color(v) if v is not None else None

    @field_validator("icon")
    @classmethod
    def validate_icon(cls, v: str | None) -> str | None:
        return _validate_icon_key(v) if v is not None else None


class CategoryOrderUpdate(BaseModel):
    ordered_ids: list[UUID] = Field(..., min_length=1)


class CategoryOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    slug: str
    system_key: str | None = None
    name: str
    icon: str
    icon_key: str | None = None
    color: str
    sort_order: int
    is_default: bool
    archived_at: datetime | None = None
    created_at: datetime
