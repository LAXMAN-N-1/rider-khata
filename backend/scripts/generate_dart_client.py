#!/usr/bin/env python3
"""Generate typed Dart API models and endpoint constants from FastAPI's OpenAPI schema."""

import json
import sys
from pathlib import Path
from typing import Any

BACKEND_DIR = Path(__file__).resolve().parent.parent
REPO_ROOT = BACKEND_DIR.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from app.main import app  # noqa: E402

MONEY_FIELDS = {
    "daily_goal",
    "order_earnings",
    "incentive",
    "tips",
    "total",
    "amount",
    "today_spend",
    "net_profit",
    "income",
    "spend",
    "saved",
    "paid",
    "remaining",
    "total_amount",
    "daily_needed",
    "income_max",
    "spend_min",
    "spend_max",
    "target_min",
    "target_max",
    "spend_total",
    "contributions_total",
    "per_order",
    "per_hour",
    "total_income",
    "previous_income_total",
    "previous_spend_total",
    "average_income",
    "price_per_litre",
    "cost",
    "cost_per_km",
    "fuel_cost",
    "fuel_cost_this_week",
    "estimated_fuel_today",
    "net_after_fuel_today",
    "average_price_per_litre",
    "fuel_cost_per_km",
    "earnings_per_km",
    "net_after_fuel",
    "last_rate_per_litre",
    "payout",
    "tip",
    "pay_per_km",
    "running_payout",
    "running_tip",
    "running_total",
    "earnings",
    "earnings_diff",
    "tips_diff",
    "missing_payout",
    "orders_payout_sum",
    "orders_tip_sum",
    "day_entry_order_earnings",
    "day_entry_incentive",
    "day_entry_tips",
    "fuel_used_cost",
    "petrol_bought",
    "fuel_log_cost",
    "unlinked_petrol_amount",
    "pay_per_order_km",
    "income_after_fuel",
    "income_after_fuel_per_km",
    "headline_amount",
    "earned",
    "spent",
    "previous_headline_amount",
    "goal_target_for_period",
    "today_per_order",
    "total_payout",
    "avg_payout_per_trip",
    "avg_payout_per_order",
    "avg_pay_per_km",
}

SKIP_SCHEMAS = {"HTTPValidationError", "ValidationError"}


def to_camel(snake: str) -> str:
    parts = snake.split("_")
    return parts[0] + "".join(p.capitalize() for p in parts[1:])


def _unwrap_nullable(prop: dict[str, Any]) -> tuple[dict[str, Any], bool]:
    if "anyOf" in prop:
        non_null = [item for item in prop["anyOf"] if item.get("type") != "null"]
        is_nullable = any(item.get("type") == "null" for item in prop["anyOf"])
        if non_null:
            # Prefer string over number for Decimal input schemas
            chosen = next((x for x in non_null if x.get("type") == "string"), non_null[0])
            return chosen, is_nullable
    return prop, False


def _dart_type_and_parser(
    schema_name: str,
    prop_name: str,
    prop_schema: dict[str, Any],
    is_required: bool,
) -> tuple[str, str, str, str]:
    """Return (dart_field_name, dart_type, from_json_expr, to_json_expr)."""
    unwrapped, nullable_union = _unwrap_nullable(prop_schema)
    nullable = nullable_union or (not is_required)
    q = "?" if nullable else ""
    camel = to_camel(prop_name)

    if "$ref" in unwrapped:
        ref_name = unwrapped["$ref"].split("/")[-1]
        dart_type = f"{ref_name}{q}"
        if nullable:
            from_json = (
                f"json['{prop_name}'] == null ? null : {ref_name}.fromJson(json['{prop_name}'] as Map<String, dynamic>)"
            )
            to_json = f"if ({camel} != null) '{prop_name}': {camel}!.toJson(),"
        else:
            from_json = f"{ref_name}.fromJson(json['{prop_name}'] as Map<String, dynamic>)"
            to_json = f"'{prop_name}': {camel}.toJson(),"
        return camel, dart_type, from_json, to_json

    is_percentage_schema = schema_name == "IncomeSplitPercentages"
    if not is_percentage_schema and (
        (prop_name in MONEY_FIELDS and prop_name != "total")
        or (prop_name == "total" and unwrapped.get("type") == "string")
    ):
        field_name = f"{camel}Paise"
        dart_type = f"int{q}"
        if nullable:
            from_json = (
                f"json['{prop_name}'] == null ? null : MoneyFormatter.parsePaise(json['{prop_name}'])"
            )
            to_json = (
                f"if ({field_name} != null) '{prop_name}': MoneyFormatter.paiseToApiString({field_name}!),"
            )
        else:
            from_json = f"MoneyFormatter.parsePaise(json['{prop_name}'])"
            to_json = f"'{prop_name}': MoneyFormatter.paiseToApiString({field_name}),"
        return field_name, dart_type, from_json, to_json

    schema_type = unwrapped.get("type")
    if schema_type == "array":
        items = unwrapped.get("items", {})
        if "$ref" in items:
            item_cls = items["$ref"].split("/")[-1]
            dart_type = f"List<{item_cls}>{q}"
            list_expr = (
                f"(json['{prop_name}'] as List<dynamic>).map((e) => {item_cls}.fromJson(e as Map<String, dynamic>)).toList()"
            )
            to_expr = f"{camel}.map((e) => e.toJson()).toList()"
        elif items.get("type") == "string":
            dart_type = f"List<String>{q}"
            list_expr = (
                f"(json['{prop_name}'] as List<dynamic>).map((e) => e.toString()).toList()"
            )
            to_expr = camel
        else:
            dart_type = f"List<dynamic>{q}"
            list_expr = f"(json['{prop_name}'] as List<dynamic>)"
            to_expr = camel
        if nullable:
            from_json = f"json['{prop_name}'] == null ? null : {list_expr}"
            to_json = f"if ({camel} != null) '{prop_name}': {camel}!.map((e) => e.toJson()).toList()," if "$ref" in items else f"if ({camel} != null) '{prop_name}': {camel},"
        else:
            from_json = f"json['{prop_name}'] == null ? const [] : {list_expr}"
            to_json = f"'{prop_name}': {to_expr},"
        return camel, dart_type, from_json, to_json

    if schema_type == "integer":
        dart_type = f"int{q}"
        from_json = (
            f"json['{prop_name}'] as int?"
            if nullable
            else f"(json['{prop_name}'] as num).toInt()"
        )
    elif schema_type == "boolean":
        dart_type = f"bool{q}"
        from_json = (
            f"json['{prop_name}'] as bool?"
            if nullable
            else f"json['{prop_name}'] as bool"
        )
    elif schema_type == "object":
        dart_type = f"Map<String, dynamic>{q}"
        from_json = (
            f"json['{prop_name}'] == null ? null : Map<String, dynamic>.from(json['{prop_name}'] as Map)"
            if nullable
            else f"json['{prop_name}'] == null ? const {{}} : Map<String, dynamic>.from(json['{prop_name}'] as Map)"
        )
    else:
        dart_type = f"String{q}"
        from_json = (
            f"json['{prop_name}']?.toString()"
            if nullable
            else f"(json['{prop_name}'] ?? '').toString()"
        )

    to_json = (
        f"if ({camel} != null) '{prop_name}': {camel},"
        if nullable
        else f"'{prop_name}': {camel},"
    )
    return camel, dart_type, from_json, to_json


def generate() -> None:
    spec = app.openapi()
    (BACKEND_DIR / "openapi.json").write_text(json.dumps(spec, indent=2) + "\n")

    schemas: dict[str, Any] = spec["components"]["schemas"]
    lines: list[str] = [
        "// GENERATED FILE — DO NOT EDIT BY HAND.",
        "// Run: cd backend && .venv/bin/python scripts/generate_dart_client.py",
        "",
        "import 'package:rider_khata/core/formatters.dart';",
        "",
        "class ApiPaths {",
        "  ApiPaths._();",
        "",
        "  static const String health = '/health';",
        "  static const String healthDb = '/health/db';",
        "  static const String authRegister = '/api/v1/auth/register';",
        "  static const String authLogin = '/api/v1/auth/login';",
        "  static const String authLogoutAll = '/api/v1/auth/logout-all';",
        "  static const String me = '/api/v1/me';",
        "  static const String mePassword = '/api/v1/me/password';",
        "  static const String income = '/api/v1/income';",
        "  static const String orders = '/api/v1/orders';",
        "  static const String dutyStart = '/api/v1/duty/start';",
        "  static const String dutyEnd = '/api/v1/duty/end';",
        "  static const String days = '/api/v1/days';",
        "  static const String home = '/api/v1/home';",
        "  static const String spends = '/api/v1/spends';",
        "  static const String quickAdds = '/api/v1/quick-adds';",
        "  static const String categories = '/api/v1/categories';",
        "  static const String targets = '/api/v1/targets';",
        "  static const String reportsSummary = '/api/v1/reports/summary';",
        "  static const String reportsIncomeAnalysis = '/api/v1/reports/income-analysis';",
        "  static const String reportsSpendAnalysis = '/api/v1/reports/spend-analysis';",
        "  static const String dashboardToday = '/api/v1/dashboard/today';",
        "  static const String vehicle = '/api/v1/vehicle';",
        "  static const String fuelLogs = '/api/v1/fuel-logs';",
        "  static const String fuelUnlinked = '/api/v1/fuel/unlinked';",
        "  static const String fuelSummary = '/api/v1/fuel/summary';",
        "  static const String fuelMileage = '/api/v1/fuel/mileage';",
        "  static const String fuelEstimate = '/api/v1/fuel/estimate';",
        "  static const String odometerReadings = '/api/v1/odometer-readings';",
        "  static const String appVersion = '/api/v1/app/version';",
        "  static const String appConfig = '/api/v1/app/config';",
        "}",
        "",
    ]

    for name, schema in schemas.items():
        if name in SKIP_SCHEMAS or schema.get("type") != "object":
            continue
        props: dict[str, Any] = schema.get("properties", {})
        required = set(schema.get("required", []))

        fields_meta = [
            _dart_type_and_parser(name, prop_name, prop_schema, prop_name in required)
            for prop_name, prop_schema in props.items()
        ]

        lines.append(f"class {name} {{")
        for field_name, dart_type, _, _ in fields_meta:
            lines.append(f"  final {dart_type} {field_name};")
        lines.append("")
        lines.append(f"  const {name}({{")
        for field_name, dart_type, _, _ in fields_meta:
            req_kw = "" if dart_type.endswith("?") else "required "
            lines.append(f"    {req_kw}this.{field_name},")
        lines.append("  });")
        lines.append("")
        lines.append(f"  factory {name}.fromJson(Map<String, dynamic> json) {{")
        lines.append(f"    return {name}(")
        for field_name, _, from_json, _ in fields_meta:
            lines.append(f"      {field_name}: {from_json},")
        lines.append("    );")
        lines.append("  }")
        lines.append("")
        lines.append("  Map<String, dynamic> toJson() {")
        lines.append("    return <String, dynamic>{")
        for _, _, _, to_json in fields_meta:
            lines.append(f"      {to_json}")
        lines.append("    };")
        lines.append("  }")
        lines.append("}")
        lines.append("")

    out_path = REPO_ROOT / "mobile" / "lib" / "core" / "api" / "generated_models.dart"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text("\n".join(lines))
    print(f"Generated {out_path} ({len(schemas)} schemas)")


if __name__ == "__main__":
    generate()
