from datetime import UTC, datetime, timedelta
from decimal import Decimal

from app.core.constants import IST_TZ, today_ist


def _auth(client, phone: str = "9876543210", name: str = "Ramesh Rider") -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register",
        json={
            "name": name,
            "phone": phone,
            "password": "password123",
            "zomato_id": "ZOM-TEST-1",
        },
    )
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def test_hand_calculated_day_orders_duty_tally_and_fuel_allocation(client):
    """Verify exact Section 5 math: 62+48+90=200 orders, 28 km day, 40 km/l @ 108/L -> 0.70L, 75.60, 9.64/km, 194.40."""
    headers = _auth(client, phone="9876590001")
    today = today_ist()
    d_base = (today - timedelta(days=6)).isoformat()
    d_full1 = (today - timedelta(days=3)).isoformat()
    d_work = today.isoformat()

    # Baseline full fill @ 43020, then 43420 (+400 km, 10 L @ 108 = 1080) => 40.0 km/l & 2.70/km
    assert (
        client.post(
            "/api/v1/fuel-logs",
            headers=headers,
            json={
                "log_date": d_base,
                "odometer_km": "43020.0",
                "litres": "10.00",
                "price_per_litre": "108.00",
                "amount": "1080.00",
                "is_full_tank": True,
            },
        ).status_code
        == 201
    )
    assert (
        client.post(
            "/api/v1/fuel-logs",
            headers=headers,
            json={
                "log_date": d_full1,
                "odometer_km": "43420.0",
                "litres": "10.00",
                "price_per_litre": "108.00",
                "amount": "1080.00",
                "is_full_tank": True,
            },
        ).status_code
        == 201
    )

    # Start duty at 43420.0
    sd = client.post(
        "/api/v1/duty/start",
        headers=headers,
        json={"entry_date": d_work, "odometer_start_km": "43420.0"},
    )
    assert sd.status_code == 200
    assert sd.json()["duty_state"] == "in_progress"

    # Log 3 orders: 62+48+90 = 200, km = 4.3 + 3.2 + 7.5 = 15.0
    for payout, pkm, dkm in (("62.00", "2.0", "2.3"), ("48.00", "1.2", "2.0"), ("90.00", "2.5", "5.0")):
        res = client.post(
            "/api/v1/orders",
            headers=headers,
            json={
                "order_date": d_work,
                "payout": payout,
                "tip": "0.00",
                "pickup_km": pkm,
                "drop_km": dkm,
            },
        )
        assert res.status_code == 201, res.text

    # Before closing day: running earnings = 200.00, tally = open
    mid_day = client.get(f"/api/v1/days/{d_work}", headers=headers).json()
    assert mid_day["earnings"] == "200.00"
    assert mid_day["earnings_source"] == "orders"
    assert mid_day["tally"]["status"] == "open"

    # Close duty: order_earnings 200, incentive 50, tips 20, 3 orders, 2h, end odometer 43448.0 (28 km)
    ed = client.post(
        "/api/v1/duty/end",
        headers=headers,
        json={
            "entry_date": d_work,
            "order_earnings": "200.00",
            "incentive": "50.00",
            "tips": "20.00",
            "orders_count": 3,
            "hours_worked": "2.00",
            "odometer_start_km": "43420.0",
            "odometer_end_km": "43448.0",
        },
    )
    assert ed.status_code == 200, ed.text
    day = ed.json()
    assert day["duty_state"] == "closed"
    assert day["earnings"] == "270.00"  # NOT double-counted with orders!
    assert day["earnings_source"] == "day_entry"
    assert day["tally"]["status"] == "matched"
    assert day["day_km"] == "28.0"
    assert day["order_km"] == "15.0"
    assert day["dead_km"] == "13.0"
    assert day["fuel"]["litres"] == "0.70"
    assert day["fuel"]["fuel_used_cost"] == "75.60"
    assert day["fuel"]["day_mileage_km_l"] == "40.0"
    assert day["fuel"]["cost_per_km"] == "2.70"
    assert day["earnings_per_km"] == "9.64"
    assert day["income_after_fuel"] == "194.40"
    assert day["income_after_fuel_per_km"] == "6.94"

    # Home endpoint uses exact same single-source-of-truth math
    home_earn = client.get(f"/api/v1/home?period=today&metric=earnings&date={d_work}", headers=headers).json()
    assert home_earn["headline_amount"] == "270.00"
    assert home_earn["today_tally_status"] == "matched"
    assert home_earn["earnings_per_km"] == "9.64"


def test_tally_mismatch_resolve_bulk_and_check_state(client):
    """Missing orders badge + 1-tap bulk resolve; orders > day total triggers Check."""
    headers = _auth(client, phone="9876590002")
    d_work = today_ist().isoformat()

    for payout in ("62.00", "48.00", "90.00"):
        client.post(
            "/api/v1/orders",
            headers=headers,
            json={"order_date": d_work, "payout": payout, "pickup_km": "1.0", "drop_km": "2.0"},
        )

    # Close duty with 5 orders & 330 order_earnings => Missing 130 (2 orders)
    ed = client.post(
        "/api/v1/duty/end",
        headers=headers,
        json={
            "entry_date": d_work,
            "order_earnings": "330.00",
            "orders_count": 5,
            "hours_worked": "3.00",
            "odometer_start_km": "1000.0",
            "odometer_end_km": "1020.0",
        },
    )
    assert ed.status_code == 200
    tally = ed.json()["tally"]
    assert tally["status"] == "missing"
    assert tally["badge_label"] == "Missing ₹130 (2 orders)"
    assert tally["can_resolve_missing"] is True
    assert tally["missing_payout"] == "130.00"
    assert tally["missing_orders_count"] == 2

    # Resolve in 1 tap -> creates bulk order and matches tally
    resolved = client.post(f"/api/v1/days/{d_work}/resolve-missing", headers=headers)
    assert resolved.status_code == 200, resolved.text
    assert resolved.json()["tally"]["status"] == "matched"

    # Adding another order pushing order sum above day total -> status 'check'
    client.post(
        "/api/v1/orders",
        headers=headers,
        json={"order_date": d_work, "payout": "100.00", "pickup_km": "1.0", "drop_km": "1.0"},
    )
    chk = client.get(f"/api/v1/days/{d_work}", headers=headers).json()
    assert chk["tally"]["status"] == "check"


def test_bug_fixes_coverage_unlinked_petrol_no_fake_mileage_and_report_insights(client):
    """Verify: 1) unlinked petrol spend matches total fuel_cost & links without duplicate;
    2) partial fill shows Need 2 full fills & None mileage/cost_per_km;
    3) earnings_per_km only averages days with km data;
    4) weekly report excludes today's goal insight.
    """
    headers = _auth(client, phone="9876590003")
    today = today_ist()
    d_no_km = (today - timedelta(days=1)).isoformat()
    d_with_km = today.isoformat()

    # Log bare Petrol spend of 250 (no fuel log)
    sp = client.post(
        "/api/v1/spends",
        headers=headers,
        json={"entry_date": d_with_km, "amount": "250.00", "category": "petrol", "note": "Quick add"},
    )
    assert sp.status_code == 201
    spend_id = sp.json()["id"]

    # Log 1 partial fill of 0.89 L @ 100 = 89.00
    assert (
        client.post(
            "/api/v1/fuel-logs",
            headers=headers,
            json={
                "log_date": d_no_km,
                "odometer_km": "1000.0",
                "litres": "0.89",
                "price_per_litre": "100.00",
                "amount": "89.00",
                "is_full_tank": False,
            },
        ).status_code
        == 201
    )

    # Check unlinked petrol endpoint & fuel summary accuracy
    unlinked = client.get("/api/v1/fuel/unlinked", headers=headers).json()
    assert unlinked["total"] == 1
    assert unlinked["total_amount"] == "250.00"

    f_sum = client.get(f"/api/v1/fuel/summary?period=month&date={d_with_km}", headers=headers).json()
    # fuel_cost MUST equal total Petrol spends (250 + 89 = 339), NEVER just fuel_log_cost (89)!
    assert f_sum["petrol_bought"] == "339.00"
    assert f_sum["fuel_cost"] == "339.00"
    assert f_sum["fuel_log_cost"] == "89.00"
    assert f_sum["calibration_status"] == "need_2_full_fills"
    assert f_sum["average_mileage"] is None
    assert f_sum["fuel_cost_per_km"] is None

    # Link existing 250 spend -> NO duplicate spend created & unlinked becomes 0
    linked = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": d_with_km,
            "odometer_km": "1076.0",
            "litres": "2.50",
            "price_per_litre": "100.00",
            "amount": "250.00",
            "is_full_tank": True,
            "spend_entry_id": spend_id,
        },
    )
    assert linked.status_code == 201, linked.text
    assert client.get("/api/v1/fuel/unlinked", headers=headers).json()["total"] == 0
    assert client.get("/api/v1/spends", headers=headers).json()["total"] == 2

    # Earnings on day WITHOUT km (1000.00) + day WITH 50 km (500.00) -> earnings/km MUST be 10.00 (1 of 2 days), NEVER 30.00!
    client.post(
        "/api/v1/income",
        headers=headers,
        json={
            "entry_date": d_no_km,
            "order_earnings": "1000.00",
            "orders_count": 10,
            "hours_worked": "5.00",
        },
    )
    client.post(
        "/api/v1/duty/end",
        headers=headers,
        json={
            "entry_date": d_with_km,
            "order_earnings": "500.00",
            "orders_count": 5,
            "hours_worked": "3.00",
            "odometer_start_km": "1100.0",
            "odometer_end_km": "1150.0",
        },
    )
    rep = client.get(f"/api/v1/reports/summary?from={d_no_km}&to={d_with_km}", headers=headers).json()
    assert rep["fuel"]["earnings_per_km"] == "10.00"
    assert rep["fuel"]["km_coverage_days"] == 1
    assert rep["fuel"]["total_logged_days"] == 2
    # Weekly/period report must NOT contain today's goal gap insight
    assert not any(i["code"] == "daily_goal_gap" for i in rep["insights"])


def test_day_crossing_fill_and_hourly_slots_and_isolation(client):
    """Day odometer crossing a full-tank fill splits allocation accurately + hourly time slots + 404 isolation."""
    h_a = _auth(client, phone="9876590004")
    h_b = _auth(client, phone="9876590005")
    today = today_ist()
    d0 = (today - timedelta(days=4)).isoformat()
    d1 = (today - timedelta(days=2)).isoformat()
    d2 = today.isoformat()

    # Segment 1: [10000 -> 10150] = 150 km / 3.0 L @ 100 = 300 (50 km/l, ₹2.00/km)
    # Segment 2: [10150 -> 10300] = 150 km / 5.0 L @ 100 = 500 (30 km/l, ₹3.333.../km)
    client.post("/api/v1/fuel-logs", headers=h_a, json={"log_date": d0, "odometer_km": "10000.0", "litres": "3.00", "price_per_litre": "100.00", "amount": "300.00"})
    client.post("/api/v1/fuel-logs", headers=h_a, json={"log_date": d1, "odometer_km": "10150.0", "litres": "3.00", "price_per_litre": "100.00", "amount": "300.00"})
    client.post("/api/v1/fuel-logs", headers=h_a, json={"log_date": d2, "odometer_km": "10300.0", "litres": "5.00", "price_per_litre": "100.00", "amount": "500.00"})

    # Add orders at specific IST hours + low-pay vs normal orders (use yesterday so 19:15/20:15 is never in the future)
    d_orders = today - timedelta(days=1)
    d_ord_str = d_orders.isoformat()
    t1 = datetime(d_orders.year, d_orders.month, d_orders.day, 19, 15, tzinfo=IST_TZ).astimezone(UTC).isoformat()
    t2 = datetime(d_orders.year, d_orders.month, d_orders.day, 20, 15, tzinfo=IST_TZ).astimezone(UTC).isoformat()
    r_o1 = client.post("/api/v1/orders", headers=h_a, json={"order_date": d_ord_str, "ordered_at": t1, "payout": "120.00", "pickup_km": "1.0", "drop_km": "2.0"})
    assert r_o1.status_code == 201, r_o1.text
    o1 = r_o1.json()
    r_o2 = client.post("/api/v1/orders", headers=h_a, json={"order_date": d_ord_str, "ordered_at": t2, "payout": "30.00", "pickup_km": "3.0", "drop_km": "3.0"})
    assert r_o2.status_code == 201, r_o2.text
    o2 = r_o2.json()
    assert Decimal(o1["order_km"]) == Decimal("3.0")

    # Day 10100 -> 10200 crosses 10150 midpoint!
    # 50 km in Seg 1 (1.00 L, ₹100) + 50 km in Seg 2 (1.6667 L, ₹166.67) = 2.67 L, ₹266.67
    day = client.post(
        "/api/v1/duty/end",
        headers=h_a,
        json={
            "entry_date": d_ord_str,
            "order_earnings": "150.00",
            "orders_count": 2,
            "hours_worked": "2.00",
            "odometer_start_km": "10100.0",
            "odometer_end_km": "10200.0",
        },
    ).json()
    assert day["fuel"]["confidence"] == "verified"
    assert day["fuel"]["litres"] == "2.67"
    assert day["fuel"]["fuel_used_cost"] == "266.67"
    assert any(o["is_low_pay"] is True and o["id"] == o2["id"] for o in day["orders"])

    inc_an = client.get(f"/api/v1/reports/income-analysis?from={d_ord_str}&to={d_ord_str}", headers=h_a).json()
    assert inc_an["best_time_slot"]["hour"] == 19
    assert inc_an["best_time_slot"]["earnings"] == "120.00"

    # Isolation: user B gets 404 on user A's order
    assert client.get(f"/api/v1/orders/{o1['id']}", headers=h_b).status_code == 404
    assert client.delete(f"/api/v1/orders/{o1['id']}", headers=h_b).status_code == 404


def test_v121_day_entry_only_replaces_edits_and_never_duplicates(client):
    """Day entry only -> day_entry_only (no Missing), edits replace instead of summing, hours > 24 rejected."""
    headers = _auth(client, phone="9876590010")
    d = today_ist().isoformat()

    # Reject impossible hours (> 24)
    bad = client.put(
        f"/api/v1/days/{d}/entry",
        headers=headers,
        json={"order_earnings": "1010.00", "orders_count": 24, "hours_worked": "27.00"},
    )
    assert bad.status_code == 422

    # Save day entry only -> status must be 'day_entry_only', never 'missing'
    up1 = client.put(
        f"/api/v1/days/{d}/entry",
        headers=headers,
        json={
            "order_earnings": "1010.00",
            "orders_count": 24,
            "hours_worked": "8.00",
            "client_id": "11111111-1111-4111-8111-111111111101",
        },
    )
    assert up1.status_code == 200, up1.text
    day1 = up1.json()
    assert day1["earnings"] == "1010.00"
    assert day1["orders_count"] == 24
    assert day1["hours_worked"] == "8.00"
    assert day1["tally"]["status"] == "day_entry_only"
    assert day1["tally"]["action_label"] is None

    # Save 3 more times unchanged -> values never add up
    for i in range(3):
        rep = client.put(
            f"/api/v1/days/{d}/entry",
            headers=headers,
            json={
                "order_earnings": "1010.00",
                "orders_count": 24,
                "hours_worked": "8.00",
                "client_id": f"11111111-1111-4111-8111-11111111110{i + 2}",
            },
        )
        assert rep.status_code == 200
        assert rep.json()["earnings"] == "1010.00"
        assert rep.json()["orders_count"] == 24
        assert len(rep.json()["day_entries"]) == 1

    # Edit to 1200 -> replaces 1010 (never 2210)
    edited = client.put(
        f"/api/v1/days/{d}/entry",
        headers=headers,
        json={"order_earnings": "1200.00", "orders_count": 25, "hours_worked": "9.00"},
    )
    assert edited.status_code == 200
    assert edited.json()["earnings"] == "1200.00"
    assert edited.json()["orders_count"] == 25
    assert edited.json()["hours_worked"] == "9.00"

    # Legacy POST /income on same date replaces rather than creating a second row
    legacy = client.post(
        "/api/v1/income",
        headers=headers,
        json={"entry_date": d, "order_earnings": "1300.00", "orders_count": 26, "hours_worked": "9.50"},
    )
    assert legacy.status_code == 200
    assert legacy.json()["total"] == "1300.00"
    assert client.get(f"/api/v1/income?from={d}&to={d}", headers=headers).json()["total"] == 1

    # resolve-missing is forbidden when no orders are logged
    assert client.post(f"/api/v1/days/{d}/resolve-missing", headers=headers).status_code == 422


def test_v121_orders_only_mismatch_amount_only_and_idempotency(client):
    """Orders only -> running total; both with amount-only diff creates 0-order bulk adjustment idempotently."""
    headers = _auth(client, phone="9876590011")
    d = (today_ist() - timedelta(days=1)).isoformat()

    for p in ("62.00", "48.00", "90.00"):
        assert (
            client.post(
                "/api/v1/orders",
                headers=headers,
                json={"order_date": d, "payout": p, "pickup_km": "1.0", "drop_km": "2.0"},
            ).status_code
            == 201
        )
    only_orders = client.get(f"/api/v1/days/{d}", headers=headers).json()
    assert only_orders["earnings"] == "200.00"
    assert only_orders["orders_count"] == 3
    assert only_orders["tally"]["status"] == "open"

    # Same 3 orders vs day entry of 210.00 (count matches = 3, payout differs by 10.00)
    mismatch = client.put(
        f"/api/v1/days/{d}/entry",
        headers=headers,
        json={"order_earnings": "210.00", "orders_count": 3, "hours_worked": "3.00"},
    ).json()
    assert mismatch["tally"]["status"] == "missing"
    assert mismatch["tally"]["missing_orders_count"] == 0
    assert mismatch["earnings"] == "210.00"

    # Idempotent resolve with client_id creates 1 bulk adjustment (order_count=0)
    cid = "22222222-2222-4222-8222-222222222201"
    r1 = client.post(f"/api/v1/days/{d}/resolve-missing", headers=headers, json={"client_id": cid})
    assert r1.status_code == 200, r1.text
    assert r1.json()["tally"]["status"] == "matched"
    assert r1.json()["earnings"] == "210.00"
    bulk_orders = [o for o in r1.json()["orders"] if o["kind"] == "bulk"]
    assert len(bulk_orders) == 1
    assert bulk_orders[0]["order_count"] == 0
    assert bulk_orders[0]["payout"] == "10.00"

    # Repeating with same client_id returns 200 without duplicating; a second call without missing -> 422
    r2 = client.post(f"/api/v1/days/{d}/resolve-missing", headers=headers, json={"client_id": cid})
    assert r2.status_code == 200
    assert len([o for o in r2.json()["orders"] if o["kind"] == "bulk"]) == 1
    assert client.post(f"/api/v1/days/{d}/resolve-missing", headers=headers).status_code == 422


def test_v121_dismiss_unlinked_petrol_and_cross_endpoint_consistency(client):
    """Dismissed petrol spend disappears from /fuel/unlinked while staying in spends/reports; totals match across Home, Day, Report."""
    headers = _auth(client, phone="9876590012")
    d = today_ist().isoformat()

    petrol = client.post(
        "/api/v1/spends",
        headers=headers,
        json={"entry_date": d, "amount": "250.00", "category": "petrol", "note": "Quick fill"},
    )
    assert petrol.status_code == 201
    spend_id = petrol.json()["id"]
    assert client.get("/api/v1/fuel/unlinked", headers=headers).json()["total"] == 1

    dismiss = client.post(f"/api/v1/spends/{spend_id}/dismiss-fuel", headers=headers)
    assert dismiss.status_code == 204
    assert client.get("/api/v1/fuel/unlinked", headers=headers).json()["total"] == 0

    client.put(
        f"/api/v1/days/{d}/entry",
        headers=headers,
        json={
            "order_earnings": "800.00",
            "incentive": "100.00",
            "tips": "50.00",
            "orders_count": 10,
            "hours_worked": "5.00",
            "odometer_start_km": "5000.0",
            "odometer_end_km": "5050.0",
        },
    )

    home = client.get(f"/api/v1/home?period=today&metric=earnings&date={d}", headers=headers).json()
    day = client.get(f"/api/v1/days/{d}", headers=headers).json()
    rep = client.get(f"/api/v1/reports/summary?from={d}&to={d}", headers=headers).json()

    assert home["earned"] == day["earnings"] == rep["income"]["total"] == "950.00"
    assert home["spent"] == day["spend"] == rep["spend_total"] == "250.00"
    assert rep["fuel"]["petrol_bought"] == "250.00"
    assert home["today_orders_count"] == day["orders_count"] == rep["orders_count"] == 10
    assert home["today_per_order"] == day["per_order"] == rep["per_order"] == "95.00"
    assert home["today_tally_status"] == "day_entry_only"
    assert home["today_earnings_source"] == "day_entry"


def test_multi_order_single_double_triple_tally_order_mix_and_edit(client):
    """Part A tests: double trip math, total km mode, 3-order tally match, order mix, and editing order_count."""
    headers = _auth(client, phone="9876590020")
    d = today_ist().isoformat()

    # Bounds checks: order_count > 3, payout > 3000, pickup > 30, drop > 80 rejected
    for bad_payload in [
        {"order_date": d, "payout": "100.00", "order_count": 4},
        {"order_date": d, "payout": "3100.00", "order_count": 3},
        {"order_date": d, "payout": "100.00", "pickup_km": "31.0"},
        {"order_date": d, "payout": "100.00", "drop_km": "81.0"},
    ]:
        assert client.post("/api/v1/orders", headers=headers, json=bad_payload).status_code == 422

    # 1. Double trip: ₹118, pickup 1.8, drop 5.6 => 2 orders, ₹59/order, 7.4 km, ₹15.95/km
    r_double = client.post(
        "/api/v1/orders",
        headers=headers,
        json={
            "order_date": d,
            "payout": "118.00",
            "pickup_km": "1.8",
            "drop_km": "5.6",
            "order_count": 2,
            "km_mode": "split",
        },
    )
    assert r_double.status_code == 201, r_double.text
    dbl = r_double.json()
    assert dbl["order_count"] == 2
    assert dbl["km_mode"] == "split"
    assert dbl["per_order"] == "59.00"
    assert dbl["order_km"] == "7.4"
    assert dbl["pay_per_km"] == "15.95"

    # 2. Single trip using Total km mode (₹40, pickup 2 ignored -> 0.0, drop 5.0)
    r_single = client.post(
        "/api/v1/orders",
        headers=headers,
        json={
            "order_date": d,
            "payout": "40.00",
            "pickup_km": "2.0",
            "drop_km": "5.0",
            "order_count": 1,
            "km_mode": "total",
        },
    )
    assert r_single.status_code == 201, r_single.text
    sng = r_single.json()
    assert sng["km_mode"] == "total"
    assert sng["pickup_km"] == "0.0"
    assert sng["drop_km"] == "5.0"
    assert sng["order_km"] == "5.0"
    assert sng["per_order"] == "40.00"

    # 3. Close day entry for 3 orders & ₹158 -> Matched!
    day = client.put(
        f"/api/v1/days/{d}/entry",
        headers=headers,
        json={"order_earnings": "158.00", "orders_count": 3, "hours_worked": "3.00"},
    ).json()
    assert day["orders_count"] == 3
    assert day["tally"]["orders_count_sum"] == 3
    assert day["tally"]["status"] == "matched"

    # 4. Income analysis Order Mix: 50% Single (₹40/trip, ₹40/ord, ₹8/km), 50% Double (₹118/trip, ₹59/ord, ₹15.95/km)
    an = client.get(f"/api/v1/reports/income-analysis?period=week&date={d}", headers=headers).json()
    assert len(an["order_mix"]) == 2
    by_cnt = {m["order_count"]: m for m in an["order_mix"]}
    assert by_cnt[1]["share_percent"] == "50.00"
    assert by_cnt[1]["avg_payout_per_order"] == "40.00"
    assert by_cnt[2]["trips_count"] == 1
    assert by_cnt[2]["orders_count"] == 2
    assert by_cnt[2]["avg_payout_per_trip"] == "118.00"
    assert by_cnt[2]["avg_payout_per_order"] == "59.00"
    assert by_cnt[2]["avg_pay_per_km"] == "15.95"
    assert "Double orders pay ₹59 per order versus ₹40 for singles" == an["order_mix_insight"]

    # 5. Editing the double trip to a single order updates tally & order mix cleanly (never duplicates)
    upd = client.put(
        f"/api/v1/orders/{dbl['id']}",
        headers=headers,
        json={"order_count": 1},
    )
    assert upd.status_code == 200
    assert upd.json()["per_order"] == "118.00"
    day_after = client.get(f"/api/v1/days/{d}", headers=headers).json()
    assert day_after["tally"]["orders_count_sum"] == 2
    assert day_after["tally"]["status"] == "missing"
    an_after = client.get(f"/api/v1/reports/income-analysis?period=week&date={d}", headers=headers).json()
    assert len(an_after["order_mix"]) == 1
    assert an_after["order_mix"][0]["order_count"] == 1
    assert an_after["order_mix"][0]["orders_count"] == 2
