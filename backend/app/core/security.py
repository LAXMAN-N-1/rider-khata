from datetime import UTC, datetime, timedelta
import re
from typing import Any
from uuid import UUID

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerifyMismatchError
import jwt
from jwt.exceptions import InvalidTokenError

from app.core.config import get_settings

_password_hasher = PasswordHasher()
_PHONE_CLEAN_RE = re.compile(r"[\s\-()]+")
_INDIAN_MOBILE_RE = re.compile(r"^[6-9]\d{9}$")


def normalize_phone(raw_phone: str) -> str:
    """Normalize an Indian phone number to 10 digits and validate it starts with 6-9."""
    cleaned = _PHONE_CLEAN_RE.sub("", raw_phone.strip())
    if cleaned.startswith("+91"):
        cleaned = cleaned[3:]
    elif len(cleaned) == 12 and cleaned.startswith("91"):
        cleaned = cleaned[2:]
    elif len(cleaned) == 11 and cleaned.startswith("0"):
        cleaned = cleaned[1:]

    if not _INDIAN_MOBILE_RE.match(cleaned):
        raise ValueError("Enter a valid 10-digit Indian mobile number starting with 6-9")
    return cleaned


def hash_password(password: str) -> str:
    """Hash a plaintext password using Argon2."""
    return _password_hasher.hash(password)


def verify_password(password: str, password_hash: str) -> bool:
    """Verify a plaintext password against a stored Argon2 hash."""
    try:
        return _password_hasher.verify(password_hash, password)
    except (VerifyMismatchError, InvalidHashError):
        return False


def create_access_token(user_id: UUID, token_version: int = 1) -> str:
    """Create a signed HS256 JWT token carrying user_id and token_version."""
    settings = get_settings()
    now = datetime.now(UTC)
    expire = now + timedelta(days=settings.jwt_expire_days)
    payload: dict[str, Any] = {
        "sub": str(user_id),
        "tv": token_version,
        "iat": int(now.timestamp()),
        "exp": int(expire.timestamp()),
    }
    return jwt.encode(payload, settings.jwt_secret, algorithm=settings.jwt_algorithm)


def decode_access_token(token: str) -> tuple[UUID, int] | None:
    """Decode and validate an access token, returning (user_id, token_version) or None."""
    settings = get_settings()
    try:
        payload = jwt.decode(
            token,
            settings.jwt_secret,
            algorithms=[settings.jwt_algorithm],
            options={"require": ["exp", "sub", "tv"]},
        )
        return UUID(str(payload["sub"])), int(payload["tv"])
    except (InvalidTokenError, ValueError, TypeError, KeyError):
        return None
