from datetime import date, datetime
from decimal import Decimal
from zoneinfo import ZoneInfo

IST_TZ = ZoneInfo("Asia/Kolkata")

MAX_MONEY = Decimal("99999.00")
MIN_SPEND_AMOUNT = Decimal("1.00")
MAX_TARGET_AMOUNT = Decimal("5000000.00")
MIN_DAYS_FOR_BEST_WEEKDAY_INSIGHT = 21

MIN_FUEL_LITRES = Decimal("0.50")
MAX_FUEL_LITRES = Decimal("60.00")
MIN_FUEL_PRICE_PER_LITRE = Decimal("50.00")
MAX_FUEL_PRICE_PER_LITRE = Decimal("250.00")
MAX_ODOMETER_KM = Decimal("999999.9")
MIN_VALID_MILEAGE_KM_L = Decimal("10.0")
MAX_VALID_MILEAGE_KM_L = Decimal("120.0")
MIN_SEGMENT_DISTANCE_KM = Decimal("5.0")

CATEGORY_COLOR_PALETTE: tuple[str, ...] = (
    "#E23744",
    "#F59E0B",
    "#3B82F6",
    "#8B5CF6",
    "#14B8A6",
    "#EC4899",
    "#6B7280",
    "#0EA5E9",
    "#1F9D55",
    "#F97316",
    "#6366F1",
    "#EF4444",
)

CATEGORY_ICON_KEYS: tuple[str, ...] = (
    "local_gas_station",
    "restaurant",
    "build",
    "phone_android",
    "home",
    "account_balance",
    "category",
    "local_parking",
    "two_wheeler",
    "local_cafe",
    "fastfood",
    "shopping_bag",
    "medical_services",
    "flash_on",
    "wifi",
    "directions_car",
    "tire_repair",
    "water_drop",
    "cleaning_services",
    "receipt_long",
    "credit_card",
    "savings",
    "payments",
    "storefront",
    "work",
    "fitness_center",
    "smoking_rooms",
    "sports_motorsports",
    "umbrella",
    "volunteer_activism",
)

DEFAULT_SPEND_CATEGORIES: tuple[dict[str, object], ...] = (
    {
        "slug": "petrol",
        "system_key": "petrol",
        "name": "Petrol",
        "icon": "local_gas_station",
        "color": "#E23744",
        "sort_order": 0,
    },
    {
        "slug": "food",
        "system_key": "food",
        "name": "Food",
        "icon": "restaurant",
        "color": "#F59E0B",
        "sort_order": 1,
    },
    {
        "slug": "bike_repair",
        "system_key": "bike_repair",
        "name": "Bike Repair",
        "icon": "build",
        "color": "#3B82F6",
        "sort_order": 2,
    },
    {
        "slug": "recharge",
        "system_key": "recharge",
        "name": "Recharge",
        "icon": "phone_android",
        "color": "#8B5CF6",
        "sort_order": 3,
    },
    {
        "slug": "rent",
        "system_key": "rent",
        "name": "Rent",
        "icon": "home",
        "color": "#14B8A6",
        "sort_order": 4,
    },
    {
        "slug": "emi",
        "system_key": "emi",
        "name": "EMI",
        "icon": "account_balance",
        "color": "#EC4899",
        "sort_order": 5,
    },
    {
        "slug": "other",
        "system_key": "other",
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
