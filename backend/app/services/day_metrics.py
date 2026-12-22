from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, timedelta
from decimal import Decimal
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.constants import (
    IST_TZ,
    ORDER_KM_CHECK_TOLERANCE,
    WARN_DAY_KM,
    today_ist,
)
from app.models.category import SpendCategoryModel
from app.models.income import DuplicateIncomeBackup, IncomeEntry
from app.models.order import Order
from app.models.spend import SpendEntry
from app.models.target import TargetContribution
from app.models.vehicle import FuelLog, OdometerReading, Vehicle
from app.schemas.common import round_money
from app.schemas.fuel import (
    UnlinkedPetrolSpendOut,
    round_1,
    round_2,
)
from app.schemas.income import IncomeOut
from app.schemas.order import (
    DayFuelMetrics,
    DayMetricsOut,
    DayTallySummary,
    DuplicateBackupItemOut,
    DuplicateNoticeOut,
    OrderOut,
)
from app.schemas.report import HourlyEarningSlotOut, OrderMixItemOut
from app.services.categories import build_category_lookup
from app.services.fuel import (
    ComputedSegment,
    _weighted_avg,
    compute_vehicle_fuel_analytics,
    get_or_create_primary_vehicle,
)


def _is_open_duty_entry(entry: IncomeEntry) -> bool:
    return (
        entry.duty_started_at is not None
        and entry.duty_ended_at is None
        and (entry.order_earnings + entry.incentive + entry.tips) <= Decimal("0.00")
        and entry.hours_worked <= Decimal("0.00")
    )


def _is_petrol_spend(
    spend: SpendEntry,
    by_id: dict[UUID, SpendCategoryModel],
    by_slug: dict[str, SpendCategoryModel],
) -> bool:
    cat = by_id.get(spend.category_id) if spend.category_id is not None else None
    if cat is None:
        cat = by_slug.get(spend.category)
    if cat is not None:
        return cat.system_key == "petrol" or cat.slug == "petrol"
    return spend.category == "petrol"


def get_unlinked_petrol_spends(
    db: Session,
    user_id: UUID,
) -> list[UnlinkedPetrolSpendOut]:
    """Return active Petrol spends that do not have an active linked FuelLog."""
    by_id, by_slug = build_category_lookup(db, user_id)
    linked_spend_ids = set(
        db.scalars(
            select(FuelLog.spend_entry_id).where(
                FuelLog.user_id == user_id,
                FuelLog.deleted_at.is_(None),
                FuelLog.spend_entry_id.is_not(None),
            )
        ).all()
    )
    spends = db.scalars(
        select(SpendEntry)
        .where(
            SpendEntry.user_id == user_id,
            SpendEntry.deleted_at.is_(None),
            SpendEntry.fuel_unlinked_dismissed.is_(False),
        )
        .order_by(SpendEntry.entry_date.desc(), SpendEntry.created_at.desc())
    ).all()

    out: list[UnlinkedPetrolSpendOut] = []
    for sp in spends:
        if sp.id in linked_spend_ids:
            continue
        if not _is_petrol_spend(sp, by_id, by_slug):
            continue
        cat = by_id.get(sp.category_id) if sp.category_id is not None else by_slug.get(sp.category)
        out.append(
            UnlinkedPetrolSpendOut(
                id=sp.id,
                entry_date=sp.entry_date,
                amount=sp.amount,
                category=sp.category,
                category_name=cat.name if cat is not None else "Petrol",
                note=sp.note,
                created_at=sp.created_at,
            )
        )
    return out


def compute_odometer_intervals_by_date(
    incomes: list[IncomeEntry],
    logs: list[FuelLog],
    readings: list[OdometerReading],
) -> dict[date, list[tuple[Decimal, Decimal]]]:
    """Build per-date odometer intervals [(start_km, end_km), ...] from duty entries + logs + readings."""
    intervals: dict[date, list[tuple[Decimal, Decimal]]] = {}
    paired_income_ids: set[UUID] = set()

    for inc in incomes:
        if (
            inc.odometer_start_km is not None
            and inc.odometer_end_km is not None
            and inc.odometer_end_km > inc.odometer_start_km
        ):
            intervals.setdefault(inc.entry_date, []).append(
                (inc.odometer_start_km, inc.odometer_end_km)
            )
            paired_income_ids.add(inc.id)

    # Chronological timeline from fuel logs + standalone odometer readings (skip redundant paired duty readings)
    events: list[tuple[date, Decimal, bool]] = []
    for log in logs:
        events.append((log.log_date, log.odometer_km, log.odometer_reset))
    for rd in readings:
        if rd.income_entry_id is not None and rd.income_entry_id in paired_income_ids:
            continue
        events.append((rd.reading_date, rd.odometer_km, False))

    if len(events) >= 2:
        events.sort(key=lambda x: (x[0], x[1]))
        prev_date, prev_odo, _ = events[0]
        for cur_date, cur_odo, is_reset in events[1:]:
            if is_reset or cur_odo <= prev_odo:
                prev_date, prev_odo = cur_date, cur_odo
                continue

            span = (cur_date - prev_date).days
            if span <= 0:
                if cur_date not in intervals:
                    intervals.setdefault(cur_date, []).append((prev_odo, cur_odo))
            else:
                per_day = (cur_odo - prev_odo) / Decimal(span)
                for offset in range(1, span + 1):
                    d = prev_date + timedelta(days=offset)
                    if d in intervals:
                        # Explicit duty start/end already defines this day's km interval
                        continue
                    seg_start = prev_odo + per_day * Decimal(offset - 1)
                    seg_end = prev_odo + per_day * Decimal(offset)
                    intervals.setdefault(d, []).append((seg_start, seg_end))

            prev_date, prev_odo = cur_date, cur_odo

    return intervals


def _allocate_fuel_for_intervals(
    day_intervals: list[tuple[Decimal, Decimal]],
    valid_segments: list[ComputedSegment],
    last_5_avg: Decimal | None,
    last_5_cost_per_km: Decimal | None,
) -> tuple[Decimal | None, Decimal | None, str]:
    """Allocate fuel litres & INR cost by odometer position across closed segments, then open-segment avg."""
    if not day_intervals:
        return None, None, "insufficient_data"
    if not valid_segments or last_5_avg is None or last_5_cost_per_km is None:
        return None, None, "insufficient_data"

    latest_chain = max(s.chain_index for s in valid_segments)
    chain_segments = [s for s in valid_segments if s.chain_index == latest_chain]
    if not chain_segments:
        chain_segments = valid_segments

    total_litres = Decimal("0")
    total_cost = Decimal("0")
    used_estimated = False

    for d_start, d_end in day_intervals:
        d_len = d_end - d_start
        if d_len <= Decimal("0"):
            continue
        covered = Decimal("0")
        for seg in chain_segments:
            if seg.distance_km <= Decimal("0") or seg.litres <= Decimal("0"):
                continue
            ov_start = max(d_start, seg.start_odometer_km)
            ov_end = min(d_end, seg.odometer_km)
            overlap = ov_end - ov_start
            if overlap > Decimal("0"):
                remaining_budget = d_len - covered
                if remaining_budget <= Decimal("0"):
                    break
                used_ov = min(overlap, remaining_budget)
                covered += used_ov
                total_litres += used_ov * (seg.litres / seg.distance_km)
                total_cost += used_ov * (seg.cost / seg.distance_km)

        open_km = d_len - covered
        if open_km > Decimal("0.001"):
            used_estimated = True
            total_litres += open_km / last_5_avg
            total_cost += open_km * last_5_cost_per_km

    confidence = "estimated" if used_estimated else "verified"
    return round_2(total_litres), round_money(total_cost), confidence


@dataclass
class PeriodMetrics:
    from_date: date
    to_date: date
    days: list[DayMetricsOut] = field(default_factory=list)
    earnings_total: Decimal = Decimal("0.00")
    order_earnings_total: Decimal = Decimal("0.00")
    incentive_total: Decimal = Decimal("0.00")
    tips_total: Decimal = Decimal("0.00")
    spend_total: Decimal = Decimal("0.00")
    net_profit: Decimal = Decimal("0.00")
    keep_percent: Decimal = Decimal("0.00")
    orders_count: int = 0
    hours_worked: Decimal = Decimal("0.00")
    petrol_bought: Decimal = Decimal("0.00")
    fuel_log_cost: Decimal = Decimal("0.00")
    fuel_log_litres: Decimal = Decimal("0.00")
    order_km: Decimal = Decimal("0.0")
    day_km: Decimal = Decimal("0.0")
    dead_km: Decimal = Decimal("0.0")
    productive_km_percent: Decimal | None = None
    pay_per_order_km: Decimal | None = None
    earnings_per_km: Decimal | None = None
    fuel_used_litres: Decimal | None = None
    fuel_used_cost: Decimal | None = None
    income_after_fuel: Decimal | None = None
    fuel_cost_per_km: Decimal | None = None
    average_mileage: Decimal | None = None
    fuel_confidence: str = "insufficient_data"
    calibration_status: str = "need_2_full_fills"
    km_coverage_days: int = 0
    total_logged_days: int = 0
    unlinked_petrol_count: int = 0
    unlinked_petrol_amount: Decimal = Decimal("0.00")
    hourly_slots: list[HourlyEarningSlotOut] = field(default_factory=list)
    best_time_slot: HourlyEarningSlotOut | None = None
    order_mix: list[OrderMixItemOut] = field(default_factory=list)
    order_mix_insight: str | None = None


def build_days_range(
    db: Session,
    user_id: UUID,
    from_date: date,
    to_date: date,
    *,
    vehicle: Vehicle | None = None,
    include_lists: bool = True,
) -> tuple[list[DayMetricsOut], Decimal | None]:
    """Compute canonical DayMetricsOut for every date in [from_date, to_date]."""
    veh = vehicle or get_or_create_primary_vehicle(db, user_id)
    logs, _, segments = compute_vehicle_fuel_analytics(db, user_id, veh)
    valid_segments = sorted(
        [s for s in segments if s.is_valid_for_average],
        key=lambda s: (s.log_date, s.odometer_km),
    )
    full_fills_count = sum(1 for log in logs if log.is_full_tank)
    calibration_status = "ready" if valid_segments else "need_2_full_fills"

    last_5 = valid_segments[-5:] if valid_segments else []
    last_5_dist = sum((s.distance_km for s in last_5), Decimal("0"))
    last_5_litres = sum((s.litres for s in last_5), Decimal("0"))
    last_5_cost = sum((s.cost for s in last_5), Decimal("0"))
    last_5_avg = (last_5_dist / last_5_litres) if last_5_litres > Decimal("0") else None
    last_5_cost_per_km = (last_5_cost / last_5_dist) if last_5_dist > Decimal("0") else None

    all_incomes_raw = list(
        db.scalars(
            select(IncomeEntry)
            .where(
                IncomeEntry.user_id == user_id,
                IncomeEntry.deleted_at.is_(None),
            )
            .order_by(IncomeEntry.entry_date.asc(), IncomeEntry.updated_at.desc(), IncomeEntry.created_at.desc())
        ).all()
    )
    # Enforce at most one canonical day entry per date (latest updated_at wins; never sum duplicates).
    canonical_by_date: dict[date, IncomeEntry] = {}
    for inc in all_incomes_raw:
        if inc.entry_date not in canonical_by_date:
            canonical_by_date[inc.entry_date] = inc
    all_incomes = list(canonical_by_date.values())

    unacked_backups_by_date: dict[date, list[DuplicateIncomeBackup]] = {}
    if include_lists:
        backup_rows = db.scalars(
            select(DuplicateIncomeBackup)
            .where(
                DuplicateIncomeBackup.user_id == user_id,
                DuplicateIncomeBackup.entry_date >= from_date,
                DuplicateIncomeBackup.entry_date <= to_date,
                DuplicateIncomeBackup.banner_acknowledged_at.is_(None),
            )
            .order_by(DuplicateIncomeBackup.original_updated_at.desc())
        ).all()
        for bk in backup_rows:
            unacked_backups_by_date.setdefault(bk.entry_date, []).append(bk)
    all_readings = list(
        db.scalars(
            select(OdometerReading)
            .where(
                OdometerReading.user_id == user_id,
                OdometerReading.vehicle_id == veh.id,
                OdometerReading.deleted_at.is_(None),
            )
            .order_by(OdometerReading.reading_date.asc(), OdometerReading.created_at.asc())
        ).all()
    )
    intervals_by_date = compute_odometer_intervals_by_date(all_incomes, logs, all_readings)

    range_orders = list(
        db.scalars(
            select(Order)
            .where(
                Order.user_id == user_id,
                Order.deleted_at.is_(None),
                Order.order_date >= from_date,
                Order.order_date <= to_date,
            )
            .order_by(Order.order_date.asc(), Order.ordered_at.asc())
        ).all()
    )
    range_spends = list(
        db.scalars(
            select(SpendEntry)
            .where(
                SpendEntry.user_id == user_id,
                SpendEntry.deleted_at.is_(None),
                SpendEntry.entry_date >= from_date,
                SpendEntry.entry_date <= to_date,
            )
            .order_by(SpendEntry.entry_date.asc(), SpendEntry.created_at.asc())
        ).all()
    )

    by_id, by_slug = build_category_lookup(db, user_id)

    # Compute period-wide average pay per order-km for quiet low-pay tagging (< 70%)
    km_orders_payout = sum(
        (o.payout for o in range_orders if (o.pickup_km + o.drop_km) > Decimal("0")),
        Decimal("0.00"),
    )
    km_orders_dist = sum(
        ((o.pickup_km + o.drop_km) for o in range_orders if (o.pickup_km + o.drop_km) > Decimal("0")),
        Decimal("0.0"),
    )
    avg_pay_per_km = (
        (km_orders_payout / km_orders_dist) if km_orders_dist > Decimal("0") else None
    )

    orders_by_date: dict[date, list[Order]] = {}
    for o in range_orders:
        orders_by_date.setdefault(o.order_date, []).append(o)

    incomes_by_date: dict[date, IncomeEntry] = {
        d: inc for d, inc in canonical_by_date.items() if from_date <= d <= to_date
    }

    spends_by_date: dict[date, list[SpendEntry]] = {}
    for sp in range_spends:
        spends_by_date.setdefault(sp.entry_date, []).append(sp)

    days_out: list[DayMetricsOut] = []
    cursor = from_date
    while cursor <= to_date:
        day_orders = orders_by_date.get(cursor, [])
        day_entry = incomes_by_date.get(cursor)
        day_incomes = [day_entry] if day_entry is not None else []
        day_spends = spends_by_date.get(cursor, [])
        day_intervals = intervals_by_date.get(cursor, [])

        is_open_duty = day_entry is not None and _is_open_duty_entry(day_entry)
        has_closed_day_entry = day_entry is not None and not is_open_duty

        orders_payout_sum = round_money(sum((o.payout for o in day_orders), Decimal("0.00")))
        orders_tip_sum = round_money(sum((o.tip for o in day_orders), Decimal("0.00")))
        orders_total_sum = round_money(orders_payout_sum + orders_tip_sum)
        orders_count_sum = sum(o.order_count for o in day_orders)
        order_km = round_1(sum((o.pickup_km + o.drop_km for o in day_orders), Decimal("0.0")))

        de_order_earnings = round_money(day_entry.order_earnings) if has_closed_day_entry else Decimal("0.00")
        de_incentive = round_money(day_entry.incentive) if has_closed_day_entry else Decimal("0.00")
        de_tips = round_money(day_entry.tips) if has_closed_day_entry else Decimal("0.00")
        de_total = round_money(de_order_earnings + de_incentive + de_tips)
        de_orders_count = day_entry.orders_count if has_closed_day_entry else 0
        de_hours = round_money(day_entry.hours_worked) if has_closed_day_entry else Decimal("0.00")

        if has_closed_day_entry:
            earnings = de_total
            earnings_source = "day_entry"
            orders_count = de_orders_count if de_orders_count > 0 else orders_count_sum
            hours_worked = de_hours
            duty_state = "closed"
        elif day_orders:
            earnings = orders_total_sum
            earnings_source = "orders"
            orders_count = orders_count_sum
            hours_worked = Decimal("0.00")
            duty_state = "in_progress" if is_open_duty else "not_started"
        else:
            earnings = Decimal("0.00")
            earnings_source = "none"
            orders_count = 0
            hours_worked = Decimal("0.00")
            duty_state = "in_progress" if is_open_duty else "not_started"

        spend_total = round_money(sum((s.amount for s in day_spends), Decimal("0.00")))
        petrol_bought = round_money(
            sum(
                (s.amount for s in day_spends if _is_petrol_spend(s, by_id, by_slug)),
                Decimal("0.00"),
            )
        )
        net_profit = round_money(earnings - spend_total)
        keep_percent = (
            round_money((net_profit / earnings) * Decimal("100"))
            if earnings > Decimal("0.00")
            else Decimal("0.00")
        )

        raw_day_km = sum((end - start for start, end in day_intervals), Decimal("0.0"))
        day_km: Decimal | None = round_1(raw_day_km) if raw_day_km > Decimal("0") else None

        warnings: list[str] = []
        if day_km is not None and day_km > WARN_DAY_KM:
            warnings.append(f"High day distance ({day_km} km) — check odometer readings.")

        if day_km is None or day_km <= Decimal("0.0"):
            dead_km = None
            productive_km_percent = None
            km_status = "no_km"
        elif order_km > day_km + ORDER_KM_CHECK_TOLERANCE:
            dead_km = Decimal("0.0")
            productive_km_percent = Decimal("100.00")
            km_status = "check"
            warnings.append(
                f"Order km ({order_km} km) exceeds day odometer km ({day_km} km)."
            )
        else:
            dead_km = max(Decimal("0.0"), round_1(day_km - order_km))
            productive_km_percent = (
                round_money((order_km / day_km) * Decimal("100"))
                if day_km > Decimal("0")
                else None
            )
            km_status = "ok"

        # Fuel allocation by odometer interval
        alloc_litres, alloc_cost, fuel_conf = _allocate_fuel_for_intervals(
            day_intervals,
            valid_segments,
            last_5_avg,
            last_5_cost_per_km,
        )
        day_mileage_km_l = (
            round_1(day_km / alloc_litres)
            if day_km is not None
            and day_km > Decimal("0")
            and alloc_litres is not None
            and alloc_litres > Decimal("0")
            else None
        )
        day_cost_per_km = (
            round_money(alloc_cost / day_km)
            if day_km is not None
            and day_km > Decimal("0")
            and alloc_cost is not None
            else None
        )

        # Tally calculation (strictly only when BOTH individual orders AND a day entry exist)
        earnings_diff = round_money(de_order_earnings - orders_payout_sum)
        tips_diff = round_money(de_tips - orders_tip_sum)
        count_diff = de_orders_count - orders_count_sum

        can_resolve_missing = False
        missing_payout = Decimal("0.00")
        missing_orders_count = 0
        tally_note: str | None = None
        action_label: str | None = None
        has_any_orders = len(day_orders) > 0

        if not has_closed_day_entry:
            if has_any_orders:
                tally_status = "open"
                badge_label = "Close day to tally"
                tally_note = "Close your day to compare with Zomato's total."
            else:
                tally_status = "no_data"
                badge_label = "No entries"
        elif not has_any_orders:
            # Rule 1: Only a day entry exists -> no tally, no Missing badge, no Add missing button.
            tally_status = "day_entry_only"
            badge_label = "Day entry"
            tally_note = "Using your day entry. Add orders to compare."
        elif earnings_diff < Decimal("-1.00") or count_diff < 0 or km_status == "check":
            tally_status = "check"
            badge_label = "Check"
            tally_note = "Orders total exceeds your day entry or order km exceeds day km."
        elif earnings_diff > Decimal("1.00") or count_diff > 0:
            tally_status = "missing"
            missing_payout = max(Decimal("0.00"), earnings_diff)
            missing_orders_count = max(0, count_diff)
            can_resolve_missing = missing_payout > Decimal("0.00")
            if missing_orders_count > 0:
                noun = "order" if missing_orders_count == 1 else "orders"
                badge_label = f"Missing ₹{missing_payout:.0f} ({missing_orders_count} {noun})"
                if can_resolve_missing:
                    action_label = f"Add the missing {missing_orders_count} {noun} (₹{missing_payout:.0f})"
                tally_note = "Your day entry is higher than logged orders."
            else:
                badge_label = f"Missing ₹{missing_payout:.0f}"
                if can_resolve_missing:
                    action_label = f"Add adjustment (₹{missing_payout:.0f})"
                tally_note = "Order counts match; day entry payout is higher."
        else:
            tally_status = "matched"
            badge_label = "Matched"
            tally_note = "Orders match your day entry."

        earnings_per_km = (
            round_money(earnings / day_km)
            if day_km is not None and day_km > Decimal("0") and earnings > Decimal("0")
            else None
        )
        pay_per_order_km = (
            round_money(orders_payout_sum / order_km)
            if order_km > Decimal("0") and orders_payout_sum > Decimal("0")
            else None
        )
        income_after_fuel = (
            round_money(earnings - alloc_cost)
            if day_km is not None
            and day_km > Decimal("0")
            and alloc_cost is not None
            else None
        )
        income_after_fuel_per_km = (
            round_money(income_after_fuel / day_km)
            if income_after_fuel is not None and day_km is not None and day_km > Decimal("0")
            else None
        )
        per_order = (
            round_money(earnings / Decimal(orders_count))
            if orders_count > 0 and earnings > Decimal("0")
            else None
        )
        per_hour = (
            round_money(earnings / hours_worked)
            if hours_worked > Decimal("0") and earnings > Decimal("0")
            else None
        )

        # Duty timestamps and odometer endpoints for the day
        odo_starts = [e.odometer_start_km for e in day_incomes if e.odometer_start_km is not None]
        odo_ends = [e.odometer_end_km for e in day_incomes if e.odometer_end_km is not None]
        started_ats = [e.duty_started_at for e in day_incomes if e.duty_started_at is not None]
        ended_ats = [e.duty_ended_at for e in day_incomes if e.duty_ended_at is not None]

        serialized_orders: list[OrderOut] = []
        if include_lists:
            for o in day_orders:
                okm = o.order_km
                ppk = round_money(o.payout / okm) if okm > Decimal("0") else None
                per_ord = (
                    round_money(o.payout / Decimal(o.order_count))
                    if o.order_count > 0
                    else round_money(o.payout)
                )
                low_pay = (
                    ppk is not None
                    and avg_pay_per_km is not None
                    and o.kind != "bulk"
                    and ppk < (Decimal("0.70") * avg_pay_per_km)
                )
                serialized_orders.append(
                    OrderOut(
                        id=o.id,
                        order_date=o.order_date,
                        ordered_at=o.ordered_at,
                        payout=o.payout,
                        tip=o.tip,
                        total=o.total,
                        pickup_km=o.pickup_km,
                        drop_km=o.drop_km,
                        order_km=okm,
                        order_count=o.order_count,
                        kind=o.kind,  # type: ignore[arg-type]
                        km_mode=o.km_mode,  # type: ignore[arg-type]
                        restaurant=o.restaurant,
                        note=o.note,
                        client_id=o.client_id,
                        per_order=per_ord,
                        pay_per_km=ppk,
                        is_low_pay=low_pay,
                        created_at=o.created_at,
                        updated_at=o.updated_at,
                    )
                )

        serialized_incomes = (
            [IncomeOut.model_validate(e) for e in day_incomes] if include_lists else []
        )

        dup_rows = unacked_backups_by_date.get(cursor, [])
        dup_notice: DuplicateNoticeOut | None = None
        if dup_rows:
            friendly = cursor.strftime("%-d %b")
            dup_notice = DuplicateNoticeOut(
                entry_date=cursor,
                removed_count=len(dup_rows),
                message=f"We found duplicate entries on {friendly} and kept the latest. Tap to review or restore.",
                items=[
                    DuplicateBackupItemOut(
                        backup_id=bk.backup_id,
                        order_earnings=bk.order_earnings,
                        incentive=bk.incentive,
                        tips=bk.tips,
                        total=round_money(bk.order_earnings + bk.incentive + bk.tips),
                        orders_count=bk.orders_count,
                        hours_worked=bk.hours_worked,
                        archived_at=bk.archived_at,
                    )
                    for bk in dup_rows
                ],
            )

        days_out.append(
            DayMetricsOut(
                date=cursor,
                earnings=earnings,
                earnings_source=earnings_source,  # type: ignore[arg-type]
                spend=spend_total,
                net_profit=net_profit,
                keep_percent=keep_percent,
                orders_count=orders_count,
                hours_worked=hours_worked,
                per_order=per_order,
                per_hour=per_hour,
                order_km=order_km,
                day_km=day_km,
                dead_km=dead_km,
                productive_km_percent=productive_km_percent,
                earnings_per_km=earnings_per_km,
                pay_per_order_km=pay_per_order_km,
                income_after_fuel=income_after_fuel,
                income_after_fuel_per_km=income_after_fuel_per_km,
                duty_state=duty_state,  # type: ignore[arg-type]
                odometer_start_km=odo_starts[0] if odo_starts else None,
                odometer_end_km=odo_ends[-1] if odo_ends else None,
                duty_started_at=started_ats[0] if started_ats else None,
                duty_ended_at=ended_ats[-1] if ended_ats else None,
                day_entry_id=day_entry.id if day_entry is not None else None,
                day_entry_client_id=day_entry.client_id if day_entry is not None else None,
                duplicate_notice=dup_notice,
                tally=DayTallySummary(
                    status=tally_status,  # type: ignore[arg-type]
                    badge_label=badge_label,
                    tally_note=tally_note,
                    action_label=action_label,
                    earnings_diff=earnings_diff,
                    tips_diff=tips_diff,
                    count_diff=count_diff,
                    km_status=km_status,  # type: ignore[arg-type]
                    can_resolve_missing=can_resolve_missing,
                    missing_payout=missing_payout,
                    missing_orders_count=missing_orders_count,
                    orders_payout_sum=orders_payout_sum,
                    orders_tip_sum=orders_tip_sum,
                    orders_count_sum=orders_count_sum,
                    day_entry_order_earnings=de_order_earnings,
                    day_entry_incentive=de_incentive,
                    day_entry_tips=de_tips,
                    day_entry_orders_count=de_orders_count,
                ),
                fuel=DayFuelMetrics(
                    litres=alloc_litres,
                    fuel_used_cost=alloc_cost,
                    petrol_bought=petrol_bought,
                    day_mileage_km_l=day_mileage_km_l,
                    cost_per_km=day_cost_per_km,
                    confidence=fuel_conf,  # type: ignore[arg-type]
                    calibration_status=calibration_status,  # type: ignore[arg-type]
                    full_fills_count=full_fills_count,
                ),
                warnings=warnings,
                orders=serialized_orders,
                day_entries=serialized_incomes,
            )
        )
        cursor += timedelta(days=1)

    return days_out, avg_pay_per_km


def _format_hour_slot_label(hour: int) -> str:
    def _fmt(h: int) -> str:
        h24 = h % 24
        ampm = "AM" if h24 < 12 else "PM"
        h12 = h24 % 12 or 12
        return f"{h12} {ampm}"

    return f"{_fmt(hour)} – {_fmt(hour + 1)}"


def build_period_metrics(
    db: Session,
    user_id: UUID,
    from_date: date | None,
    to_date: date | None,
    *,
    vehicle: Vehicle | None = None,
) -> PeriodMetrics:
    """Single-source-of-truth period aggregation across earnings, orders, spends, km, and fuel."""
    veh = vehicle or get_or_create_primary_vehicle(db, user_id)
    logs, _, segments = compute_vehicle_fuel_analytics(db, user_id, veh)
    valid_segments = sorted(
        [s for s in segments if s.is_valid_for_average],
        key=lambda s: (s.log_date, s.odometer_km),
    )
    calibration_status = "ready" if valid_segments else "need_2_full_fills"

    # Determine effective date bounds if "all" was requested
    if from_date is None or to_date is None:
        all_dates: list[date] = [log.log_date for log in logs]
        all_dates.extend(
            db.scalars(
                select(IncomeEntry.entry_date).where(
                    IncomeEntry.user_id == user_id, IncomeEntry.deleted_at.is_(None)
                )
            ).all()
        )
        all_dates.extend(
            db.scalars(
                select(SpendEntry.entry_date).where(
                    SpendEntry.user_id == user_id, SpendEntry.deleted_at.is_(None)
                )
            ).all()
        )
        all_dates.extend(
            db.scalars(
                select(Order.order_date).where(
                    Order.user_id == user_id, Order.deleted_at.is_(None)
                )
            ).all()
        )
        all_dates.extend(
            db.scalars(
                select(OdometerReading.reading_date).where(
                    OdometerReading.user_id == user_id, OdometerReading.deleted_at.is_(None)
                )
            ).all()
        )
        today = today_ist()
        eff_from = from_date or (min(all_dates) if all_dates else today)
        eff_to = to_date or (max(all_dates + [today]) if all_dates else today)
    else:
        eff_from = from_date
        eff_to = to_date

    days, _ = build_days_range(db, user_id, eff_from, eff_to, vehicle=veh, include_lists=True)

    earnings_total = round_money(sum((d.earnings for d in days), Decimal("0.00")))
    spend_total = round_money(sum((d.spend for d in days), Decimal("0.00")))
    net_profit = round_money(earnings_total - spend_total)
    keep_percent = (
        round_money((net_profit / earnings_total) * Decimal("100"))
        if earnings_total > Decimal("0.00")
        else Decimal("0.00")
    )
    orders_count = sum(d.orders_count for d in days)
    hours_worked = round_money(sum((d.hours_worked for d in days), Decimal("0.00")))
    petrol_bought = round_money(sum((d.fuel.petrol_bought for d in days), Decimal("0.00")))

    # Split breakdown from closed day entries + unclosed orders (payout -> order_earnings, tip -> tips)
    order_earnings_total = Decimal("0.00")
    incentive_total = Decimal("0.00")
    tips_total = Decimal("0.00")
    for d in days:
        if d.earnings_source == "day_entry":
            order_earnings_total += d.tally.day_entry_order_earnings
            incentive_total += d.tally.day_entry_incentive
            tips_total += d.tally.day_entry_tips
        elif d.earnings_source == "orders":
            order_earnings_total += d.tally.orders_payout_sum
            tips_total += d.tally.orders_tip_sum
    order_earnings_total = round_money(order_earnings_total)
    incentive_total = round_money(incentive_total)
    tips_total = round_money(tips_total)

    # Fuel logs in period
    period_logs = [log for log in logs if eff_from <= log.log_date <= eff_to]
    fuel_log_litres = round_2(sum((x.litres for x in period_logs), Decimal("0.00")))
    fuel_log_cost = round_money(sum((x.amount for x in period_logs), Decimal("0.00")))

    # Coverage: count active/logged days and days that have km data
    logged_days = [
        d
        for d in days
        if d.earnings > Decimal("0.00")
        or d.spend > Decimal("0.00")
        or (d.day_km is not None and d.day_km > Decimal("0"))
    ]
    km_days = [d for d in days if d.day_km is not None and d.day_km > Decimal("0")]

    day_km = round_1(sum((d.day_km for d in km_days if d.day_km is not None), Decimal("0.0")))
    order_km = round_1(sum((d.order_km for d in days), Decimal("0.0")))
    dead_km = (
        max(Decimal("0.0"), round_1(day_km - sum((d.order_km for d in km_days), Decimal("0.0"))))
        if day_km > Decimal("0")
        else Decimal("0.0")
    )
    km_days_order_km = round_1(sum((d.order_km for d in km_days), Decimal("0.0")))
    productive_km_percent = (
        round_money((km_days_order_km / day_km) * Decimal("100"))
        if day_km > Decimal("0")
        else None
    )

    # Earnings per km ONLY over days with km data! Never mix unmeasured days' earnings!
    km_days_earnings = round_money(sum((d.earnings for d in km_days), Decimal("0.00")))
    earnings_per_km = (
        round_money(km_days_earnings / day_km)
        if day_km > Decimal("0") and km_days_earnings > Decimal("0.00")
        else None
    )

    all_orders = [o for d in days for o in d.orders if o.kind != "bulk"]
    order_km_payout = sum(
        (o.payout for o in all_orders if o.order_km > Decimal("0")),
        Decimal("0.00"),
    )
    order_km_dist = sum(
        (o.order_km for o in all_orders if o.order_km > Decimal("0")),
        Decimal("0.0"),
    )
    pay_per_order_km = (
        round_money(order_km_payout / order_km_dist)
        if order_km_dist > Decimal("0") and order_km_payout > Decimal("0")
        else None
    )

    # Fuel used & income after fuel ONLY when valid full-tank calibration AND km data exist
    period_segments = [s for s in valid_segments if eff_from <= s.log_date <= eff_to]
    period_avg_mileage = _weighted_avg(period_segments)
    lifetime_avg = _weighted_avg(valid_segments)

    if valid_segments and km_days:
        km_fuel_litres = round_2(
            sum(
                (d.fuel.litres for d in km_days if d.fuel.litres is not None),
                Decimal("0.00"),
            )
        )
        km_fuel_cost = round_money(
            sum(
                (d.fuel.fuel_used_cost for d in km_days if d.fuel.fuel_used_cost is not None),
                Decimal("0.00"),
            )
        )
        fuel_used_litres: Decimal | None = km_fuel_litres
        fuel_used_cost: Decimal | None = km_fuel_cost
        income_after_fuel: Decimal | None = round_money(km_days_earnings - km_fuel_cost)
        fuel_confidence = (
            "estimated"
            if any(d.fuel.confidence == "estimated" for d in km_days)
            else "verified"
        )
    else:
        fuel_used_litres = None
        fuel_used_cost = None
        income_after_fuel = None
        fuel_confidence = "insufficient_data"

    # Weighted cost per km strictly from valid segments (or day fuel allocation)
    if day_km > Decimal("0") and fuel_used_cost is not None and fuel_used_cost > Decimal("0"):
        fuel_cost_per_km: Decimal | None = round_money(fuel_used_cost / day_km)
    elif period_segments:
        seg_d = sum((s.distance_km for s in period_segments), Decimal("0"))
        seg_c = sum((s.cost for s in period_segments), Decimal("0"))
        fuel_cost_per_km = round_money(seg_c / seg_d) if seg_d > Decimal("0") else None
    elif valid_segments:
        seg_d = sum((s.distance_km for s in valid_segments[-5:]), Decimal("0"))
        seg_c = sum((s.cost for s in valid_segments[-5:]), Decimal("0"))
        fuel_cost_per_km = round_money(seg_c / seg_d) if seg_d > Decimal("0") else None
    else:
        fuel_cost_per_km = None

    unlinked = get_unlinked_petrol_spends(db, user_id)
    unlinked_in_period = [u for u in unlinked if eff_from <= u.entry_date <= eff_to]

    # Hourly earning slots from logged orders
    slot_map: dict[int, tuple[Decimal, int]] = {}
    for o in all_orders:
        ist_dt = o.ordered_at.astimezone(IST_TZ)
        hr = ist_dt.hour
        prev_amt, prev_cnt = slot_map.get(hr, (Decimal("0.00"), 0))
        slot_map[hr] = (round_money(prev_amt + o.payout + o.tip), prev_cnt + o.order_count)

    hourly_slots = [
        HourlyEarningSlotOut(
            hour=hr,
            label=_format_hour_slot_label(hr),
            earnings=vals[0],
            orders_count=vals[1],
        )
        for hr, vals in sorted(slot_map.items(), key=lambda x: x[0])
    ]
    best_time_slot = (
        max(hourly_slots, key=lambda x: x.earnings) if hourly_slots else None
    )

    # Multi-order mix (Single=1, Double=2, Triple=3)
    mix_labels = {1: "Single", 2: "Double", 3: "Triple"}
    trip_orders = [o for o in all_orders if o.order_count in mix_labels]
    total_trips = len(trip_orders)
    order_mix: list[OrderMixItemOut] = []
    mix_by_cnt: dict[int, OrderMixItemOut] = {}
    if total_trips > 0:
        for cnt, label in mix_labels.items():
            grp = [o for o in trip_orders if o.order_count == cnt]
            if not grp:
                continue
            trips_cnt = len(grp)
            ord_cnt = sum(o.order_count for o in grp)
            grp_payout = round_money(sum((o.payout for o in grp), Decimal("0.00")))
            grp_km_payout = sum(
                (o.payout for o in grp if o.order_km > Decimal("0")),
                Decimal("0.00"),
            )
            grp_km_dist = sum(
                (o.order_km for o in grp if o.order_km > Decimal("0")),
                Decimal("0.0"),
            )
            item = OrderMixItemOut(
                order_count=cnt,
                label=label,
                trips_count=trips_cnt,
                orders_count=ord_cnt,
                share_percent=round_money((Decimal(trips_cnt) / Decimal(total_trips)) * Decimal("100")),
                total_payout=grp_payout,
                avg_payout_per_trip=round_money(grp_payout / Decimal(trips_cnt)),
                avg_payout_per_order=round_money(grp_payout / Decimal(ord_cnt)),
                avg_pay_per_km=(
                    round_money(grp_km_payout / grp_km_dist) if grp_km_dist > Decimal("0") else None
                ),
            )
            order_mix.append(item)
            mix_by_cnt[cnt] = item

    order_mix_insight: str | None = None
    if 1 in mix_by_cnt and 2 in mix_by_cnt:
        s_avg = int(round_money(mix_by_cnt[1].avg_payout_per_order))
        d_avg = int(round_money(mix_by_cnt[2].avg_payout_per_order))
        if d_avg == s_avg:
            order_mix_insight = f"Single and double orders both average ₹{s_avg} per order"
        else:
            order_mix_insight = f"Double orders pay ₹{d_avg} per order versus ₹{s_avg} for singles"
    elif 1 in mix_by_cnt and 3 in mix_by_cnt:
        s_avg = int(round_money(mix_by_cnt[1].avg_payout_per_order))
        t_avg = int(round_money(mix_by_cnt[3].avg_payout_per_order))
        order_mix_insight = f"Triple orders pay ₹{t_avg} per order versus ₹{s_avg} for singles"

    return PeriodMetrics(
        from_date=eff_from,
        to_date=eff_to,
        days=days,
        earnings_total=earnings_total,
        order_earnings_total=order_earnings_total,
        incentive_total=incentive_total,
        tips_total=tips_total,
        spend_total=spend_total,
        net_profit=net_profit,
        keep_percent=keep_percent,
        orders_count=orders_count,
        hours_worked=hours_worked,
        petrol_bought=petrol_bought,
        fuel_log_cost=fuel_log_cost,
        fuel_log_litres=fuel_log_litres,
        order_km=order_km,
        day_km=day_km,
        dead_km=dead_km,
        productive_km_percent=productive_km_percent,
        pay_per_order_km=pay_per_order_km,
        earnings_per_km=earnings_per_km,
        fuel_used_litres=fuel_used_litres,
        fuel_used_cost=fuel_used_cost,
        income_after_fuel=income_after_fuel,
        fuel_cost_per_km=fuel_cost_per_km,
        average_mileage=period_avg_mileage or lifetime_avg,
        fuel_confidence=fuel_confidence,
        calibration_status=calibration_status,
        km_coverage_days=len(km_days),
        total_logged_days=len(logged_days),
        unlinked_petrol_count=len(unlinked_in_period),
        unlinked_petrol_amount=round_money(
            sum((u.amount for u in unlinked_in_period), Decimal("0.00"))
        ),
        hourly_slots=hourly_slots,
        best_time_slot=best_time_slot,
        order_mix=order_mix,
        order_mix_insight=order_mix_insight,
    )


def get_rolling_saved_total(
    db: Session,
    user_id: UUID,
    from_date: date,
    to_date: date,
) -> Decimal:
    raw = db.scalar(
        select(func.coalesce(func.sum(TargetContribution.amount), 0)).where(
            TargetContribution.user_id == user_id,
            TargetContribution.deleted_at.is_(None),
            TargetContribution.contribution_date >= from_date,
            TargetContribution.contribution_date <= to_date,
        )
    )
    return round_money(Decimal(raw or 0))
