from datetime import datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel

AchievementTier = Literal["small", "medium", "big"]


class AchievementOut(BaseModel):
    id: UUID | None = None
    key: str
    title: str
    description: str
    tier: AchievementTier
    category: str
    icon_key: str
    unlocked: bool
    earned_at: datetime | None = None
    seen_at: datetime | None = None
    current_value: int
    target_value: int
    progress_percent: int
    unit: str = ""
    metadata: dict[str, Any] = {}
