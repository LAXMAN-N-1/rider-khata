import calendar
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.constants import (
    MAX_DAY_KM,
    MAX_ORDER_PAYOUT,
    MAX_TRIP_ORDER_COUNT,
    today_ist,
)
from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.income import DuplicateIncomeBackup, IncomeEntry
from app.models.order import Order
from app.models.spend import SpendEntry
from app.models.user import User
from app.models.vehicle import FuelLog
from app.routers.income import sync_duty_odometer_readings
from app.schemas.common import round_money, validate_not_future_date
from app.schemas.dashboard import DashboardFuelSummary
from app.schemas.home import HomeMetric, HomeMoneyOut, HomePeriod
from app.schemas.order import (
    BulkMissingRequest,
    DayEntryUpsertRequest,
    DayMetricsListOut,
    DayMetricsOut,
    DutyEndRequest,
    DutyStartRequest,
    OrderCreate,
    OrderListOut,
    OrderOut,
    OrderUpdate,
)
from app.schemas.report import SmartInsightOut
from app.services.achievements import evaluate_user_achievements
from app.services.categories import build_category_lookup, spend_to_out
from app.services.crud import get_owned_or_404, soft_delete_owned
from app.services.day_metrics import (
    build_days_range,
    build_period_metrics,
)
from app.services.fuel import (
    build_fuel_estimate,
    build_fuel_summary,
    get_or_create_primary_vehicle,
    round_1,
)
from app.services.reports import _format_inr_plain, _pct_change, build_report_summary
from app.services.targets import get_top_dashboard_targets

router = APIRouter(tags=["orders_and_days"])


def _serialize_order(o: Order, avg_pay_per_km: Decimal | None = None) -> OrderOut:
    okm = o.order_km
    ppk = round_money(o.payout / okm) if okm > Decimal("0") else None
    per_ord = (
        round_money(o.payout / Decimal(o.order_count))
        if o.order_count > 0
        else round_money(o.payout)
    )
    is_low = (
        ppk is not None
        and avg_pay_per_km is not None
        and o.kind != "bulk"
        and ppk < (Decimal("0.70") * avg_pay_per_km)
    )
    return OrderOut(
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
        is_low_pay=is_low,
        created_at=o.created_at,
        updated_at=o.updated_at,
    )


@router.get("/orders", response_model=OrderListOut)
def list_orders(
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    target_date: date | None = Query(default=None, alias="date"),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> OrderListOut:
    """List individual order entries filtered by date or range, with running totals."""
    filters = [
        Order.user_id == current_user.id,
        Order.deleted_at.is_(None),
    ]
    if target_date is not None:
        filters.append(Order.order_date == target_date)
    else:
        if from_date is not None:
            filters.append(Order.order_date >= from_date)
        if to_date is not None:
            filters.append(Order.order_date <= to_date)

    all_rows = list(
        db.scalars(
            select(Order)
            .where(*filters)
            .order_by(Order.order_date.desc(), Order.ordered_at.desc(), Order.created_at.desc())
        ).all()
    )
    km_payout = sum((o.payout for o in all_rows if o.order_km > Decimal("0")), Decimal("0.00"))
    km_dist = sum((o.order_km for o in all_rows if o.order_km > Decimal("0")), Decimal("0.0"))
    avg_ppk = (km_payout / km_dist) if km_dist > Decimal("0") else None

    running_payout = round_money(sum((o.payout for o in all_rows), Decimal("0.00")))
    running_tip = round_money(sum((o.tip for o in all_rows), Decimal("0.00")))
    running_total = round_money(running_payout + running_tip)
    running_orders_count = sum(o.order_count for o in all_rows)
    running_order_km = round_1(sum((o.order_km for o in all_rows), Decimal("0.0")))

    page = all_rows[offset : offset + limit]
    return OrderListOut(
        items=[_serialize_order(o, avg_ppk) for o in page],
        total=len(all_rows),
        limit=limit,
        offset=offset,
        running_payout=running_payout,
        running_tip=running_tip,
        running_total=running_total,
        running_orders_count=running_orders_count,
        running_order_km=running_order_km,
    )


@router.post("/orders", response_model=OrderOut, status_code=status.HTTP_201_CREATED)
def create_order(
    payload: OrderCreate,
    response: Response,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> OrderOut:
    """Create a per-order delivery entry with client_id idempotency."""
    if payload.client_id is not None:
        existing = db.scalar(
            select(Order).where(
                Order.user_id == current_user.id,
                Order.client_id == payload.client_id,
            )
        )
        if existing is not None:
            response.status_code = status.HTTP_200_OK
            return _serialize_order(existing)

    order = Order(
        user_id=current_user.id,
        order_date=payload.order_date,
        ordered_at=payload.ordered_at,
        payout=payload.payout,
        tip=payload.tip,
        pickup_km=payload.pickup_km,
        drop_km=payload.drop_km,
        order_count=payload.order_count,
        kind=payload.kind,
        km_mode=payload.km_mode,
        restaurant=payload.restaurant,
        note=payload.note,
        client_id=payload.client_id,
    )
    db.add(order)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if payload.client_id is not None:
            existing = db.scalar(
                select(Order).where(
                    Order.user_id == current_user.id,
                    Order.client_id == payload.client_id,
                )
            )
            if existing is not None:
                response.status_code = status.HTTP_200_OK
                return _serialize_order(existing)
        raise
    db.refresh(order)
    evaluate_user_achievements(db, current_user)
    return _serialize_order(order)


@router.get("/orders/{order_id}", response_model=OrderOut)
def get_order(
    order_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> OrderOut:
    order = get_owned_or_404(db, Order, order_id, current_user.id, "Order")
    return _serialize_order(order)


@router.put("/orders/{order_id}", response_model=OrderOut)
def update_order(
    order_id: UUID,
    payload: OrderUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> OrderOut:
    order = get_owned_or_404(db, Order, order_id, current_user.id, "Order")
    updates = payload.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(order, field, value)
    if order.km_mode == "total":
        order.pickup_km = Decimal("0.0")
    if order.kind != "bulk":
        if not (1 <= order.order_count <= MAX_TRIP_ORDER_COUNT):
            raise AppError(
                status_code=422,
                detail=f"Order count must be 1 to {MAX_TRIP_ORDER_COUNT} (Single, Double, or Triple)",
                code="validation_error",
            )
        if order.payout > MAX_ORDER_PAYOUT:
            raise AppError(
                status_code=422,
                detail=f"Trip payout cannot exceed ₹{MAX_ORDER_PAYOUT:.0f}",
                code="validation_error",
            )
    if (order.payout + order.tip) <= Decimal("0.00"):
        raise AppError(
            status_code=422,
            detail="Enter payout or tip above 0",
            code="validation_error",
        )
    db.add(order)
    db.commit()
    db.refresh(order)
    evaluate_user_achievements(db, current_user)
    return _serialize_order(order)


@router.delete("/orders/{order_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_order(
    order_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    soft_delete_owned(db, Order, order_id, current_user.id, "Order")
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/orders/{order_id}/restore", response_model=OrderOut)
def restore_order(
    order_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> OrderOut:
    order = get_owned_or_404(
        db,
        Order,
        order_id,
        current_user.id,
        "Order",
        include_deleted=True,
    )
    if order.deleted_at is not None:
        order.deleted_at = None
        db.add(order)
        db.commit()
        db.refresh(order)
    return _serialize_order(order)


@router.post("/duty/start", response_model=DayMetricsOut)
def start_duty(
    payload: DutyStartRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DayMetricsOut:
    """Record start odometer and clock timestamp for the day's single duty entry."""
    existing = db.scalar(
        select(IncomeEntry)
        .where(
            IncomeEntry.user_id == current_user.id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date == payload.entry_date,
        )
        .order_by(IncomeEntry.updated_at.desc(), IncomeEntry.created_at.desc())
    )
    if existing is None:
        entry = IncomeEntry(
            user_id=current_user.id,
            entry_date=payload.entry_date,
            order_earnings=Decimal("0.00"),
            incentive=Decimal("0.00"),
            tips=Decimal("0.00"),
            orders_count=0,
            hours_worked=Decimal("0.00"),
            odometer_start_km=payload.odometer_start_km,
            duty_started_at=payload.started_at,
            client_id=payload.client_id,
        )
        db.add(entry)
    else:
        entry = existing
        entry.odometer_start_km = payload.odometer_start_km
        if entry.duty_started_at is None:
            entry.duty_started_at = payload.started_at
        db.add(entry)

    db.flush()
    sync_duty_odometer_readings(db, current_user.id, entry)
    db.commit()
    days, _ = build_days_range(db, current_user.id, payload.entry_date, payload.entry_date)
    return days[0]


@router.post("/duty/end", response_model=DayMetricsOut)
def end_duty(
    payload: DutyEndRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DayMetricsOut:
    """Close or replace the single day's duty/Zomato summary, never creating a duplicate row."""
    target = db.scalar(
        select(IncomeEntry)
        .where(
            IncomeEntry.user_id == current_user.id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date == payload.entry_date,
        )
        .order_by(IncomeEntry.updated_at.desc(), IncomeEntry.created_at.desc())
    )
    if target is None and payload.client_id is not None:
        by_cid = db.scalar(
            select(IncomeEntry).where(
                IncomeEntry.user_id == current_user.id,
                IncomeEntry.client_id == payload.client_id,
            )
        )
        if by_cid is not None:
            days, _ = build_days_range(db, current_user.id, by_cid.entry_date, by_cid.entry_date)
            return days[0]

    if target is None:
        target = IncomeEntry(
            user_id=current_user.id,
            entry_date=payload.entry_date,
            client_id=payload.client_id,
        )

    start_odo = payload.odometer_start_km
    if start_odo is None:
        start_odo = target.odometer_start_km

    if start_odo is not None and payload.odometer_end_km is not None:
        if payload.odometer_end_km <= start_odo:
            raise AppError(
                status_code=422,
                detail="End odometer must be greater than start odometer",
                code="validation_error",
            )
        if (payload.odometer_end_km - start_odo) > MAX_DAY_KM:
            raise AppError(
                status_code=422,
                detail=f"Day km cannot exceed {MAX_DAY_KM:.0f} km",
                code="validation_error",
            )

    target.order_earnings = payload.order_earnings
    target.incentive = payload.incentive
    target.tips = payload.tips
    target.orders_count = payload.orders_count
    target.hours_worked = payload.hours_worked
    target.odometer_start_km = start_odo
    target.odometer_end_km = payload.odometer_end_km
    target.duty_started_at = payload.duty_started_at or target.duty_started_at
    target.duty_ended_at = payload.duty_ended_at
    if payload.note is not None:
        target.note = payload.note

    db.add(target)
    db.flush()
    sync_duty_odometer_readings(db, current_user.id, target)
    db.commit()
    evaluate_user_achievements(db, current_user)
    days, _ = build_days_range(db, current_user.id, payload.entry_date, payload.entry_date)
    return days[0]


@router.put("/days/{target_date}/entry", response_model=DayMetricsOut)
def upsert_day_entry(
    target_date: date,
    payload: DayEntryUpsertRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DayMetricsOut:
    """Idempotent day-entry upsert: create or replace all fields of the date's single entry."""
    validate_not_future_date(target_date)

    target = db.scalar(
        select(IncomeEntry)
        .where(
            IncomeEntry.user_id == current_user.id,
            IncomeEntry.deleted_at.is_(None),
            IncomeEntry.entry_date == target_date,
        )
        .order_by(IncomeEntry.updated_at.desc(), IncomeEntry.created_at.desc())
    )

    if target is None:
        target = IncomeEntry(
            user_id=current_user.id,
            entry_date=target_date,
            client_id=payload.client_id,
        )
    elif payload.client_id is not None and target.client_id is None:
        target.client_id = payload.client_id

    target.order_earnings = payload.order_earnings
    target.incentive = payload.incentive
    target.tips = payload.tips
    target.orders_count = payload.orders_count
    target.hours_worked = payload.hours_worked
    target.odometer_start_km = payload.odometer_start_km
    target.odometer_end_km = payload.odometer_end_km
    if payload.duty_started_at is not None:
        target.duty_started_at = payload.duty_started_at
    target.duty_ended_at = payload.duty_ended_at or target.duty_ended_at or datetime.now(UTC)
    target.note = payload.note

    db.add(target)
    db.flush()
    sync_duty_odometer_readings(db, current_user.id, target)
    db.commit()
    evaluate_user_achievements(db, current_user)
    days, _ = build_days_range(db, current_user.id, target_date, target_date, include_lists=True)
    return days[0]


@router.get("/days", response_model=DayMetricsListOut)
def list_days_metrics(
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DayMetricsListOut:
    """Return canonical DayMetricsOut list across a date range (single source of truth)."""
    today = today_ist()
    eff_to = to_date or today
    eff_from = from_date or (eff_to - timedelta(days=6))
    if eff_from > eff_to:
        raise AppError(
            status_code=422,
            detail="'from' date must be on or before 'to' date",
            code="validation_error",
        )
    days, _ = build_days_range(db, current_user.id, eff_from, eff_to, include_lists=False)
    # Most recent first for lists
    days.reverse()
    return DayMetricsListOut(from_date=eff_from, to_date=eff_to, items=days)


@router.get("/days/{target_date}", response_model=DayMetricsOut)
def get_day_metrics(
    target_date: date,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DayMetricsOut:
    """Return canonical metrics, orders list, tally, km breakdown, and fuel allocation for a single date."""
    days, _ = build_days_range(db, current_user.id, target_date, target_date, include_lists=True)
    return days[0]


@router.post("/days/{target_date}/resolve-missing", response_model=DayMetricsOut)
def resolve_missing_orders(
    target_date: date,
    payload: BulkMissingRequest | None = None,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DayMetricsOut:
    """Create one bulk catch-up/adjustment order matching the missing payout and count for a date."""
    cid = payload.client_id if payload is not None else None
    if cid is not None:
        existing_order = db.scalar(
            select(Order).where(
                Order.user_id == current_user.id,
                Order.client_id == cid,
            )
        )
        if existing_order is not None:
            updated, _ = build_days_range(db, current_user.id, target_date, target_date, include_lists=True)
            return updated[0]

    days, _ = build_days_range(db, current_user.id, target_date, target_date, include_lists=True)
    day_m = days[0]
    if not day_m.orders:
        raise AppError(
            status_code=422,
            detail="Log at least one order before reconciling missing orders",
            code="nothing_to_resolve",
        )
    if not day_m.tally.can_resolve_missing or day_m.tally.missing_payout <= Decimal("0.00"):
        raise AppError(
            status_code=422,
            detail="No missing payout amount to resolve for this day",
            code="nothing_to_resolve",
        )

    miss_count = max(0, day_m.tally.missing_orders_count)
    bulk = Order(
        user_id=current_user.id,
        order_date=target_date,
        ordered_at=datetime.now(UTC),
        payout=day_m.tally.missing_payout,
        tip=Decimal("0.00"),
        pickup_km=Decimal("0.0"),
        drop_km=Decimal("0.0"),
        order_count=miss_count,
        kind="bulk",
        note="Bulk catch-up entry" if miss_count > 0 else "Payout adjustment",
        client_id=cid,
    )
    db.add(bulk)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if cid is not None:
            existing_order = db.scalar(
                select(Order).where(
                    Order.user_id == current_user.id,
                    Order.client_id == cid,
                )
            )
            if existing_order is not None:
                updated, _ = build_days_range(
                    db, current_user.id, target_date, target_date, include_lists=True
                )
                return updated[0]
        raise
    evaluate_user_achievements(db, current_user)
    updated, _ = build_days_range(db, current_user.id, target_date, target_date, include_lists=True)
    return updated[0]


@router.post("/days/{target_date}/duplicates/acknowledge", status_code=status.HTTP_204_NO_CONTENT)
def acknowledge_day_duplicates(
    target_date: date,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    """Dismiss the one-time duplicate-cleanup banner for this user and date."""
    now = datetime.now(UTC)
    rows = db.scalars(
        select(DuplicateIncomeBackup).where(
            DuplicateIncomeBackup.user_id == current_user.id,
            DuplicateIncomeBackup.entry_date == target_date,
            DuplicateIncomeBackup.banner_acknowledged_at.is_(None),
        )
    ).all()
    for row in rows:
        row.banner_acknowledged_at = now
        db.add(row)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/days/{target_date}/duplicates/{backup_id}/use", response_model=DayMetricsOut)
def use_archived_duplicate_entry(
    target_date: date,
    backup_id: UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DayMetricsOut:
    """Replace a date's current single day entry with values from an archived duplicate backup row."""
    bk = db.scalar(
        select(DuplicateIncomeBackup).where(
            DuplicateIncomeBackup.backup_id == backup_id,
            DuplicateIncomeBackup.user_id == current_user.id,
            DuplicateIncomeBackup.entry_date == target_date,
        )
    )
    if bk is None:
        raise AppError(status_code=404, detail="Backup entry not found", code="not_found")

    current = db.scalar(
        select(IncomeEntry)
        .where(
            IncomeEntry.user_id == current_user.id,
            IncomeEntry.entry_date == target_date,
            IncomeEntry.deleted_at.is_(None),
        )
        .order_by(IncomeEntry.updated_at.desc(), IncomeEntry.created_at.desc())
    )
    if current is None:
        current = IncomeEntry(
            user_id=current_user.id,
            entry_date=target_date,
        )
    current.order_earnings = bk.order_earnings
    current.incentive = bk.incentive
    current.tips = bk.tips
    current.orders_count = bk.orders_count
    current.hours_worked = bk.hours_worked
    current.odometer_start_km = bk.odometer_start_km
    current.odometer_end_km = bk.odometer_end_km
    current.duty_started_at = bk.duty_started_at
    current.duty_ended_at = bk.duty_ended_at
    current.note = bk.note
    db.add(current)

    now = datetime.now(UTC)
    all_bks = db.scalars(
        select(DuplicateIncomeBackup).where(
            DuplicateIncomeBackup.user_id == current_user.id,
            DuplicateIncomeBackup.entry_date == target_date,
            DuplicateIncomeBackup.banner_acknowledged_at.is_(None),
        )
    ).all()
    for row in all_bks:
        row.banner_acknowledged_at = now
        db.add(row)

    db.flush()
    sync_duty_odometer_readings(db, current_user.id, current)
    db.commit()
    days, _ = build_days_range(db, current_user.id, target_date, target_date, include_lists=True)
    return days[0]


@router.get("/home", response_model=HomeMoneyOut)
def get_home_money(
    period: HomePeriod = Query(default="today"),
    metric: HomeMetric = Query(default="profit"),
    target_date: date | None = Query(default=None, alias="date"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> HomeMoneyOut:
    """Unified Home payload supporting Today/Week/Month & Earnings/Profit toggles."""
    ref_date = target_date or today_ist()
    vehicle = get_or_create_primary_vehicle(db, current_user.id)

    if period == "today":
        from_date = ref_date
        to_date = ref_date
        prev_from = ref_date - timedelta(days=1)
        prev_to = ref_date - timedelta(days=1)
        days_elapsed = 1
        total_days = 1
    elif period == "week":
        from_date = ref_date - timedelta(days=ref_date.weekday())
        to_date = from_date + timedelta(days=6)
        prev_from = from_date - timedelta(days=7)
        prev_to = to_date - timedelta(days=7)
        days_elapsed = max(1, min(7, (ref_date - from_date).days + 1))
        total_days = 7
    else:
        from_date = date(ref_date.year, ref_date.month, 1)
        last_dom = calendar.monthrange(ref_date.year, ref_date.month)[1]
        to_date = date(ref_date.year, ref_date.month, last_dom)
        prev_to = from_date - timedelta(days=1)
        prev_from = date(prev_to.year, prev_to.month, 1)
        days_elapsed = max(1, min(last_dom, (ref_date - from_date).days + 1))
        total_days = last_dom

    pm = build_period_metrics(db, current_user.id, from_date, to_date, vehicle=vehicle)
    prev_pm = build_period_metrics(db, current_user.id, prev_from, prev_to, vehicle=vehicle)

    headline = pm.earnings_total if metric == "earnings" else pm.net_profit
    prev_headline = prev_pm.earnings_total if metric == "earnings" else prev_pm.net_profit
    change_pct = _pct_change(headline, prev_headline)

    daily_goal = round_money(current_user.daily_goal)
    goal_target = round_money(daily_goal * Decimal(days_elapsed))
    if goal_target > Decimal("0.00"):
        # Goal & pace always measure earnings progress against daily_goal * days_elapsed
        goal_progress = min(
            Decimal("100.00"),
            round_money((pm.earnings_total / goal_target) * Decimal("100")),
        )
    else:
        goal_progress = Decimal("0.00")
    goal_reached = goal_target > Decimal("0.00") and pm.earnings_total >= goal_target

    today_days, _ = build_days_range(
        db,
        current_user.id,
        ref_date,
        ref_date,
        vehicle=vehicle,
        include_lists=False,
    )
    today_m = today_days[0]

    # Monday weekly recap on Home
    monday_recap: str | None = None
    if ref_date.weekday() == 0:
        lw_start = ref_date - timedelta(days=7)
        lw_end = ref_date - timedelta(days=1)
        lw = build_period_metrics(db, current_user.id, lw_start, lw_end, vehicle=vehicle)
        if lw.day_km > Decimal("0") and lw.earnings_per_km is not None:
            parts = [
                f"Last week you rode {lw.day_km:.0f} km",
                f"earned ₹{lw.earnings_per_km:.1f}/km",
            ]
            if lw.average_mileage is not None:
                parts.append(f"mileage {lw.average_mileage:.1f} km/l")
            monday_recap = f"{', '.join(parts)}."

    # Targets due within 3 days badge count + top targets
    top_targets = get_top_dashboard_targets(db, current_user.id, limit=3, ref_date=ref_date)
    due_soon = sum(
        1
        for t in top_targets
        if t.deadline is not None and (t.deadline - ref_date).days <= 3
    )

    recent_spend_rows = db.scalars(
        select(SpendEntry)
        .where(SpendEntry.user_id == current_user.id, SpendEntry.deleted_at.is_(None))
        .order_by(SpendEntry.entry_date.desc(), SpendEntry.created_at.desc())
        .limit(5)
    ).all()
    by_id, by_slug = build_category_lookup(db, current_user.id)
    spend_ids = [row.id for row in recent_spend_rows]
    fuel_map: dict = {}
    if spend_ids:
        fuel_rows = db.execute(
            select(FuelLog.spend_entry_id, FuelLog.id).where(
                FuelLog.user_id == current_user.id,
                FuelLog.deleted_at.is_(None),
                FuelLog.spend_entry_id.in_(spend_ids),
            )
        ).all()
        fuel_map = {sid: fid for sid, fid in fuel_rows if sid is not None}

    fuel_week = build_fuel_summary(
        db,
        current_user.id,
        "week",
        ref_date,
        vehicle_id=vehicle.id,
    )
    fuel_est = build_fuel_estimate(
        db,
        current_user.id,
        vehicle_id=vehicle.id,
        ref_date=ref_date,
    )
    fuel_block = DashboardFuelSummary(
        last_mileage=fuel_week.last_fill_mileage,
        average_mileage=fuel_week.lifetime_avg_mileage if fuel_week.valid_segments_count > 0 else None,
        km_since_last_fill=fuel_week.km_since_last_fill,
        fuel_cost_this_week=fuel_week.petrol_bought,
        estimated_fuel_today=today_m.fuel.fuel_used_cost,
        net_after_fuel_today=today_m.income_after_fuel,
        estimated_range_km=fuel_est.estimated_range_km,
        low_range_warning=fuel_est.low_range_warning,
        last_odometer_km=fuel_week.last_odometer_km,
        last_rate_per_litre=fuel_week.last_rate_per_litre,
        unlinked_petrol_count=fuel_week.unlinked_petrol_count,
        full_fills_count=fuel_week.full_fills_count,
        calibration_status=fuel_week.calibration_status,
        fuel_confidence=today_m.fuel.confidence,
    )

    # Home insights: today's goal shortfall FIRST when applicable, followed by report insights
    insights: list[SmartInsightOut] = []
    if daily_goal > Decimal("0.00"):
        shortfall = round_money(daily_goal - today_m.earnings)
        if shortfall > Decimal("0.00"):
            insights.append(
                SmartInsightOut(
                    code="daily_goal_gap",
                    title=f"You're {_format_inr_plain(shortfall)} short of today's goal",
                    tone="info",
                )
            )
    rep = build_report_summary(
        db,
        current_user,
        "month" if period == "month" else "week",
        ref_date,
    )
    insights.extend(rep.insights)

    return HomeMoneyOut(
        period=period,
        metric=metric,
        from_date=from_date,
        to_date=to_date,
        prev_from_date=prev_from,
        prev_to_date=prev_to,
        headline_amount=headline,
        earned=pm.earnings_total,
        spent=pm.spend_total,
        net_profit=pm.net_profit,
        keep_percent=pm.keep_percent,
        previous_headline_amount=prev_headline,
        change_percent=change_pct,
        daily_goal=daily_goal,
        goal_target_for_period=goal_target,
        goal_progress_percent=goal_progress,
        goal_reached=goal_reached,
        days_elapsed=days_elapsed,
        total_days_in_period=total_days,
        orders_count=pm.orders_count,
        hours_worked=pm.hours_worked,
        per_order=round_money(pm.earnings_total / Decimal(pm.orders_count)) if pm.orders_count > 0 else None,
        day_km=pm.day_km if pm.day_km > Decimal("0") else None,
        earnings_per_km=pm.earnings_per_km,
        km_coverage_days=pm.km_coverage_days,
        total_logged_days=pm.total_logged_days,
        today_duty_state=today_m.duty_state,
        today_tally_status=today_m.tally.status,
        today_tally_label=today_m.tally.badge_label,
        today_tally_note=today_m.tally.tally_note,
        today_earnings_source=today_m.earnings_source,
        today_orders_count=today_m.orders_count,
        today_hours_worked=today_m.hours_worked,
        today_day_km=today_m.day_km,
        today_order_km=today_m.order_km,
        today_per_order=today_m.per_order,
        monday_recap=monday_recap,
        due_soon_targets_count=due_soon,
        fuel=fuel_block,
        insights=insights,
        top_targets=top_targets,
        recent_spends=[
            spend_to_out(row, by_id, by_slug, fuel_log_id=fuel_map.get(row.id))
            for row in recent_spend_rows
        ],
    )
