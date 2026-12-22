import calendar
from dataclasses import dataclass
from datetime import date, timedelta
from decimal import Decimal
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.constants import MIN_DAYS_FOR_BEST_WEEKDAY_INSIGHT
from app.models.category import SpendCategoryModel
from app.models.income import IncomeEntry
from app.models.order import Order
from app.models.spend import SpendEntry
from app.models.target import TargetContribution
from app.models.user import User
from app.schemas.common import round_money
from app.schemas.report import (
    BestDayOut,
    BestWeekdayOut,
    DailyIncomePoint,
    DailySpendPoint,
    IncomeAnalysisOut,
    IncomeSplitPercentages,
    IncomeSplitTotals,
    PeriodChangeOut,
    ReportFuelSummary,
    ReportPeriod,
    ReportSummaryOut,
    SmartInsightOut,
    SpendAnalysisOut,
    SpendCategoryBreakdownItem,
    TopSpendCategoryOut,
)
from app.services.categories import build_category_lookup
from app.services.day_metrics import build_days_range, build_period_metrics
from app.services.fuel import build_fuel_summary

_WEEKDAY_NAMES = (
    "Monday",
    "Tuesday",
    "Wednesday",
    "Thursday",
    "Friday",
    "Saturday",
    "Sunday",
)


@dataclass
class _CategoryAggregate:
    key: str
    slug: str
    category_id: UUID | None
    name: str
    color: str
    icon: str
    system_key: str | None
    amount: Decimal


def resolve_period_bounds(
    period: ReportPeriod,
    ref_date: date,
    *,
    custom_from: date | None = None,
    custom_to: date | None = None,
) -> tuple[date, date, date, date]:
    """Return (from_date, to_date, prev_from_date, prev_to_date) for period or custom range."""
    if custom_from is not None and custom_to is not None:
        span_days = (custom_to - custom_from).days
        prev_to = custom_from - timedelta(days=1)
        prev_from = prev_to - timedelta(days=span_days)
        return custom_from, custom_to, prev_from, prev_to

    if period == "week":
        from_date = ref_date - timedelta(days=ref_date.weekday())
        to_date = from_date + timedelta(days=6)
        prev_from = from_date - timedelta(days=7)
        prev_to = to_date - timedelta(days=7)
        return from_date, to_date, prev_from, prev_to

    from_date = date(ref_date.year, ref_date.month, 1)
    last_day = calendar.monthrange(ref_date.year, ref_date.month)[1]
    to_date = date(ref_date.year, ref_date.month, last_day)
    prev_to = from_date - timedelta(days=1)
    prev_from = date(prev_to.year, prev_to.month, 1)
    return from_date, to_date, prev_from, prev_to


def _pct_change(current: Decimal, previous: Decimal) -> Decimal | None:
    if previous == Decimal("0.00"):
        return None
    return round_money(((current - previous) / abs(previous)) * Decimal("100"))


def _spend_total_for_range(
    db: Session,
    user_id: UUID,
    from_date: date,
    to_date: date,
) -> Decimal:
    raw = db.scalar(
        select(func.coalesce(func.sum(SpendEntry.amount), 0)).where(
            SpendEntry.user_id == user_id,
            SpendEntry.deleted_at.is_(None),
            SpendEntry.entry_date >= from_date,
            SpendEntry.entry_date <= to_date,
        )
    )
    return round_money(Decimal(raw or 0))


def _resolve_cat_meta(
    cat_id: UUID | None,
    cat_slug: str,
    by_id: dict[UUID, SpendCategoryModel],
    by_slug: dict[str, SpendCategoryModel],
) -> tuple[str, str, UUID | None, str, str, str, str | None]:
    cat = by_id.get(cat_id) if cat_id is not None else None
    if cat is None:
        cat = by_slug.get(cat_slug)
    if cat is not None:
        return (
            str(cat.id),
            cat.slug,
            cat.id,
            cat.name,
            cat.color,
            cat.icon,
            cat.system_key,
        )
    return (
        cat_slug,
        cat_slug,
        None,
        cat_slug.replace("_", " ").title(),
        "#6B7280",
        "category",
        cat_slug if cat_slug == "petrol" else None,
    )


def _spend_by_category(
    db: Session,
    user_id: UUID,
    from_date: date,
    to_date: date,
    by_id: dict[UUID, SpendCategoryModel],
    by_slug: dict[str, SpendCategoryModel],
) -> dict[str, _CategoryAggregate]:
    rows = db.execute(
        select(
            SpendEntry.category_id,
            SpendEntry.category,
            func.coalesce(func.sum(SpendEntry.amount), 0),
        )
        .where(
            SpendEntry.user_id == user_id,
            SpendEntry.deleted_at.is_(None),
            SpendEntry.entry_date >= from_date,
            SpendEntry.entry_date <= to_date,
        )
        .group_by(SpendEntry.category_id, SpendEntry.category)
    ).all()

    agg: dict[str, _CategoryAggregate] = {}
    for cat_id, slug, amt in rows:
        key, resolved_slug, resolved_id, name, color, icon, sys_key = _resolve_cat_meta(
            cat_id,
            str(slug),
            by_id,
            by_slug,
        )
        amt_dec = round_money(Decimal(amt))
        if key in agg:
            agg[key].amount = round_money(agg[key].amount + amt_dec)
        else:
            agg[key] = _CategoryAggregate(
                key=key,
                slug=resolved_slug,
                category_id=resolved_id,
                name=name,
                color=color,
                icon=icon,
                system_key=sys_key,
                amount=amt_dec,
            )
    return agg


def _compute_best_weekday_8w(
    db: Session,
    user_id: UUID,
    ref_date: date,
) -> tuple[BestWeekdayOut | None, bool]:
    """Return (best_weekday_over_last_8w, has_enough_history_for_insight) using canonical day earnings."""
    earliest_inc = db.scalar(
        select(func.min(IncomeEntry.entry_date)).where(
            IncomeEntry.user_id == user_id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date <= ref_date,
        )
    )
    earliest_ord = db.scalar(
        select(func.min(Order.order_date)).where(
            Order.user_id == user_id,
            Order.deleted_at.is_(None),
            Order.order_date <= ref_date,
        )
    )
    candidates = [d for d in (earliest_inc, earliest_ord) if d is not None]
    earliest_date = min(candidates) if candidates else None
    has_three_weeks = (
        earliest_date is not None
        and (ref_date - earliest_date).days >= (MIN_DAYS_FOR_BEST_WEEKDAY_INSIGHT - 1)
    )

    window_start = ref_date - timedelta(days=55)
    days, _ = build_days_range(db, user_id, window_start, ref_date, include_lists=False)

    totals_by_wd: dict[int, list[Decimal]] = {}
    for d in days:
        if d.earnings > Decimal("0.00"):
            wd = d.date.weekday()
            totals_by_wd.setdefault(wd, []).append(d.earnings)

    if not totals_by_wd:
        return None, False

    best_wd = -1
    best_avg = Decimal("-1")
    best_days = 0
    for wd, values in totals_by_wd.items():
        avg = round_money(sum(values, Decimal("0.00")) / Decimal(len(values)))
        if avg > best_avg:
            best_avg = avg
            best_wd = wd
            best_days = len(values)

    return (
        BestWeekdayOut(
            weekday=best_wd,
            weekday_name=_WEEKDAY_NAMES[best_wd],
            average_income=best_avg,
            days_logged=best_days,
        ),
        has_three_weeks,
    )


def _format_inr_plain(amount: Decimal) -> str:
    """Format whole rupees with Indian comma grouping for readable insight messages."""
    whole = int(round_money(amount))
    s = str(abs(whole))
    if len(s) <= 3:
        grouped = s
    else:
        last_three = s[-3:]
        rest = s[:-3]
        parts: list[str] = []
        while len(rest) > 2:
            parts.insert(0, rest[-2:])
            rest = rest[:-2]
        if rest:
            parts.insert(0, rest)
        grouped = f"{','.join(parts)},{last_three}"
    return f"₹{grouped}"


def build_report_summary(
    db: Session,
    user: User,
    period: ReportPeriod,
    ref_date: date,
    *,
    custom_from: date | None = None,
    custom_to: date | None = None,
) -> ReportSummaryOut:
    from_date, to_date, prev_from, prev_to = resolve_period_bounds(
        period,
        ref_date,
        custom_from=custom_from,
        custom_to=custom_to,
    )
    pm = build_period_metrics(db, user.id, from_date, to_date)
    prev_pm = build_period_metrics(db, user.id, prev_from, prev_to)

    income_split = IncomeSplitTotals(
        order_earnings=pm.order_earnings_total,
        incentive=pm.incentive_total,
        tips=pm.tips_total,
        total=pm.earnings_total,
    )
    orders_count = pm.orders_count
    hours_worked = pm.hours_worked
    spend_total = pm.spend_total
    net_profit = pm.net_profit

    contrib_raw = db.scalar(
        select(func.coalesce(func.sum(TargetContribution.amount), 0)).where(
            TargetContribution.user_id == user.id,
            TargetContribution.deleted_at.is_(None),
            TargetContribution.contribution_date >= from_date,
            TargetContribution.contribution_date <= to_date,
        )
    )
    contributions_total = round_money(Decimal(contrib_raw or 0))

    per_order = (
        round_money(income_split.total / Decimal(orders_count)) if orders_count > 0 else None
    )
    per_hour = (
        round_money(income_split.total / hours_worked)
        if hours_worked > Decimal("0.00")
        else None
    )

    earning_days = [d for d in pm.days if d.earnings > Decimal("0.00")]
    best_day_metric = (
        max(earning_days, key=lambda d: (d.earnings, d.date))
        if earning_days
        else None
    )
    best_day = (
        BestDayOut(date=best_day_metric.date, income=best_day_metric.earnings)
        if best_day_metric is not None
        else None
    )

    by_id, by_slug = build_category_lookup(db, user.id)
    cat_map = _spend_by_category(db, user.id, from_date, to_date, by_id, by_slug)
    prev_cat_map = _spend_by_category(db, user.id, prev_from, prev_to, by_id, by_slug)

    top_agg: _CategoryAggregate | None = None
    top_spend_category: TopSpendCategoryOut | None = None
    if cat_map and spend_total > Decimal("0.00"):
        top_agg = max(cat_map.values(), key=lambda item: item.amount)
        top_spend_category = TopSpendCategoryOut(
            category=top_agg.slug,
            category_id=top_agg.category_id,
            category_name=top_agg.name,
            color=top_agg.color,
            icon=top_agg.icon,
            amount=top_agg.amount,
            percent=round_money((top_agg.amount / spend_total) * Decimal("100")),
        )

    insights: list[SmartInsightOut] = []
    if top_agg is not None:
        prev_cat = prev_cat_map.get(top_agg.key)
        prev_cat_amt = prev_cat.amount if prev_cat is not None else Decimal("0.00")
        cat_pct = _pct_change(top_agg.amount, prev_cat_amt)
        if cat_pct is not None and abs(cat_pct) >= Decimal("5.00"):
            direction = "up" if cat_pct > 0 else "down"
            unit = "week" if period == "week" else "month"
            insights.append(
                SmartInsightOut(
                    code="category_trend",
                    title=f"{top_agg.name} is {direction} {abs(cat_pct):.0f}% vs last {unit}",
                    tone="warning" if cat_pct > 0 else "positive",
                )
            )

    best_wd, has_three_weeks = _compute_best_weekday_8w(db, user.id, ref_date)
    if best_wd is not None and has_three_weeks:
        insights.append(
            SmartInsightOut(
                code="best_weekday",
                title=f"{best_wd.weekday_name}s are your best day (avg {_format_inr_plain(best_wd.average_income)})",
                tone="positive",
            )
        )

    if period == "month" and custom_from is None and income_split.total > Decimal("0.00") and from_date <= ref_date <= to_date:
        days_elapsed = (ref_date - from_date).days + 1
        days_in_month = (to_date - from_date).days + 1
        projected = round_money((income_split.total / Decimal(days_elapsed)) * Decimal(days_in_month))
        insights.append(
            SmartInsightOut(
                code="monthly_pace",
                title=f"At this pace you'll hit {_format_inr_plain(projected)} this month",
                tone="info",
            )
        )

    # Note: today's goal insight (daily_goal_gap) intentionally stays on Home only, not weekly/monthly reports!

    fuel_summary = build_fuel_summary(
        db,
        user.id,
        period,
        ref_date,
        custom_from=from_date,
        custom_to=to_date,
    )
    for fi in fuel_summary.insights:
        insights.append(SmartInsightOut(code=fi.code, title=fi.title, tone=fi.tone))

    if pm.order_mix_insight:
        insights.append(
            SmartInsightOut(
                code="order_mix",
                title=pm.order_mix_insight,
                tone="info",
            )
        )

    fuel_block = ReportFuelSummary(
        km_ridden=fuel_summary.km_ridden,
        litres=fuel_summary.litres,
        fuel_cost=fuel_summary.fuel_cost,
        petrol_bought=fuel_summary.petrol_bought,
        fuel_log_cost=fuel_summary.fuel_log_cost,
        fuel_used_litres=fuel_summary.fuel_used_litres,
        fuel_used_cost=fuel_summary.fuel_used_cost,
        fuel_confidence=fuel_summary.fuel_confidence,
        average_mileage=fuel_summary.average_mileage,
        average_price_per_litre=fuel_summary.average_price_per_litre,
        fuel_cost_per_km=fuel_summary.fuel_cost_per_km,
        earnings_per_km=fuel_summary.earnings_per_km,
        income_after_fuel=fuel_summary.income_after_fuel,
        net_after_fuel=fuel_summary.income_after_fuel,
        fuel_percent_of_income=fuel_summary.fuel_percent_of_income,
        km_coverage_days=fuel_summary.km_coverage_days,
        total_logged_days=fuel_summary.total_logged_days,
        unlinked_petrol_count=fuel_summary.unlinked_petrol_count,
        full_fills_count=fuel_summary.full_fills_count,
        calibration_status=fuel_summary.calibration_status,
    )

    return ReportSummaryOut(
        period=period,
        from_date=from_date,
        to_date=to_date,
        prev_from_date=prev_from,
        prev_to_date=prev_to,
        income=income_split,
        spend_total=spend_total,
        net_profit=net_profit,
        contributions_total=contributions_total,
        orders_count=orders_count,
        hours_worked=hours_worked,
        per_order=per_order,
        per_hour=per_hour,
        best_day=best_day,
        top_spend_category=top_spend_category,
        change_vs_previous=PeriodChangeOut(
            income_percent=_pct_change(income_split.total, prev_pm.earnings_total),
            spend_percent=_pct_change(spend_total, prev_pm.spend_total),
            net_percent=_pct_change(net_profit, prev_pm.net_profit),
        ),
        insights=insights,
        fuel=fuel_block,
    )


def build_income_analysis(
    db: Session,
    user_id: UUID,
    period: ReportPeriod,
    ref_date: date,
    *,
    custom_from: date | None = None,
    custom_to: date | None = None,
) -> IncomeAnalysisOut:
    from_date, to_date, prev_from, prev_to = resolve_period_bounds(
        period,
        ref_date,
        custom_from=custom_from,
        custom_to=custom_to,
    )
    pm = build_period_metrics(db, user_id, from_date, to_date)
    prev_pm = build_period_metrics(db, user_id, prev_from, prev_to)

    series: list[DailyIncomePoint] = []
    for d in pm.days:
        if d.earnings_source == "day_entry":
            oe = d.tally.day_entry_order_earnings
            inc = d.tally.day_entry_incentive
            tips = d.tally.day_entry_tips
        elif d.earnings_source == "orders":
            oe = d.tally.orders_payout_sum
            inc = Decimal("0.00")
            tips = d.tally.orders_tip_sum
        else:
            oe = Decimal("0.00")
            inc = Decimal("0.00")
            tips = Decimal("0.00")
        series.append(
            DailyIncomePoint(
                date=d.date,
                order_earnings=oe,
                incentive=inc,
                tips=tips,
                total=d.earnings,
                orders_count=d.orders_count,
                hours_worked=d.hours_worked,
            )
        )

    if pm.earnings_total > Decimal("0.00"):
        split_pct = IncomeSplitPercentages(
            order_earnings=round_money((pm.order_earnings_total / pm.earnings_total) * Decimal("100")),
            incentive=round_money((pm.incentive_total / pm.earnings_total) * Decimal("100")),
            tips=round_money((pm.tips_total / pm.earnings_total) * Decimal("100")),
        )
    else:
        split_pct = IncomeSplitPercentages(
            order_earnings=Decimal("0.00"),
            incentive=Decimal("0.00"),
            tips=Decimal("0.00"),
        )

    best_wd, _ = _compute_best_weekday_8w(db, user_id, ref_date)

    return IncomeAnalysisOut(
        period=period,
        from_date=from_date,
        to_date=to_date,
        total_income=pm.earnings_total,
        daily_series=series,
        split_percentages=split_pct,
        best_weekday=best_wd,
        per_order=round_money(pm.earnings_total / Decimal(pm.orders_count)) if pm.orders_count > 0 else None,
        per_hour=(
            round_money(pm.earnings_total / pm.hours_worked)
            if pm.hours_worked > Decimal("0.00")
            else None
        ),
        previous_income_total=prev_pm.earnings_total,
        change_percent=_pct_change(pm.earnings_total, prev_pm.earnings_total),
        order_km=pm.order_km,
        day_km=pm.day_km,
        dead_km=pm.dead_km,
        productive_km_percent=pm.productive_km_percent,
        pay_per_order_km=pm.pay_per_order_km,
        earnings_per_km=pm.earnings_per_km,
        km_coverage_days=pm.km_coverage_days,
        total_logged_days=pm.total_logged_days,
        best_time_slot=pm.best_time_slot,
        hourly_slots=pm.hourly_slots,
        order_mix=pm.order_mix,
        order_mix_insight=pm.order_mix_insight,
    )


def build_spend_analysis(
    db: Session,
    user_id: UUID,
    period: ReportPeriod,
    ref_date: date,
    *,
    custom_from: date | None = None,
    custom_to: date | None = None,
) -> SpendAnalysisOut:
    from_date, to_date, prev_from, prev_to = resolve_period_bounds(
        period,
        ref_date,
        custom_from=custom_from,
        custom_to=custom_to,
    )
    total = _spend_total_for_range(db, user_id, from_date, to_date)
    prev_total = _spend_total_for_range(db, user_id, prev_from, prev_to)

    by_id, by_slug = build_category_lookup(db, user_id)
    cat_map = _spend_by_category(db, user_id, from_date, to_date, by_id, by_slug)

    categories = [
        SpendCategoryBreakdownItem(
            category=item.slug,
            category_id=item.category_id,
            category_name=item.name,
            color=item.color,
            icon=item.icon,
            amount=item.amount,
            percent=(
                round_money((item.amount / total) * Decimal("100"))
                if total > Decimal("0.00")
                else Decimal("0.00")
            ),
        )
        for item in sorted(cat_map.values(), key=lambda x: x.amount, reverse=True)
    ]

    daily_rows = db.execute(
        select(
            SpendEntry.entry_date,
            func.coalesce(func.sum(SpendEntry.amount), 0),
        )
        .where(
            SpendEntry.user_id == user_id,
            SpendEntry.deleted_at.is_(None),
            SpendEntry.entry_date >= from_date,
            SpendEntry.entry_date <= to_date,
        )
        .group_by(SpendEntry.entry_date)
    ).all()
    by_date = {d: round_money(Decimal(amt)) for d, amt in daily_rows}

    series: list[DailySpendPoint] = []
    cursor = from_date
    while cursor <= to_date:
        series.append(DailySpendPoint(date=cursor, amount=by_date.get(cursor, Decimal("0.00"))))
        cursor += timedelta(days=1)

    return SpendAnalysisOut(
        period=period,
        from_date=from_date,
        to_date=to_date,
        total=total,
        categories=categories,
        daily_series=series,
        previous_spend_total=prev_total,
        change_percent=_pct_change(total, prev_total),
    )
