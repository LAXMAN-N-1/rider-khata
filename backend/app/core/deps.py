from fastapi import Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.errors import AppError
from app.core.security import decode_access_token
from app.models.user import User

_bearer_scheme = HTTPBearer(auto_error=False)


def _resolve_user(
    credentials: HTTPAuthorizationCredentials | None,
    db: Session,
) -> User | None:
    if credentials is None or credentials.scheme.lower() != "bearer":
        return None

    decoded = decode_access_token(credentials.credentials)
    if decoded is None:
        return None

    user_id, token_version = decoded
    user = db.get(User, user_id)
    if user is None or user.token_version != token_version:
        return None
    return user


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer_scheme),
    db: Session = Depends(get_db),
) -> User:
    """Resolve and return the authenticated User, enforcing token_version revocation."""
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise AppError(status_code=401, detail="Authentication required", code="unauthorized")

    user = _resolve_user(credentials, db)
    if user is None:
        raise AppError(status_code=401, detail="Invalid or expired token", code="invalid_token")
    return user


def get_optional_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer_scheme),
    db: Session = Depends(get_db),
) -> User | None:
    """Return the authenticated User if a valid Bearer token is sent, otherwise None."""
    return _resolve_user(credentials, db)
