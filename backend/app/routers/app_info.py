from datetime import UTC, datetime
from decimal import Decimal

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.constants import (
    CATEGORY_COLOR_PALETTE,
    CATEGORY_ICON_KEYS,
    MAX_MONEY,
    MAX_QUICK_ADDS_PER_USER,
    MAX_TARGET_AMOUNT,
    MIN_SPEND_AMOUNT,
    SUGGESTED_SPEND_CATEGORIES,
    TARGET_TYPES,
)
from app.core.db import get_db
from app.core.deps import get_optional_user
from app.models.user import User
from app.schemas.category import CategoryOut
from app.services.categories import list_user_categories, to_category_out

router = APIRouter(prefix="/app", tags=["app"])


class AppVersionOut(BaseModel):
    latest_version: str
    min_version: str
    apk_url: str
    ios_url: str = ""


class TargetTypeOut(BaseModel):
    slug: str
    name: str


class AppLimitsOut(BaseModel):
    income_max: Decimal
    spend_min: Decimal
    spend_max: Decimal
    target_min: Decimal
    target_max: Decimal
    max_quick_adds: int


class CurrencyConfigOut(BaseModel):
    code: str
    symbol: str
    locale: str


class SuggestedCategoryOut(BaseModel):
    slug: str
    system_key: str | None = None
    name: str
    icon: str
    color: str


class AppEventOut(BaseModel):
    id: str
    starts_at: datetime
    ends_at: datetime
    enabled: bool = True


class AppConfigOut(BaseModel):
    version: AppVersionOut
    categories: list[CategoryOut]
    archived_categories: list[CategoryOut]
    suggested_categories: list[SuggestedCategoryOut] = []
    category_palette: list[str]
    category_icons: list[str]
    target_types: list[TargetTypeOut]
    limits: AppLimitsOut
    timezone: str
    currency: CurrencyConfigOut
    server_time: datetime
    events: list[AppEventOut] = []


@router.get("/version", response_model=AppVersionOut)
def get_app_version() -> AppVersionOut:
    """Return latest and minimum supported Android APK version metadata."""
    settings = get_settings()
    return AppVersionOut(
        latest_version=settings.app_latest_version,
        min_version=settings.app_min_version,
        apk_url=settings.apk_url,
        ios_url=settings.ios_url,
    )


@router.get("/config", response_model=AppConfigOut)
def get_app_config(
    current_user: User | None = Depends(get_optional_user),
    db: Session = Depends(get_db),
) -> AppConfigOut:
    """Return dynamic categories, palette/icons, target types, validation limits, and version gate."""
    settings = get_settings()
    uid = current_user.id if current_user else None
    all_rows = list_user_categories(db, uid, include_archived=True)
    active = [
        to_category_out(row)
        for row in all_rows
        if row.is_active and row.archived_at is None
    ]
    archived = [
        to_category_out(row)
        for row in all_rows
        if not row.is_active or row.archived_at is not None
    ]

    return AppConfigOut(
        version=AppVersionOut(
            latest_version=settings.app_latest_version,
            min_version=settings.app_min_version,
            apk_url=settings.apk_url,
            ios_url=settings.ios_url,
        ),
        categories=active,
        archived_categories=archived,
        suggested_categories=[SuggestedCategoryOut(**s) for s in SUGGESTED_SPEND_CATEGORIES],
        category_palette=list(CATEGORY_COLOR_PALETTE),
        category_icons=list(CATEGORY_ICON_KEYS),
        target_types=[TargetTypeOut(**t) for t in TARGET_TYPES],
        limits=AppLimitsOut(
            income_max=MAX_MONEY,
            spend_min=MIN_SPEND_AMOUNT,
            spend_max=MAX_MONEY,
            target_min=Decimal("1.00"),
            target_max=MAX_TARGET_AMOUNT,
            max_quick_adds=MAX_QUICK_ADDS_PER_USER,
        ),
        timezone="Asia/Kolkata",
        currency=CurrencyConfigOut(code="INR", symbol="₹", locale="en_IN"),
        server_time=datetime.now(UTC),
        events=[
            AppEventOut(
                id="christmas_2026",
                starts_at=datetime.fromisoformat(settings.christmas_starts_at),
                ends_at=datetime.fromisoformat(settings.christmas_ends_at),
                enabled=settings.christmas_theme_enabled,
            ),
        ],
    )
