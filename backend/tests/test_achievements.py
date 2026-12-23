import uuid
from datetime import date, timedelta
from decimal import Decimal

from fastapi.testclient import TestClient


def _register_and_auth(client: TestClient, phone: str = "9876543210") -> tuple[dict[str, str], dict]:
    resp = client.post(
        "/api/v1/auth/register",
        json={
            "name": "Kiran Rider",
            "phone": phone,
            "password": "password123",
            "zomato_id": "ZOM9001",
        },
    )
    assert resp.status_code == 201
    data = resp.json()
    return {"Authorization": f"Bearer {data['access_token']}"}, data


def test_achievements_goal_records_streaks_volume_and_seen_isolation(client: TestClient) -> None:
    headers, _ = _register_and_auth(client, "9876543211")
    other_headers, _ = _register_and_auth(client, "9876543212")

    # Initial state: all 24 catalog entries returned, none unlocked
    res0 = client.get("/api/v1/achievements", headers=headers)
    assert res0.status_code == 200
    items0 = res0.json()
    assert len(items0) == 24
    assert all(not row["unlocked"] for row in items0)

    # Recreate cleanly using split payout across two orders so every order > 0 and tally matches.
    headers2, _ = _register_and_auth(client, "9876543213")
    client.put("/api/v1/me", json={"daily_goal": "1000.00"}, headers=headers2)

    base = date(2026, 11, 27)  # Crosses Nov->Dec month boundary and week boundary cleanly!
    for i in range(8):
        d = base + timedelta(days=i)
        day_earn = Decimal("900.00") + Decimal(i * 60)  # Nov=3960 (4d), Dec=4920 (4d) >= best month
        first_part = Decimal("300.00")
        second_part = day_earn - first_part
        # Put 15 orders per day (total 120), hours 4.0 -> escalating /hr, and 75km -> 600 km
        client.post(
            "/api/v1/orders",
            json={
                "order_date": d.isoformat(),
                "payout": str(first_part),
                "tip": "0.00",
                "pickup_km": "5.0",
                "drop_km": "10.0",
                "order_count": 3,
                "kind": "delivered",
                "client_id": str(uuid.uuid4()),
            },
            headers=headers2,
        )
        client.post(
            "/api/v1/orders",
            json={
                "order_date": d.isoformat(),
                "payout": str(second_part),
                "tip": "0.00",
                "pickup_km": "10.0",
                "drop_km": "20.0",
                "order_count": 12,
                "kind": "bulk",
                "client_id": str(uuid.uuid4()),
            },
            headers=headers2,
        )
        odo_start = Decimal("1000.0") + Decimal(i * 100)
        odo_end = odo_start + Decimal("75.0")
        res_day = client.put(
            f"/api/v1/days/{d.isoformat()}/entry",
            json={
                "order_earnings": str(day_earn),
                "incentive": "0.00",
                "tips": "0.00",
                "orders_count": 15,
                "hours_worked": "4.00",
                "odometer_start_km": str(odo_start),
                "odometer_end_km": str(odo_end),
                "client_id": str(uuid.uuid4()),
            },
            headers=headers2,
        )
        assert res_day.status_code == 200
        assert res_day.json()["tally"]["status"] == "matched"

    # Fuel efficiency best_mileage rule: baseline + segment1 (45 km/l) + segment2 (50 km/l)
    for odo, lit, amt, d_off in [
        ("1000.0", "2.00", "200.00", 0),
        ("1090.0", "2.00", "200.00", 1),
        ("1190.0", "2.00", "200.00", 2),
    ]:
        f_resp = client.post(
            "/api/v1/fuel-logs",
            json={
                "log_date": (base + timedelta(days=d_off)).isoformat(),
                "odometer_km": odo,
                "litres": lit,
                "price_per_litre": "100.00",
                "amount": amt,
                "is_full_tank": True,
                "client_id": str(uuid.uuid4()),
            },
            headers=headers2,
        )
        assert f_resp.status_code == 201

    all_ach = client.get("/api/v1/achievements", headers=headers2).json()
    unlocked_keys = {a["key"]: a for a in all_ach if a["unlocked"]}

    expected_keys = {
        "daily_goal_reached",
        "daily_goal_20_plus",
        "best_day_ever",
        "best_week_ever",
        "best_month_ever",
        "best_per_hour",
        "best_mileage",
        "first_week_rider",
        "streak_3_days",
        "streak_7_days",
        "tally_matched_streak_5",
        "orders_100",
        "km_500",
    }
    assert expected_keys.issubset(unlocked_keys.keys())

    # Targets milestones: 25%, 50%, 75%, 100%, target_completed, loan_emi_cleared
    t_resp = client.post(
        "/api/v1/targets",
        json={"name": "Bike EMI", "type": "emi", "total_amount": "1000.00"},
        headers=headers2,
    )
    assert t_resp.status_code == 201
    tid = t_resp.json()["id"]

    c_resp = client.post(
        f"/api/v1/targets/{tid}/contributions",
        json={
            "amount": "1000.00",
            "contribution_date": base.isoformat(),
            "client_id": str(uuid.uuid4()),
        },
        headers=headers2,
    )
    assert c_resp.status_code == 201

    pending = client.get("/api/v1/achievements/pending", headers=headers2).json()
    pending_keys = {p["key"] for p in pending}
    assert {
        "target_25",
        "target_50",
        "target_75",
        "target_100",
        "target_completed",
        "loan_emi_cleared",
    }.issubset(pending_keys)

    # Mark first pending as seen; ensure another user gets 404 on it
    first_id = pending[0]["id"]
    unauth_seen = client.post(f"/api/v1/achievements/{first_id}/seen", headers=other_headers)
    assert unauth_seen.status_code == 404

    ok_seen = client.post(f"/api/v1/achievements/{first_id}/seen", headers=headers2)
    assert ok_seen.status_code == 200
    assert ok_seen.json()["seen_at"] is not None

    pending_after = client.get("/api/v1/achievements/pending", headers=headers2).json()
    assert all(p["id"] != first_id for p in pending_after)

    # Repeat evaluation is idempotent (no duplicate unlock or unseen reset)
    all_after = client.get("/api/v1/achievements", headers=headers2).json()
    matched_after = [a for a in all_after if a["id"] == first_id]
    assert len(matched_after) == 1
    assert matched_after[0]["seen_at"] is not None
