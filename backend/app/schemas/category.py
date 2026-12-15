import re
from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

_HEX_COLOR_RE = re.compile(r"^#[0-9A-Fa-f]{6}$")
_SLUG_RE = re.compile(r"^[a-z0-9_]+$")


class CategoryCreate(BaseModel):
    name: str = Field(..., min_length=1, max_length=30)
    slug: str | None = Field(default=None, min_length=1, max_length=50)
    icon: str = Field(default="category", min_length=1, max_length=40)
    color: str = Field(default="#6B7280")
    sort_order: int = Field(default=50, ge=0, le=200)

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
        cleaned = v.strip()
        if not _HEX_COLOR_RE.match(cleaned):
            raise ValueError("Color must be a hex code like #E23744")
        return cleaned.upper()


class CategoryOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    slug: str
    name: str
    icon: str
    color: str
    sort_order: int
    is_default: bool
    created_at: datetime
