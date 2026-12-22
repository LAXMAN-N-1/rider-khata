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

MAX_ORDER_PAYOUT = Decimal("3000.00")
MAX_TRIP_ORDER_COUNT = 3
MAX_PICKUP_KM = Decimal("30.0")
MAX_DROP_KM = Decimal("80.0")
MAX_ORDER_KM = Decimal("80.0")
MAX_DAY_KM = Decimal("400.0")
WARN_DAY_KM = Decimal("250.0")
ORDER_KM_CHECK_TOLERANCE = Decimal("2.0")
MAX_HOURS_WORKED = Decimal("24.00")
WARN_HOURS_WORKED = Decimal("16.00")
WARN_ORDERS_PER_DAY = 45
WARN_MIN_ORDER_PAYOUT = Decimal("10.00")
WARN_MAX_ORDER_PAYOUT = Decimal("400.00")

# 20 distinct hues so categories & donut slices never visually collide
CATEGORY_COLOR_PALETTE: tuple[str, ...] = (
    "#E23744",  # Crimson Red
    "#F59E0B",  # Amber Gold
    "#2563EB",  # Royal Blue
    "#8B5CF6",  # Vivid Violet
    "#0D9488",  # Deep Teal
    "#EC4899",  # Hot Pink
    "#16A34A",  # Emerald Green
    "#EA580C",  # Burnt Orange
    "#0284C7",  # Sky Cyan
    "#4F46E5",  # Indigo
    "#65A30D",  # Lime Olive
    "#C026D3",  # Magenta
    "#D97706",  # Ochre
    "#059669",  # Jade
    "#DC2626",  # Scarlet
    "#7C3AED",  # Purple
    "#0891B2",  # Cerulean
    "#BE185D",  # Berry Rose
    "#78716C",  # Warm Stone
    "#475569",  # Slate Gray
)

LEGACY_CATEGORY_COLORS: tuple[str, ...] = (
    "#3B82F6",
    "#14B8A6",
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
    "local_cafe",
    "shopping_cart",
    "build",
    "phone_android",
    "wifi",
    "home",
    "lightbulb",
    "account_balance",
    "shield",
    "medical_services",
    "content_cut",
    "shopping_bag",
    "volunteer_activism",
    "handshake",
    "movie",
    "directions_bus",
    "confirmation_number",
    "smoking_rooms",
    "card_giftcard",
    "menu_book",
    "local_florist",
    "category",
    "more_horiz",
    "local_parking",
    "two_wheeler",
    "fastfood",
    "flash_on",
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
    "sports_motorsports",
    "umbrella",
)

SUGGESTED_SPEND_CATEGORIES: tuple[dict[str, object], ...] = (
    {"slug": "petrol", "system_key": "petrol", "name": "Petrol", "icon": "local_gas_station", "color": "#E23744"},
    {"slug": "food", "system_key": "food", "name": "Food", "icon": "restaurant", "color": "#F59E0B"},
    {"slug": "tea_snacks", "name": "Tea & Snacks", "icon": "local_cafe", "color": "#D97706"},
    {"slug": "groceries", "name": "Groceries", "icon": "shopping_cart", "color": "#16A34A"},
    {"slug": "bike_repair", "system_key": "bike_repair", "name": "Bike Repair", "icon": "build", "color": "#2563EB"},
    {"slug": "recharge", "system_key": "recharge", "name": "Recharge", "icon": "phone_android", "color": "#8B5CF6"},
    {"slug": "internet", "name": "Internet", "icon": "wifi", "color": "#0284C7"},
    {"slug": "rent", "system_key": "rent", "name": "Rent", "icon": "home", "color": "#0D9488"},
    {"slug": "bills", "name": "Bills (Electricity & Water)", "icon": "lightbulb", "color": "#EA580C"},
    {"slug": "emi", "system_key": "emi", "name": "EMI & Loans", "icon": "account_balance", "color": "#EC4899"},
    {"slug": "insurance_puc", "name": "Insurance & PUC", "icon": "shield", "color": "#059669"},
    {"slug": "medical", "name": "Medical", "icon": "medical_services", "color": "#DC2626"},
    {"slug": "haircut_care", "name": "Haircut & Care", "icon": "content_cut", "color": "#7C3AED"},
    {"slug": "shopping", "name": "Clothes & Shopping", "icon": "shopping_bag", "color": "#C026D3"},
    {"slug": "family_home", "name": "Family & Home", "icon": "volunteer_activism", "color": "#BE185D"},
    {"slug": "friends", "name": "Given to Friends", "icon": "handshake", "color": "#4F46E5"},
    {"slug": "movies_fun", "name": "Movies & Fun", "icon": "movie", "color": "#0891B2"},
    {"slug": "travel_bus", "name": "Travel & Bus", "icon": "directions_bus", "color": "#65A30D"},
    {"slug": "parking_challan", "name": "Parking & Challan", "icon": "confirmation_number", "color": "#78716C"},
    {"slug": "cigarette", "name": "Cigarette & Tobacco", "icon": "smoking_rooms", "color": "#475569"},
    {"slug": "gifts", "name": "Gifts", "icon": "card_giftcard", "color": "#E23744"},
    {"slug": "education", "name": "Education", "icon": "menu_book", "color": "#2563EB"},
    {"slug": "temple_donations", "name": "Temple & Donations", "icon": "local_florist", "color": "#F59E0B"},
    {"slug": "other", "system_key": "other", "name": "Other", "icon": "more_horiz", "color": "#475569"},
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
        "color": "#2563EB",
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
        "color": "#0D9488",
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
        "color": "#475569",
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
