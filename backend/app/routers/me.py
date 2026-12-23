from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.core.security import hash_password, verify_password
from app.models.user import User
from app.schemas.user import (
    ChangePasswordRequest,
    DeleteMeRequest,
    MessageResponse,
    UpdateMeRequest,
    UserOut,
)

router = APIRouter(prefix="/me", tags=["me"])


@router.get("", response_model=UserOut)
def get_me(current_user: User = Depends(get_current_user)) -> UserOut:
    """Return the authenticated rider's profile and settings."""
    return UserOut.model_validate(current_user)


@router.put("", response_model=UserOut)
def update_me(
    payload: UpdateMeRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> UserOut:
    """Update editable rider profile and notification settings."""
    updates = payload.model_dump(exclude_unset=True)
    prefs_patch = updates.pop("preferences", None)
    for field, value in updates.items():
        setattr(current_user, field, value)
    if prefs_patch is not None:
        merged = dict(current_user.preferences or {})
        merged.update(prefs_patch)
        current_user.preferences = merged

    db.add(current_user)
    db.commit()
    db.refresh(current_user)
    return UserOut.model_validate(current_user)


@router.put("/password", response_model=MessageResponse)
def change_password(
    payload: ChangePasswordRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> MessageResponse:
    """Change the authenticated rider's password after verifying old_password."""
    if not verify_password(payload.old_password, current_user.password_hash):
        raise AppError(
            status_code=400,
            detail="Current password is incorrect",
            code="invalid_password",
        )

    current_user.password_hash = hash_password(payload.new_password)
    current_user.token_version += 1
    db.add(current_user)
    db.commit()
    return MessageResponse(detail="Password updated")


@router.delete("", response_model=MessageResponse)
def delete_me(
    payload: DeleteMeRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> MessageResponse:
    """Permanently delete the authenticated rider's account and all owned data."""
    if not verify_password(payload.password, current_user.password_hash):
        raise AppError(
            status_code=400,
            detail="Password is incorrect",
            code="invalid_password",
        )

    db.delete(current_user)
    db.commit()
    return MessageResponse(detail="Account deleted")
