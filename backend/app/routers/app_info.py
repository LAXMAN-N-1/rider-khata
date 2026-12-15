from decimal import Decimal

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.constants import (
    MAX_MONEY,
    MAX_QUICK_ADDS_PER_USER,
    MAX_TARGET_AMOUNT,
    MIN_SPEND_AMOUNT,
    TARGET_TYPES,
)
from app.core.db import get_db
from app.core.deps import get_optional_user
from app.models.user import User
from app.schemas.category import CategoryOut
from app.services.categories import list_active_categories

router = APIRouter(prefix="/app", tags=["app"])


class AppVersionOut(BaseModel):
    latest_version: str
    min_version: str
    apk_url: str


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


class AppConfigOut(BaseModel):
    version: AppVersionOut
    categories: list[CategoryOut]
    target_types: list[TargetTypeOut]
    limits: AppLimitsOut
    timezone: str
    currency: CurrencyConfigOut


@router.get("/version", response_model=AppVersionOut)
def get_app_version() -> AppVersionOut:
    """Return latest and minimum supported Android APK version metadata."""
    settings = get_settings()
    return AppVersionOut(
        latest_version=settings.app_latest_version,
        min_version=settings.app_min_version,
        apk_url=settings.apk_url,
    )


@router.get("/config", response_model=AppConfigOut)
def get_app_config(
    current_user: User | None = Depends(get_optional_user),
    db: Session = Depends(get_db),
) -> AppConfigOut:
    """Return dynamic categories, target types, validation limits, and version gate."""
    settings = get_settings()
    rows = list_active_categories(db, current_user.id if current_user else None)
    categories = [
        CategoryOut(
            id=row.id,
            slug=row.slug,
            name=row.name,
            icon=row.icon,
            color=row.color,
            sort_order=row.sort_order,
            is_default=row.user_id is None,
            created_at=row.created_at,
        )
        for row in rows
    ]

    return AppConfigOut(
        version=AppVersionOut(
            latest_version=settings.app_latest_version,
            min_version=settings.app_min_version,
            apk_url=settings.apk_url,
        ),
        categories=categories,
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
    )
