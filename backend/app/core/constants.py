from datetime import date, datetime
from decimal import Decimal
from zoneinfo import ZoneInfo

IST_TZ = ZoneInfo("Asia/Kolkata")

MAX_MONEY = Decimal("99999.00")
MIN_SPEND_AMOUNT = Decimal("1.00")
MAX_TARGET_AMOUNT = Decimal("5000000.00")

DEFAULT_SPEND_CATEGORIES: tuple[dict[str, object], ...] = (
    {
        "slug": "petrol",
        "name": "Petrol",
        "icon": "local_gas_station",
        "color": "#E23744",
        "sort_order": 0,
    },
    {
        "slug": "food",
        "name": "Food",
        "icon": "restaurant",
        "color": "#F59E0B",
        "sort_order": 1,
    },
    {
        "slug": "bike_repair",
        "name": "Bike Repair",
        "icon": "build",
        "color": "#3B82F6",
        "sort_order": 2,
    },
    {
        "slug": "recharge",
        "name": "Recharge",
        "icon": "phone_android",
        "color": "#8B5CF6",
        "sort_order": 3,
    },
    {
        "slug": "rent",
        "name": "Rent",
        "icon": "home",
        "color": "#14B8A6",
        "sort_order": 4,
    },
    {
        "slug": "emi",
        "name": "EMI",
        "icon": "account_balance",
        "color": "#EC4899",
        "sort_order": 5,
    },
    {
        "slug": "other",
        "name": "Other",
        "icon": "category",
        "color": "#6B7280",
        "sort_order": 6,
    },
)

SPEND_CATEGORIES: tuple[str, ...] = tuple(str(c["slug"]) for c in DEFAULT_SPEND_CATEGORIES)

TARGET_TYPES: tuple[dict[str, str], ...] = (
    {"slug": "loan", "name": "Loan"},
    {"slug": "emi", "name": "EMI"},
    {"slug": "savings", "name": "Savings"},
    {"slug": "other", "name": "Other"},
)

DEFAULT_QUICK_ADDS: tuple[dict[str, object], ...] = (
    {"label": "Petrol", "amount": Decimal("250.00"), "category": "petrol", "sort_order": 0},
    {"label": "Lunch", "amount": Decimal("120.00"), "category": "food", "sort_order": 1},
    {"label": "Tea", "amount": Decimal("20.00"), "category": "food", "sort_order": 2},
    {"label": "Recharge", "amount": Decimal("299.00"), "category": "recharge", "sort_order": 3},
)

MAX_QUICK_ADDS_PER_USER = 8


def today_ist() -> date:
    """Return today's date in Asia/Kolkata timezone."""
    return datetime.now(IST_TZ).date()
