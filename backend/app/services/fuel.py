from __future__ import annotations

import calendar
from dataclasses import dataclass, field
from datetime import date, timedelta
from decimal import Decimal
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.constants import (
    MAX_VALID_MILEAGE_KM_L,
    MIN_SEGMENT_DISTANCE_KM,
    MIN_VALID_MILEAGE_KM_L,
    today_ist,
)
from app.core.errors import AppError
from app.models.category import SpendCategoryModel
from app.models.income import IncomeEntry
from app.models.vehicle import FuelLog, OdometerReading, Vehicle
from app.schemas.common import round_money
from app.schemas.fuel import (
    FuelEstimateOut,
    FuelInsightOut,
    FuelLogOut,
    FuelMileagePoint,
    FuelMileageSeriesOut,
    FuelPeriod,
    FuelSummaryOut,
    round_1,
    round_2,
)
from app.services.categories import resolve_spend_category


@dataclass
class ComputedSegment:
    end_log_id: UUID
    log_date: date
    odometer_km: Decimal
    distance_km: Decimal
    litres: Decimal
    cost: Decimal
    mileage_km_per_l: Decimal
    cost_per_km: Decimal | None
    is_suspicious: bool
    confirmed: bool
    warnings: list[str] = field(default_factory=list)

    @property
    def is_valid_for_average(self) -> bool:
        return (not self.is_suspicious) or self.confirmed


@dataclass
class ComputedLogMeta:
    mileage_km_per_l: Decimal | None = None
    cost_per_km: Decimal | None = None
    distance_since_last_fill_km: Decimal | None = None
    segment_distance_km: Decimal | None = None
    segment_litres: Decimal | None = None
    is_suspicious: bool = False
    warnings: list[str] = field(default_factory=list)


def get_or_create_primary_vehicle(db: Session, user_id: UUID) -> Vehicle:
    """Return user's active primary vehicle, auto-creating 'My bike' if missing."""
    vehicle = db.scalar(
        select(Vehicle)
        .where(Vehicle.user_id == user_id, Vehicle.archived_at.is_(None))
        .order_by(Vehicle.created_at.asc())
    )
    if vehicle is not None:
        return vehicle
    vehicle = Vehicle(user_id=user_id, name="My bike", fuel_type="petrol")
    db.add(vehicle)
    db.flush()
    return vehicle


def resolve_user_vehicle(
    db: Session,
    user_id: UUID,
    vehicle_id: UUID | None = None,
) -> Vehicle:
    """Return specified active user vehicle (404 if missing/unowned) or primary vehicle."""
    if vehicle_id is None:
        return get_or_create_primary_vehicle(db, user_id)
    vehicle = db.scalar(
        select(Vehicle).where(
            Vehicle.id == vehicle_id,
            Vehicle.user_id == user_id,
            Vehicle.archived_at.is_(None),
        )
    )
    if vehicle is None:
        raise AppError(
            status_code=404,
            detail="Vehicle not found",
            code="not_found",
        )
    return vehicle


def resolve_petrol_category(db: Session, user_id: UUID) -> SpendCategoryModel:
    """Find user's active category mapped to petrol system_key (fallback to slug 'petrol')."""
    row = db.scalar(
        select(SpendCategoryModel).where(
            SpendCategoryModel.user_id == user_id,
            SpendCategoryModel.system_key == "petrol",
            SpendCategoryModel.is_active.is_(True),
            SpendCategoryModel.archived_at.is_(None),
        )
    )
    if row is not None:
        return row
    return resolve_spend_category(db, user_id, slug="petrol")


def validate_fuel_odometer_sequence(
    db: Session,
    user_id: UUID,
    vehicle_id: UUID,
    log_date: date,
    odometer_km: Decimal,
    odometer_reset: bool,
    *,
    exclude_log_id: UUID | None = None,
) -> None:
    """Validate odometer progression against existing vehicle logs unless reset is flagged."""
    if odometer_reset:
        return

    filters = [
        FuelLog.user_id == user_id,
        FuelLog.vehicle_id == vehicle_id,
        FuelLog.deleted_at.is_(None),
    ]
    if exclude_log_id is not None:
        filters.append(FuelLog.id != exclude_log_id)

    logs = list(
        db.scalars(
            select(FuelLog)
            .where(*filters)
            .order_by(FuelLog.log_date.asc(), FuelLog.created_at.asc())
        ).all()
    )
    if not logs:
        return

    # Find latest chain (split on odometer_reset=True)
    current_chain: list[FuelLog] = []
    for item in logs:
        if item.odometer_reset:
            current_chain = [item]
        else:
            current_chain.append(item)

    if not current_chain:
        return

    same_or_before = [x for x in current_chain if x.log_date <= log_date]
    if same_or_before:
        max_prior_odo = max(x.odometer_km for x in same_or_before)
        if odometer_km <= max_prior_odo:
            raise AppError(
                status_code=422,
                detail=(
                    f"Odometer ({odometer_km} km) must be greater than previous reading "
                    f"({max_prior_odo} km), or mark Odometer Reset."
                ),
                code="validation_error",
            )


def _split_into_odometer_chains(logs: list[FuelLog]) -> list[list[FuelLog]]:
    """Split chronological logs into odometer chains whenever odometer_reset=True, sorting each chain by odometer."""
    if not logs:
        return []
    chronological = sorted(logs, key=lambda x: (x.log_date, x.created_at, str(x.id)))
    raw_chains: list[list[FuelLog]] = []
    cur: list[FuelLog] = []
    for item in chronological:
        if item.odometer_reset and cur:
            raw_chains.append(cur)
            cur = [item]
        else:
            cur.append(item)
    if cur:
        raw_chains.append(cur)

    return [
        sorted(chain, key=lambda x: (x.odometer_km, x.log_date, x.created_at, str(x.id)))
        for chain in raw_chains
    ]


def compute_vehicle_fuel_analytics(
    db: Session,
    user_id: UUID,
    vehicle: Vehicle,
) -> tuple[list[FuelLog], dict[UUID, ComputedLogMeta], list[ComputedSegment]]:
    """Compute segment mileage, suspicious flags, and distance deltas for all active logs on a vehicle."""
    logs = list(
        db.scalars(
            select(FuelLog).where(
                FuelLog.user_id == user_id,
                FuelLog.vehicle_id == vehicle.id,
                FuelLog.deleted_at.is_(None),
            )
        ).all()
    )
    if not logs:
        return [], {}, []

    meta_by_id: dict[UUID, ComputedLogMeta] = {log.id: ComputedLogMeta() for log in logs}
    segments: list[ComputedSegment] = []

    chains = _split_into_odometer_chains(logs)
    for chain in chains:
        first_full_seen = False
        anchor: FuelLog | None = None
        pending_litres = Decimal("0.00")
        pending_cost = Decimal("0.00")
        prev_log: FuelLog | None = None
        prev_price: Decimal | None = None

        # Detect date order vs odometer order discrepancy in the chain
        for i in range(1, len(chain)):
            if chain[i].log_date < chain[i - 1].log_date:
                meta_by_id[chain[i].id].warnings.append(
                    "Backdated fill: odometer order differs from date order."
                )

        for log in chain:
            meta = meta_by_id[log.id]
            if prev_log is not None:
                delta_km = round_1(log.odometer_km - prev_log.odometer_km)
                meta.distance_since_last_fill_km = delta_km
                if delta_km < MIN_SEGMENT_DISTANCE_KM:
                    meta.warnings.append(
                        f"Very small distance ({delta_km} km) since last fill."
                    )
            if prev_price is not None and abs(log.price_per_litre - prev_price) >= Decimal("3.00"):
                diff = round_money(log.price_per_litre - prev_price)
                sign = "+" if diff > 0 else "-"
                meta.warnings.append(
                    f"Petrol rate changed by {sign}₹{abs(diff):.0f}/L vs previous fill."
                )
            prev_price = log.price_per_litre
            prev_log = log

            if not log.is_full_tank:
                if first_full_seen:
                    pending_litres = round_2(pending_litres + log.litres)
                    pending_cost = round_money(pending_cost + log.amount)
                continue

            if not first_full_seen:
                first_full_seen = True
                anchor = log
                pending_litres = Decimal("0.00")
                pending_cost = Decimal("0.00")
                continue

            assert anchor is not None
            seg_dist = round_1(log.odometer_km - anchor.odometer_km)
            seg_litres = round_2(pending_litres + log.litres)
            seg_cost = round_money(pending_cost + log.amount)

            if seg_litres > Decimal("0.00") and seg_dist > Decimal("0.0"):
                mileage = round_1(seg_dist / seg_litres)
                cost_per_km = round_money(seg_cost / seg_dist)
                warnings = list(meta.warnings)
                suspicious = False

                if seg_dist < MIN_SEGMENT_DISTANCE_KM:
                    suspicious = True
                    msg = "Distance under 5 km between full fills — mileage unreliable."
                    if msg not in warnings:
                        warnings.append(msg)

                if mileage < MIN_VALID_MILEAGE_KM_L or mileage > MAX_VALID_MILEAGE_KM_L:
                    suspicious = True
                    warnings.append(
                        f"Unusual mileage ({mileage} km/l). Confirm if correct or fix entry."
                    )

                seg = ComputedSegment(
                    end_log_id=log.id,
                    log_date=log.log_date,
                    odometer_km=log.odometer_km,
                    distance_km=seg_dist,
                    litres=seg_litres,
                    cost=seg_cost,
                    mileage_km_per_l=mileage,
                    cost_per_km=cost_per_km,
                    is_suspicious=suspicious,
                    confirmed=log.mileage_confirmed,
                    warnings=warnings,
                )
                segments.append(seg)
            elif seg_dist <= Decimal("0.0"):
                meta.is_suspicious = True
                meta.warnings.append("Zero distance between full fills.")

            anchor = log
            pending_litres = Decimal("0.00")
            pending_cost = Decimal("0.00")

    # Second pass: check 2.5 * tank_capacity * baseline_avg_mileage (probable missed fill)
    if vehicle.tank_capacity_l is not None and segments:
        plausible = [s for s in segments if not s.is_suspicious]
        if plausible:
            tot_d = sum((s.distance_km for s in plausible), Decimal("0.0"))
            tot_l = sum((s.litres for s in plausible), Decimal("0.00"))
            if tot_l > Decimal("0.00"):
                baseline_avg = tot_d / tot_l
                max_expected_dist = Decimal("2.5") * vehicle.tank_capacity_l * baseline_avg
                for seg in segments:
                    if seg.distance_km > max_expected_dist:
                        seg.is_suspicious = True
                        seg.warnings.append(
                            f"Long gap ({seg.distance_km} km) — did you skip logging a fill?"
                        )

    # Populate ComputedLogMeta on segment-ending logs
    for seg in segments:
        meta = meta_by_id[seg.end_log_id]
        meta.mileage_km_per_l = seg.mileage_km_per_l
        meta.cost_per_km = seg.cost_per_km
        meta.segment_distance_km = seg.distance_km
        meta.segment_litres = seg.litres
        meta.is_suspicious = seg.is_suspicious and (not seg.confirmed)
        meta.warnings = seg.warnings

    return logs, meta_by_id, segments


def fuel_log_to_out(log: FuelLog, meta: ComputedLogMeta | None = None) -> FuelLogOut:
    """Serialize FuelLog + computed segment metadata."""
    m = meta or ComputedLogMeta()
    return FuelLogOut(
        id=log.id,
        vehicle_id=log.vehicle_id,
        log_date=log.log_date,
        odometer_km=log.odometer_km,
        litres=log.litres,
        price_per_litre=log.price_per_litre,
        amount=log.amount,
        is_full_tank=log.is_full_tank,
        odometer_reset=log.odometer_reset,
        mileage_confirmed=log.mileage_confirmed,
        spend_entry_id=log.spend_entry_id,
        note=log.note,
        pump=log.pump,
        client_id=log.client_id,
        created_at=log.created_at,
        updated_at=log.updated_at,
        mileage_km_per_l=m.mileage_km_per_l,
        cost_per_km=m.cost_per_km,
        distance_since_last_fill_km=m.distance_since_last_fill_km,
        segment_distance_km=m.segment_distance_km,
        segment_litres=m.segment_litres,
        is_suspicious=m.is_suspicious,
        warnings=list(m.warnings),
    )


def resolve_fuel_period_bounds(
    period: FuelPeriod,
    ref_date: date,
    *,
    custom_from: date | None = None,
    custom_to: date | None = None,
) -> tuple[date | None, date | None]:
    if custom_from is not None and custom_to is not None:
        return custom_from, custom_to
    if period == "all":
        return None, None
    if period == "week":
        start = ref_date - timedelta(days=ref_date.weekday())
        return start, start + timedelta(days=6)
    start = date(ref_date.year, ref_date.month, 1)
    last_day = calendar.monthrange(ref_date.year, ref_date.month)[1]
    return start, date(ref_date.year, ref_date.month, last_day)


def compute_daily_km_map(
    db: Session,
    user_id: UUID,
    vehicle_id: UUID,
    from_date: date | None,
    to_date: date | None,
) -> dict[date, Decimal]:
    """Derive km ridden per calendar day from fuel logs + standalone odometer readings (spreading multi-day deltas evenly)."""
    logs = db.scalars(
        select(FuelLog).where(
            FuelLog.user_id == user_id,
            FuelLog.vehicle_id == vehicle_id,
            FuelLog.deleted_at.is_(None),
        )
    ).all()
    readings = db.scalars(
        select(OdometerReading).where(
            OdometerReading.user_id == user_id,
            OdometerReading.vehicle_id == vehicle_id,
            OdometerReading.deleted_at.is_(None),
        )
    ).all()

    events: list[tuple[date, Decimal, bool]] = []
    for log in logs:
        events.append((log.log_date, log.odometer_km, log.odometer_reset))
    for rd in readings:
        events.append((rd.reading_date, rd.odometer_km, False))
    if len(events) < 2:
        return {}

    events.sort(key=lambda x: (x[0], x[1]))
    # Collapse multiple points on same date (keep earliest->latest inside same day + carry chain)
    daily_km: dict[date, Decimal] = {}
    prev_date, prev_odo, _ = events[0]
    for cur_date, cur_odo, is_reset in events[1:]:
        if is_reset or cur_odo < prev_odo:
            prev_date, prev_odo = cur_date, cur_odo
            continue
        delta_km = cur_odo - prev_odo
        if delta_km <= Decimal("0.0"):
            prev_date, prev_odo = cur_date, cur_odo
            continue
        days_span = (cur_date - prev_date).days
        if days_span <= 0:
            daily_km[cur_date] = round_1(daily_km.get(cur_date, Decimal("0.0")) + delta_km)
        else:
            per_day = delta_km / Decimal(days_span)
            for offset in range(1, days_span + 1):
                d = prev_date + timedelta(days=offset)
                daily_km[d] = daily_km.get(d, Decimal("0.0")) + per_day
        prev_date, prev_odo = cur_date, cur_odo

    filtered: dict[date, Decimal] = {}
    for d, val in daily_km.items():
        if from_date is not None and d < from_date:
            continue
        if to_date is not None and d > to_date:
            continue
        filtered[d] = round_1(val)
    return filtered


def _weighted_avg(segments: list[ComputedSegment]) -> Decimal | None:
    tot_d = sum((s.distance_km for s in segments), Decimal("0.0"))
    tot_l = sum((s.litres for s in segments), Decimal("0.00"))
    if tot_l <= Decimal("0.00") or tot_d <= Decimal("0.0"):
        return None
    return round_1(tot_d / tot_l)


def build_fuel_summary(
    db: Session,
    user_id: UUID,
    period: FuelPeriod,
    ref_date: date,
    *,
    vehicle_id: UUID | None = None,
    custom_from: date | None = None,
    custom_to: date | None = None,
) -> FuelSummaryOut:
    """Compute weighted mileage averages, period totals, earnings/km, and fuel insights."""
    vehicle = resolve_user_vehicle(db, user_id, vehicle_id)
    logs, meta_by_id, segments = compute_vehicle_fuel_analytics(db, user_id, vehicle)
    from_date, to_date = resolve_fuel_period_bounds(
        period,
        ref_date,
        custom_from=custom_from,
        custom_to=custom_to,
    )

    valid_segments = [s for s in segments if s.is_valid_for_average]
    lifetime_avg = _weighted_avg(valid_segments)

    # Order valid segments chronologically by date then odometer for last-5 and last-fill checks
    valid_ordered = sorted(valid_segments, key=lambda s: (s.log_date, s.odometer_km))
    last_5_avg = _weighted_avg(valid_ordered[-5:]) if valid_ordered else None
    best_mileage = max((s.mileage_km_per_l for s in valid_ordered), default=None)
    worst_mileage = min((s.mileage_km_per_l for s in valid_ordered), default=None)
    last_fill_seg = valid_ordered[-1] if valid_ordered else None
    last_fill_mileage = last_fill_seg.mileage_km_per_l if last_fill_seg else None
    last_fill_vs_avg = (
        round_1(last_fill_mileage - lifetime_avg)
        if last_fill_mileage is not None and lifetime_avg is not None
        else None
    )

    chronological_logs = sorted(logs, key=lambda x: (x.log_date, x.odometer_km, x.created_at))
    latest_log = chronological_logs[-1] if chronological_logs else None
    last_rate = latest_log.price_per_litre if latest_log else None
    last_full = latest_log.is_full_tank if latest_log else None
    last_odo_from_logs = latest_log.odometer_km if latest_log else None

    latest_reading = db.scalar(
        select(OdometerReading)
        .where(
            OdometerReading.user_id == user_id,
            OdometerReading.vehicle_id == vehicle.id,
            OdometerReading.deleted_at.is_(None),
        )
        .order_by(OdometerReading.reading_date.desc(), OdometerReading.odometer_km.desc())
    )
    known_odos = [
        x for x in (last_odo_from_logs, latest_reading.odometer_km if latest_reading else None)
        if x is not None
    ]
    latest_odo = max(known_odos) if known_odos else vehicle.initial_odometer_km

    km_since_last_fill: Decimal | None = None
    if last_odo_from_logs is not None and latest_odo is not None and latest_odo >= last_odo_from_logs:
        km_since_last_fill = round_1(latest_odo - last_odo_from_logs)
    elif latest_log is not None:
        km_since_last_fill = meta_by_id[latest_log.id].distance_since_last_fill_km

    # Period totals
    period_logs = [
        log
        for log in logs
        if (from_date is None or log.log_date >= from_date)
        and (to_date is None or log.log_date <= to_date)
    ]
    period_segments = [
        s
        for s in valid_segments
        if (from_date is None or s.log_date >= from_date)
        and (to_date is None or s.log_date <= to_date)
    ]
    period_litres = round_2(sum((x.litres for x in period_logs), Decimal("0.00")))
    period_cost = round_money(sum((x.amount for x in period_logs), Decimal("0.00")))
    avg_price = (
        round_money(period_cost / period_litres)
        if period_litres > Decimal("0.00")
        else None
    )
    period_avg_mileage = _weighted_avg(period_segments)

    daily_km_map = compute_daily_km_map(db, user_id, vehicle.id, from_date, to_date)
    km_from_readings = round_1(sum(daily_km_map.values(), Decimal("0.0")))
    seg_km_total = round_1(sum((s.distance_km for s in period_segments), Decimal("0.0")))
    km_ridden = km_from_readings if km_from_readings > Decimal("0.0") else seg_km_total

    seg_cost_total = round_money(sum((s.cost for s in period_segments), Decimal("0.00")))
    if seg_km_total > Decimal("0.0") and seg_cost_total > Decimal("0.00"):
        fuel_cost_per_km: Decimal | None = round_money(seg_cost_total / seg_km_total)
    elif km_ridden > Decimal("0.0") and period_cost > Decimal("0.00"):
        fuel_cost_per_km = round_money(period_cost / km_ridden)
    elif lifetime_avg is not None and last_rate is not None and lifetime_avg > Decimal("0.0"):
        fuel_cost_per_km = round_money(last_rate / lifetime_avg)
    else:
        fuel_cost_per_km = None

    income_filters = [
        IncomeEntry.user_id == user_id,
        IncomeEntry.deleted_at.is_(None),
    ]
    if from_date is not None:
        income_filters.append(IncomeEntry.entry_date >= from_date)
    if to_date is not None:
        income_filters.append(IncomeEntry.entry_date <= to_date)
    income_raw = db.scalar(
        select(
            func.coalesce(
                func.sum(IncomeEntry.order_earnings + IncomeEntry.incentive + IncomeEntry.tips),
                0,
            )
        ).where(*income_filters)
    )
    period_income = round_money(Decimal(income_raw or 0))
    fuel_pct_of_income = (
        round_money((period_cost / period_income) * Decimal("100"))
        if period_income > Decimal("0.00") and period_cost > Decimal("0.00")
        else (Decimal("0.00") if period_income > Decimal("0.00") else None)
    )
    earnings_per_km = (
        round_money(period_income / km_ridden)
        if km_ridden > Decimal("0.0") and period_income > Decimal("0.00")
        else None
    )
    net_after_fuel = (
        round_money(period_income - period_cost)
        if period_income > Decimal("0.00") or period_cost > Decimal("0.00")
        else None
    )

    # Smart fuel insights (strictly hidden until at least 3 valid segments exist)
    insights: list[FuelInsightOut] = []
    if len(valid_ordered) >= 3 and lifetime_avg is not None:
        if (
            last_fill_mileage is not None
            and lifetime_avg > Decimal("0.0")
            and last_fill_mileage < lifetime_avg
        ):
            drop_pct = ((lifetime_avg - last_fill_mileage) / lifetime_avg) * Decimal("100")
            if drop_pct >= Decimal("8.0"):
                insights.append(
                    FuelInsightOut(
                        code="mileage_drop",
                        title=(
                            f"Mileage dropped {drop_pct:.0f}% vs your average — "
                            "check tyre pressure and air filter."
                        ),
                        tone="warning",
                    )
                )

        if period_income > Decimal("0.00") and period_cost > Decimal("0.00") and fuel_pct_of_income is not None:
            unit = "all time" if period == "all" else ("this week's" if period == "week" else "this month's")
            insights.append(
                FuelInsightOut(
                    code="fuel_share_of_income",
                    title=f"Petrol took {fuel_pct_of_income:.0f}% of {unit} earnings.",
                    tone="warning" if fuel_pct_of_income >= Decimal("22.0") else "info",
                )
            )

        if len(chronological_logs) >= 2:
            rate_diff = round_money(
                chronological_logs[-1].price_per_litre - chronological_logs[-2].price_per_litre
            )
            if abs(rate_diff) >= Decimal("1.00"):
                verb = "more" if rate_diff > 0 else "less"
                insights.append(
                    FuelInsightOut(
                        code="fuel_price_delta",
                        title=f"You paid ₹{abs(rate_diff):.0f} {verb} per litre than last time.",
                        tone="warning" if rate_diff > 0 else "positive",
                    )
                )

        if period_segments:
            month_best = max(s.mileage_km_per_l for s in period_segments)
            insights.append(
                FuelInsightOut(
                    code="best_mileage",
                    title=f"Best mileage in this period: {month_best:.1f} km/l.",
                    tone="positive",
                )
            )

    return FuelSummaryOut(
        period=period,
        from_date=from_date,
        to_date=to_date,
        vehicle=vehicle,
        km_ridden=km_ridden,
        litres=period_litres,
        fuel_cost=period_cost,
        fills_count=len(period_logs),
        average_mileage=period_avg_mileage or lifetime_avg,
        average_price_per_litre=avg_price,
        fuel_cost_per_km=fuel_cost_per_km,
        fuel_percent_of_income=fuel_pct_of_income,
        earnings_per_km=earnings_per_km,
        net_after_fuel=net_after_fuel,
        lifetime_avg_mileage=lifetime_avg,
        last_5_avg_mileage=last_5_avg,
        best_mileage=best_mileage,
        worst_mileage=worst_mileage,
        last_fill_mileage=last_fill_mileage,
        last_fill_vs_avg_delta=last_fill_vs_avg,
        last_rate_per_litre=last_rate,
        last_is_full_tank=last_full,
        last_odometer_km=latest_odo,
        km_since_last_fill=km_since_last_fill,
        valid_segments_count=len(valid_ordered),
        total_fills_count=len(logs),
        insights=insights,
    )


def build_fuel_mileage_series(
    db: Session,
    user_id: UUID,
    period: FuelPeriod,
    ref_date: date,
    *,
    vehicle_id: UUID | None = None,
) -> FuelMileageSeriesOut:
    vehicle = resolve_user_vehicle(db, user_id, vehicle_id)
    _, _, segments = compute_vehicle_fuel_analytics(db, user_id, vehicle)
    from_date, to_date = resolve_fuel_period_bounds(period, ref_date)

    valid_all = [s for s in segments if s.is_valid_for_average]
    lifetime_avg = _weighted_avg(valid_all)

    filtered = [
        s
        for s in segments
        if (from_date is None or s.log_date >= from_date)
        and (to_date is None or s.log_date <= to_date)
    ]
    filtered.sort(key=lambda s: (s.log_date, s.odometer_km))
    period_avg = _weighted_avg([s for s in filtered if s.is_valid_for_average])

    points = [
        FuelMileagePoint(
            log_id=s.end_log_id,
            date=s.log_date,
            odometer_km=s.odometer_km,
            distance_km=s.distance_km,
            litres=s.litres,
            cost=s.cost,
            mileage_km_per_l=s.mileage_km_per_l,
            cost_per_km=s.cost_per_km,
            is_suspicious=s.is_suspicious,
            confirmed=s.confirmed,
        )
        for s in filtered
    ]
    return FuelMileageSeriesOut(
        period=period,
        average_mileage=period_avg or lifetime_avg,
        lifetime_avg_mileage=lifetime_avg,
        points=points,
    )


def build_fuel_estimate(
    db: Session,
    user_id: UUID,
    *,
    vehicle_id: UUID | None = None,
    ref_date: date | None = None,
) -> FuelEstimateOut:
    """Estimate fuel remaining, range, and next fill date (Phase 2)."""
    today = ref_date or today_ist()
    vehicle = resolve_user_vehicle(db, user_id, vehicle_id)
    logs, _, segments = compute_vehicle_fuel_analytics(db, user_id, vehicle)
    valid = [s for s in segments if s.is_valid_for_average]
    avg_mileage = _weighted_avg(valid)

    full_logs = [
        log
        for log in sorted(logs, key=lambda x: (x.log_date, x.odometer_km, x.created_at))
        if log.is_full_tank
    ]
    last_full = full_logs[-1] if full_logs else None

    latest_log = max(logs, key=lambda x: (x.log_date, x.odometer_km)) if logs else None
    latest_rd = db.scalar(
        select(OdometerReading)
        .where(
            OdometerReading.user_id == user_id,
            OdometerReading.vehicle_id == vehicle.id,
            OdometerReading.deleted_at.is_(None),
        )
        .order_by(OdometerReading.reading_date.desc(), OdometerReading.odometer_km.desc())
    )
    odo_candidates = [
        x
        for x in (
            latest_log.odometer_km if latest_log else None,
            latest_rd.odometer_km if latest_rd else None,
        )
        if x is not None
    ]
    latest_odo = max(odo_candidates) if odo_candidates else None

    if vehicle.tank_capacity_l is None:
        return FuelEstimateOut(
            vehicle_id=vehicle.id,
            tank_capacity_l=None,
            average_mileage_km_l=avg_mileage,
            last_full_odometer_km=last_full.odometer_km if last_full else None,
            latest_odometer_km=latest_odo,
            status_note="Set your bike tank capacity in Profile → Vehicle settings to see range estimates.",
        )

    if avg_mileage is None or last_full is None or latest_odo is None:
        return FuelEstimateOut(
            vehicle_id=vehicle.id,
            tank_capacity_l=vehicle.tank_capacity_l,
            average_mileage_km_l=avg_mileage,
            last_full_odometer_km=last_full.odometer_km if last_full else None,
            latest_odometer_km=latest_odo,
            status_note="Log at least two full-tank fills and update odometer to estimate range.",
        )

    # Check if odometer reset happened after last_full
    if latest_odo < last_full.odometer_km:
        km_since_full = Decimal("0.0")
    else:
        km_since_full = round_1(latest_odo - last_full.odometer_km)

    fuel_used = km_since_full / avg_mileage
    est_left = max(Decimal("0.00"), min(vehicle.tank_capacity_l, round_2(vehicle.tank_capacity_l - fuel_used)))
    est_range = round_1(est_left * avg_mileage)

    daily_map = compute_daily_km_map(
        db,
        user_id,
        vehicle.id,
        today - timedelta(days=13),
        today,
    )
    avg_km_day: Decimal | None = None
    next_fill_date: date | None = None
    if daily_map:
        avg_km_day = round_1(sum(daily_map.values(), Decimal("0.0")) / Decimal(len(daily_map)))
        if avg_km_day > Decimal("0.0"):
            days_left = int((est_range / avg_km_day).to_integral_value())
            next_fill_date = today + timedelta(days=max(0, days_left))

    return FuelEstimateOut(
        vehicle_id=vehicle.id,
        tank_capacity_l=vehicle.tank_capacity_l,
        average_mileage_km_l=avg_mileage,
        last_full_odometer_km=last_full.odometer_km,
        latest_odometer_km=latest_odo,
        km_since_last_full=km_since_full,
        estimated_fuel_left_l=est_left,
        estimated_range_km=est_range,
        avg_km_per_day=avg_km_day,
        next_fill_date=next_fill_date,
        low_range_warning=est_range < Decimal("40.0"),
        is_estimate=True,
        status_note="Estimate based on tank capacity, average mileage & latest odometer.",
    )
