import calendar
from dataclasses import dataclass
from datetime import date, timedelta
from decimal import Decimal
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.constants import MIN_DAYS_FOR_BEST_WEEKDAY_INSIGHT, today_ist
from app.models.category import SpendCategoryModel
from app.models.income import IncomeEntry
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


def _income_totals_for_range(
    db: Session,
    user_id: UUID,
    from_date: date,
    to_date: date,
) -> tuple[IncomeSplitTotals, int, Decimal]:
    row = db.execute(
        select(
            func.coalesce(func.sum(IncomeEntry.order_earnings), 0),
            func.coalesce(func.sum(IncomeEntry.incentive), 0),
            func.coalesce(func.sum(IncomeEntry.tips), 0),
            func.coalesce(func.sum(IncomeEntry.orders_count), 0),
            func.coalesce(func.sum(IncomeEntry.hours_worked), 0),
        ).where(
            IncomeEntry.user_id == user_id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date >= from_date,
            IncomeEntry.entry_date <= to_date,
        )
    ).one()

    order_earnings = round_money(Decimal(row[0]))
    incentive = round_money(Decimal(row[1]))
    tips = round_money(Decimal(row[2]))
    total = round_money(order_earnings + incentive + tips)
    orders_count = int(row[3])
    hours_worked = round_money(Decimal(row[4]))
    return (
        IncomeSplitTotals(
            order_earnings=order_earnings,
            incentive=incentive,
            tips=tips,
            total=total,
        ),
        orders_count,
        hours_worked,
    )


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
    """Return (best_weekday_over_last_8w, has_enough_history_for_insight)."""
    earliest_date = db.scalar(
        select(func.min(IncomeEntry.entry_date)).where(
            IncomeEntry.user_id == user_id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date <= ref_date,
        )
    )
    has_three_weeks = (
        earliest_date is not None
        and (ref_date - earliest_date).days >= (MIN_DAYS_FOR_BEST_WEEKDAY_INSIGHT - 1)
    )

    window_start = ref_date - timedelta(days=55)
    daily_rows = db.execute(
        select(
            IncomeEntry.entry_date,
            func.coalesce(
                func.sum(IncomeEntry.order_earnings + IncomeEntry.incentive + IncomeEntry.tips),
                0,
            ).label("day_total"),
        )
        .where(
            IncomeEntry.user_id == user_id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date >= window_start,
            IncomeEntry.entry_date <= ref_date,
        )
        .group_by(IncomeEntry.entry_date)
    ).all()

    if not daily_rows:
        return None, False

    totals_by_wd: dict[int, list[Decimal]] = {}
    for entry_date, day_total in daily_rows:
        wd = entry_date.weekday()
        totals_by_wd.setdefault(wd, []).append(round_money(Decimal(day_total)))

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
    income_split, orders_count, hours_worked = _income_totals_for_range(
        db,
        user.id,
        from_date,
        to_date,
    )
    spend_total = _spend_total_for_range(db, user.id, from_date, to_date)
    net_profit = round_money(income_split.total - spend_total)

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

    best_day_row = db.execute(
        select(
            IncomeEntry.entry_date,
            func.coalesce(
                func.sum(IncomeEntry.order_earnings + IncomeEntry.incentive + IncomeEntry.tips),
                0,
            ).label("day_total"),
        )
        .where(
            IncomeEntry.user_id == user.id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date >= from_date,
            IncomeEntry.entry_date <= to_date,
        )
        .group_by(IncomeEntry.entry_date)
        .order_by(
            func.sum(IncomeEntry.order_earnings + IncomeEntry.incentive + IncomeEntry.tips).desc(),
            IncomeEntry.entry_date.desc(),
        )
        .limit(1)
    ).first()
    best_day = (
        BestDayOut(date=best_day_row[0], income=round_money(Decimal(best_day_row[1])))
        if best_day_row is not None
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

    prev_income, _, _ = _income_totals_for_range(db, user.id, prev_from, prev_to)
    prev_spend = _spend_total_for_range(db, user.id, prev_from, prev_to)
    prev_net = round_money(prev_income.total - prev_spend)

    insights: list[SmartInsightOut] = []
    # Highlight fuel/top category trend using stable system_key or renamed category label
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

    today = today_ist()
    if ref_date == today and user.daily_goal > Decimal("0.00"):
        today_inc, _, _ = _income_totals_for_range(db, user.id, today, today)
        shortfall = round_money(user.daily_goal - today_inc.total)
        if shortfall > Decimal("0.00"):
            insights.append(
                SmartInsightOut(
                    code="daily_goal_gap",
                    title=f"You're {_format_inr_plain(shortfall)} short of today's goal",
                    tone="info",
                )
            )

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

    fuel_block = ReportFuelSummary(
        km_ridden=fuel_summary.km_ridden,
        litres=fuel_summary.litres,
        fuel_cost=fuel_summary.fuel_cost,
        average_mileage=fuel_summary.average_mileage,
        average_price_per_litre=fuel_summary.average_price_per_litre,
        fuel_cost_per_km=fuel_summary.fuel_cost_per_km,
        earnings_per_km=fuel_summary.earnings_per_km,
        net_after_fuel=fuel_summary.net_after_fuel,
        fuel_percent_of_income=fuel_summary.fuel_percent_of_income,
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
            income_percent=_pct_change(income_split.total, prev_income.total),
            spend_percent=_pct_change(spend_total, prev_spend),
            net_percent=_pct_change(net_profit, prev_net),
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
    income_split, orders_count, hours_worked = _income_totals_for_range(
        db,
        user_id,
        from_date,
        to_date,
    )
    prev_income, _, _ = _income_totals_for_range(db, user_id, prev_from, prev_to)

    daily_rows = db.execute(
        select(
            IncomeEntry.entry_date,
            func.coalesce(func.sum(IncomeEntry.order_earnings), 0),
            func.coalesce(func.sum(IncomeEntry.incentive), 0),
            func.coalesce(func.sum(IncomeEntry.tips), 0),
            func.coalesce(func.sum(IncomeEntry.orders_count), 0),
            func.coalesce(func.sum(IncomeEntry.hours_worked), 0),
        )
        .where(
            IncomeEntry.user_id == user_id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date >= from_date,
            IncomeEntry.entry_date <= to_date,
        )
        .group_by(IncomeEntry.entry_date)
    ).all()

    by_date: dict[date, DailyIncomePoint] = {}
    for d, oe, inc, tips, orders, hrs in daily_rows:
        oe_d = round_money(Decimal(oe))
        inc_d = round_money(Decimal(inc))
        tips_d = round_money(Decimal(tips))
        by_date[d] = DailyIncomePoint(
            date=d,
            order_earnings=oe_d,
            incentive=inc_d,
            tips=tips_d,
            total=round_money(oe_d + inc_d + tips_d),
            orders_count=int(orders),
            hours_worked=round_money(Decimal(hrs)),
        )

    series: list[DailyIncomePoint] = []
    cursor = from_date
    while cursor <= to_date:
        series.append(
            by_date.get(
                cursor,
                DailyIncomePoint(
                    date=cursor,
                    order_earnings=Decimal("0.00"),
                    incentive=Decimal("0.00"),
                    tips=Decimal("0.00"),
                    total=Decimal("0.00"),
                    orders_count=0,
                    hours_worked=Decimal("0.00"),
                ),
            )
        )
        cursor += timedelta(days=1)

    if income_split.total > Decimal("0.00"):
        split_pct = IncomeSplitPercentages(
            order_earnings=round_money((income_split.order_earnings / income_split.total) * Decimal("100")),
            incentive=round_money((income_split.incentive / income_split.total) * Decimal("100")),
            tips=round_money((income_split.tips / income_split.total) * Decimal("100")),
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
        total_income=income_split.total,
        daily_series=series,
        split_percentages=split_pct,
        best_weekday=best_wd,
        per_order=round_money(income_split.total / Decimal(orders_count)) if orders_count > 0 else None,
        per_hour=(
            round_money(income_split.total / hours_worked)
            if hours_worked > Decimal("0.00")
            else None
        ),
        previous_income_total=prev_income.total,
        change_percent=_pct_change(income_split.total, prev_income.total),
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
