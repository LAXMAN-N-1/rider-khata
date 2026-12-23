from uuid import UUID

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.deps import get_current_user
from app.models.user import User
from app.schemas.achievement import AchievementOut
from app.services.achievements import (
    evaluate_user_achievements,
    list_pending_achievements,
    list_user_achievements,
    mark_achievement_seen,
)

router = APIRouter(prefix="/achievements", tags=["achievements"])


@router.get("", response_model=list[AchievementOut])
def get_achievements(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[AchievementOut]:
    """List all catalog achievements with unlocked status and locked progress."""
    evaluate_user_achievements(db, current_user)
    return list_user_achievements(db, current_user)


@router.get("/pending", response_model=list[AchievementOut])
def get_pending_achievements(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[AchievementOut]:
    """List unlocked achievements that have not yet been celebrated/acknowledged."""
    evaluate_user_achievements(db, current_user)
    return list_pending_achievements(db, current_user)


@router.post("/{achievement_id}/seen", response_model=AchievementOut)
def ack_achievement_seen(
    achievement_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> AchievementOut:
    """Mark an earned achievement as seen so it does not celebrate twice."""
    return mark_achievement_seen(db, current_user, achievement_id)
