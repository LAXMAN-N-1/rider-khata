from fastapi import Request
from limits import parse
from slowapi import Limiter
from slowapi.util import get_remote_address

from app.core.config import get_settings
from app.core.errors import AppError

_AUTH_PHONE_LIMIT = parse("5/minute")


def _is_rate_limit_enabled() -> bool:
    return get_settings().rate_limit_enabled


def get_client_ip(request: Request) -> str:
    """Return the proxy-resolved client IP (falls back to remote address)."""
    forwarded_for = request.headers.get("x-forwarded-for")
    if forwarded_for:
        first = forwarded_for.split(",")[0].strip()
        if first:
            return first
    return get_remote_address(request)


# Generous per-IP limit (30/min) so shared carrier CGNAT does not lock out riders;
# primary brute-force protection is the strict 5/min per-phone limit below.
limiter = Limiter(
    key_func=get_client_ip,
    enabled=_is_rate_limit_enabled(),
)


def enforce_phone_rate_limit(scope: str, phone: str) -> None:
    """Enforce a 5-requests-per-minute limit keyed by normalized phone number."""
    if not limiter.enabled:
        return
    allowed = limiter._limiter.hit(_AUTH_PHONE_LIMIT, f"phone:{scope}:{phone}")
    if not allowed:
        raise AppError(
            status_code=429,
            detail="Too many attempts for this phone number. Please wait a minute and try again.",
            code="rate_limited",
        )
