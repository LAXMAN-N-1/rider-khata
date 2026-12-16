from datetime import date, timedelta
from decimal import Decimal

from app.core.constants import today_ist


def _auth_header(client, phone: str = "9876543210", name: str = "Fuel Rider") -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register",
        json={
            "name": name,
            "phone": phone,
            "password": "password123",
            "zomato_id": "ZOM-FUEL-1",
        },
    )
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def test_hand_calculated_full_tank_and_partial_fills(client):
    """Verify Acceptance Check 10: 10000 baseline, 10150 3.5L full, 10300 2L partial, 10420 2.5L full."""
    headers = _auth_header(client)
    today = today_ist()
    d0 = (today - timedelta(days=9)).isoformat()
    d1 = (today - timedelta(days=6)).isoformat()
    d2 = (today - timedelta(days=3)).isoformat()
    d3 = today.isoformat()

    # Log 1: 10000 km, 5.0 L @ 100 = 500 (baseline)
    r1 = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": d0,
            "odometer_km": "10000.0",
            "litres": "5.00",
            "price_per_litre": "100.00",
            "amount": "500.00",
            "is_full_tank": True,
        },
    )
    assert r1.status_code == 201, r1.text
    assert r1.json()["mileage_km_per_l"] is None

    # Log 2: 10150 km, 3.5 L @ 100 = 350 full -> 150 / 3.5 = 42.9 km/l
    r2 = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": d1,
            "odometer_km": "10150.0",
            "litres": "3.50",
            "price_per_litre": "100.00",
            "amount": "350.00",
            "is_full_tank": True,
        },
    )
    assert r2.status_code == 201, r2.text
    assert r2.json()["mileage_km_per_l"] == "42.9"
    assert r2.json()["distance_since_last_fill_km"] == "150.0"

    # Log 3: 10300 km, 2.0 L @ 100 = 200 PARTIAL (no segment yet)
    r3 = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": d2,
            "odometer_km": "10300.0",
            "litres": "2.00",
            "price_per_litre": "100.00",
            "amount": "200.00",
            "is_full_tank": False,
        },
    )
    assert r3.status_code == 201, r3.text
    assert r3.json()["mileage_km_per_l"] is None

    # Log 4: 10420 km, 2.5 L @ 100 = 250 full -> (10420 - 10150) / (2.0 + 2.5) = 270 / 4.5 = 60.0 km/l
    r4 = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": d3,
            "odometer_km": "10420.0",
            "litres": "2.50",
            "price_per_litre": "100.00",
            "amount": "250.00",
            "is_full_tank": True,
        },
    )
    assert r4.status_code == 201, r4.text
    data4 = r4.json()
    assert data4["mileage_km_per_l"] == "60.0"
    assert data4["segment_distance_km"] == "270.0"
    assert data4["segment_litres"] == "4.50"

    # Summary: lifetime weighted average = 420 / 8.0 = 52.5 km/l
    summary = client.get("/api/v1/fuel/summary?period=all", headers=headers)
    assert summary.status_code == 200, summary.text
    s = summary.json()
    assert s["lifetime_avg_mileage"] == "52.5"
    assert s["best_mileage"] == "60.0"
    assert s["worst_mileage"] == "42.9"
    assert s["last_fill_mileage"] == "60.0"
    assert s["last_fill_vs_avg_delta"] == "7.5"
    assert s["total_fills_count"] == 4
    assert s["valid_segments_count"] == 2

    series = client.get("/api/v1/fuel/mileage?period=all", headers=headers)
    assert series.status_code == 200
    assert len(series.json()["points"]) == 2
    assert series.json()["lifetime_avg_mileage"] == "52.5"


def test_spend_sync_edit_delete_restore_and_single_spend_guarantee(client):
    """Creating a fuel log creates exactly one Petrol spend; editing/deleting/restoring either syncs both."""
    headers = _auth_header(client, phone="9876500001")
    today = today_ist().isoformat()

    res = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": today,
            "odometer_km": "5000.0",
            "litres": "2.50",
            "price_per_litre": "100.00",
            "amount": "250.00",
            "is_full_tank": True,
            "pump": "IndianOil",
        },
    )
    assert res.status_code == 201
    log = res.json()
    spend_id = log["spend_entry_id"]
    assert spend_id is not None

    # Only ONE spend created
    spends = client.get("/api/v1/spends", headers=headers).json()
    assert spends["total"] == 1
    assert spends["items"][0]["id"] == spend_id
    assert spends["items"][0]["fuel_log_id"] == log["id"]
    assert spends["items"][0]["amount"] == "250.00"

    # Editing spend amount updates linked fuel log amount & litres
    upd_spend = client.put(
        f"/api/v1/spends/{spend_id}",
        headers=headers,
        json={"amount": "300.00", "note": "Updated receipt"},
    )
    assert upd_spend.status_code == 200
    log_after = client.get(f"/api/v1/fuel-logs/{log['id']}", headers=headers).json()
    assert log_after["amount"] == "300.00"
    assert log_after["litres"] == "3.00"
    assert log_after["note"] == "Updated receipt"

    # Deleting fuel log soft-deletes linked spend too; restoring fuel log restores both
    del_res = client.delete(f"/api/v1/fuel-logs/{log['id']}", headers=headers)
    assert del_res.status_code == 204
    assert client.get("/api/v1/spends", headers=headers).json()["total"] == 0
    assert client.get("/api/v1/fuel-logs", headers=headers).json()["total"] == 0

    rest_res = client.post(f"/api/v1/fuel-logs/{log['id']}/restore", headers=headers)
    assert rest_res.status_code == 200
    assert client.get("/api/v1/spends", headers=headers).json()["total"] == 1

    # Deleting via spends API also soft-deletes fuel log; restore via spends restores both
    del_spend = client.delete(f"/api/v1/spends/{spend_id}", headers=headers)
    assert del_spend.status_code == 204
    assert client.get("/api/v1/fuel-logs", headers=headers).json()["total"] == 0

    rest_spend = client.post(f"/api/v1/spends/{spend_id}/restore", headers=headers)
    assert rest_spend.status_code == 200
    assert client.get("/api/v1/fuel-logs", headers=headers).json()["total"] == 1


def test_odometer_reset_suspicious_confirm_and_missed_fill(client):
    """Test odometer reset chains, suspicious <10 / >120 km/l confirmation, and 2.5x tank missed fill flag."""
    headers = _auth_header(client, phone="9876500002")
    today = today_ist()

    # Set tank capacity to 10L
    v_res = client.put(
        "/api/v1/vehicle",
        headers=headers,
        json={"name": "Activa 6G", "tank_capacity_l": "10.00", "initial_odometer_km": "1000.0"},
    )
    assert v_res.status_code == 200
    assert v_res.json()["tank_capacity_l"] == "10.00"

    # Baseline 1000 km -> 1400 km (10L = 40.0 km/l valid)
    client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": (today - timedelta(days=10)).isoformat(),
            "odometer_km": "1000.0",
            "litres": "5.00",
            "price_per_litre": "100.00",
            "amount": "500.00",
        },
    )
    client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": (today - timedelta(days=8)).isoformat(),
            "odometer_km": "1400.0",
            "litres": "10.00",
            "price_per_litre": "100.00",
            "amount": "1000.00",
        },
    )

    # Reject non-reset lower odometer
    bad_odo = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": (today - timedelta(days=6)).isoformat(),
            "odometer_km": "50.0",
            "litres": "3.00",
            "price_per_litre": "100.00",
            "amount": "300.00",
        },
    )
    assert bad_odo.status_code == 422

    # Allow lower odometer when odometer_reset=True (starts new chain!)
    r_reset = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": (today - timedelta(days=5)).isoformat(),
            "odometer_km": "10.0",
            "litres": "5.00",
            "price_per_litre": "100.00",
            "amount": "500.00",
            "odometer_reset": True,
        },
    )
    assert r_reset.status_code == 201

    # Chain 2 next fill: 10 -> 1300 km with 10 L = 129.0 km/l (>120 suspicious, also >2.5*10*40=1000 missed fill!)
    r_susp = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": (today - timedelta(days=2)).isoformat(),
            "odometer_km": "1300.0",
            "litres": "10.00",
            "price_per_litre": "100.00",
            "amount": "1000.00",
        },
    )
    assert r_susp.status_code == 201
    assert r_susp.json()["is_suspicious"] is True

    # Excluded from lifetime average (stays 40.0) until confirmed
    s1 = client.get("/api/v1/fuel/summary?period=all", headers=headers).json()
    assert s1["lifetime_avg_mileage"] == "40.0"

    # Confirm suspicious log -> now included in weighted average: (400+1290)/20 = 84.5
    c_res = client.post(f"/api/v1/fuel-logs/{r_susp.json()['id']}/confirm", headers=headers)
    assert c_res.status_code == 200
    assert c_res.json()["is_suspicious"] is False
    s2 = client.get("/api/v1/fuel/summary?period=all", headers=headers).json()
    assert s2["lifetime_avg_mileage"] == "84.5"


def test_user_isolation_idempotency_phase2_estimate_and_reports(client):
    """Verify idempotent client_id, 404 isolation, daily km spread, /fuel/estimate, /dashboard/today, and /reports/summary."""
    headers_a = _auth_header(client, phone="9876500003", name="Rider A")
    headers_b = _auth_header(client, phone="9876500004", name="Rider B")
    today = today_ist()

    client.put("/api/v1/vehicle", headers=headers_a, json={"tank_capacity_l": "10.00"})
    cid = "11111111-1111-4111-8111-111111111111"

    l1 = client.post(
        "/api/v1/fuel-logs",
        headers=headers_a,
        json={
            "log_date": (today - timedelta(days=3)).isoformat(),
            "odometer_km": "2000.0",
            "litres": "5.00",
            "price_per_litre": "100.00",
            "amount": "500.00",
            "client_id": cid,
        },
    )
    assert l1.status_code == 201
    # Replay idempotency -> 200 same id
    l1_replay = client.post(
        "/api/v1/fuel-logs",
        headers=headers_a,
        json={
            "log_date": (today - timedelta(days=3)).isoformat(),
            "odometer_km": "2000.0",
            "litres": "5.00",
            "price_per_litre": "100.00",
            "amount": "500.00",
            "client_id": cid,
        },
    )
    assert l1_replay.status_code == 200
    assert l1_replay.json()["id"] == l1.json()["id"]

    # Second fill today: +200 km with 5L => 40.0 km/l, cost/km = 2.50
    l2 = client.post(
        "/api/v1/fuel-logs",
        headers=headers_a,
        json={
            "log_date": today.isoformat(),
            "odometer_km": "2200.0",
            "litres": "5.00",
            "price_per_litre": "100.00",
            "amount": "500.00",
        },
    )
    assert l2.status_code == 201

    # Daily odometer update +100 km after full fill (2300 km) -> 2.5L used -> ~7.5L left -> ~300 km range
    rd = client.post(
        "/api/v1/odometer-readings",
        headers=headers_a,
        json={"reading_date": today.isoformat(), "odometer_km": "2300.0"},
    )
    assert rd.status_code == 201

    est = client.get("/api/v1/fuel/estimate", headers=headers_a).json()
    assert Decimal(est["estimated_fuel_left_l"]) == Decimal("7.50")
    assert Decimal(est["estimated_range_km"]) == Decimal("300.0")
    assert est["low_range_warning"] is False

    # Income today -> dashboard & report include fuel metrics
    client.post(
        "/api/v1/income",
        headers=headers_a,
        json={
            "entry_date": today.isoformat(),
            "order_earnings": "1200.00",
            "incentive": "0.00",
            "tips": "0.00",
            "orders_count": 12,
            "hours_worked": "6.00",
        },
    )
    dash = client.get(f"/api/v1/dashboard/today?date={today.isoformat()}", headers=headers_a).json()
    assert dash["fuel"]["last_mileage"] == "40.0"
    assert dash["fuel"]["average_mileage"] == "40.0"
    assert dash["fuel"]["km_since_last_fill"] == "100.0"

    rep = client.get(f"/api/v1/reports/summary?period=week&date={today.isoformat()}", headers=headers_a).json()
    assert rep["fuel"]["average_mileage"] == "40.0"
    assert rep["fuel"]["earnings_per_km"] is not None

    # Isolation: user B cannot access user A's fuel log
    assert client.get(f"/api/v1/fuel-logs/{l1.json()['id']}", headers=headers_b).status_code == 404
    assert client.delete(f"/api/v1/fuel-logs/{l1.json()['id']}", headers=headers_b).status_code == 404
    assert client.get("/api/v1/fuel-logs", headers=headers_b).json()["total"] == 0


def test_fuel_amount_mismatch_rejected(client):
    headers = _auth_header(client, phone="9876500005")
    res = client.post(
        "/api/v1/fuel-logs",
        headers=headers,
        json={
            "log_date": date.today().isoformat(),
            "odometer_km": "100.0",
            "litres": "5.00",
            "price_per_litre": "100.00",
            "amount": "600.00",
        },
    )
    assert res.status_code == 422
