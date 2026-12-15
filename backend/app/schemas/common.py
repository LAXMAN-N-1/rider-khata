from datetime import date
from decimal import ROUND_HALF_UP, Decimal

from app.core.constants import MAX_MONEY, today_ist


def round_money(value: Decimal) -> Decimal:
    """Round a monetary value to 2 decimal places using standard half-up rounding."""
    return value.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def validate_not_future_date(entry_date: date) -> date:
    """Reject dates in the future relative to Asia/Kolkata today."""
    if entry_date > today_ist():
        raise ValueError("Date cannot be in the future")
    return entry_date


def clean_optional_note(note: str | None) -> str | None:
    """Strip whitespace from optional notes and collapse blank strings to None."""
    if note is None:
        return None
    cleaned = note.strip()
    if not cleaned:
        return None
    if len(cleaned) > 500:
        raise ValueError("Note must be at most 500 characters")
    return cleaned


__all__ = [
    "MAX_MONEY",
    "clean_optional_note",
    "round_money",
    "validate_not_future_date",
]
