from datetime import timedelta

from fastapi.testclient import TestClient

from app.core.constants import today_ist


def _auth_headers(client: TestClient, phone: str) -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register",
        json={
            "name": "Ravi",
            "phone": phone,
            "password": "password1",
            "zomato_id": "ZOM555",
        },
    )
    assert res.status_code == 201
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def test_dashboard_today_empty_state(client: TestClient) -> None:
    headers = _auth_headers(client, "9876530001")
    res = client.get("/api/v1/dashboard/today", headers=headers)
    assert res.status_code == 200
    body = res.json()
    assert isinstance(body["today_income"]["total"], str)
    assert isinstance(body["today_spend"], str)
    assert body["today_income"]["total"] == "0.00"
    assert body["today_spend"] == "0.00"
    assert body["net_profit"] == "0.00"
    assert body["keep_percent"] == "0.00"
    assert body["daily_goal"] == "1000.00"
    assert body["goal_progress_percent"] == "0.00"
    assert body["goal_reached"] is False
    assert body["recent_spends"] == []


def test_dashboard_today_calculations_and_last_7_days(client: TestClient) -> None:
    headers = _auth_headers(client, "9876530002")
    today = today_ist()

    # Two shifts today: (500+100+50=650) + (350+50+0=400) => 1050 total (goal 1000 reached!)
    assert (
        client.post(
            "/api/v1/income",
            headers=headers,
            json={
                "entry_date": today.isoformat(),
                "order_earnings": 500,
                "incentive": 100,
                "tips": 50,
                "orders_count": 10,
                "hours_worked": 5,
            },
        ).status_code
        == 201
    )
    assert (
        client.post(
            "/api/v1/income",
            headers=headers,
            json={
                "entry_date": today.isoformat(),
                "order_earnings": 350,
                "incentive": 50,
                "tips": 0,
                "orders_count": 8,
                "hours_worked": 4,
            },
        ).status_code
        == 201
    )

    # Income 6 days ago (inside rolling 7-day window: today-6 .. today)
    assert (
        client.post(
            "/api/v1/income",
            headers=headers,
            json={"entry_date": (today - timedelta(days=6)).isoformat(), "order_earnings": 700},
        ).status_code
        == 201
    )
    # Income 7 days ago (outside rolling 7-day window)
    assert (
        client.post(
            "/api/v1/income",
            headers=headers,
            json={"entry_date": (today - timedelta(days=7)).isoformat(), "order_earnings": 900},
        ).status_code
        == 201
    )

    # Spends today: 250 + 50 = 300; plus 3 older spends inside window, 1 outside
    for amt, days_ago in [(250, 0), (50, 0), (100, 1), (40, 2), (20, 3), (500, 8)]:
        assert (
            client.post(
                "/api/v1/spends",
                headers=headers,
                json={
                    "entry_date": (today - timedelta(days=days_ago)).isoformat(),
                    "amount": amt,
                    "category": "petrol",
                },
            ).status_code
            == 201
        )

    # Create and soft-delete a spend today; must be excluded from dashboard totals
    deleted_spend = client.post(
        "/api/v1/spends",
        headers=headers,
        json={"entry_date": today.isoformat(), "amount": 999, "category": "other"},
    )
    assert deleted_spend.status_code == 201
    assert client.delete(f"/api/v1/spends/{deleted_spend.json()['id']}", headers=headers).status_code == 204

    res = client.get(f"/api/v1/dashboard/today?date={today.isoformat()}", headers=headers)
    assert res.status_code == 200
    data = res.json()

    assert data["today_income"]["order_earnings"] == "850.00"
    assert data["today_income"]["incentive"] == "150.00"
    assert data["today_income"]["tips"] == "50.00"
    assert data["today_income"]["total"] == "1050.00"
    assert data["today_income"]["orders_count"] == 18
    assert data["today_income"]["hours_worked"] == "9.00"

    assert data["today_spend"] == "300.00"
    # Net = 1050 - 300 = 750; Keep% = 750 / 1050 * 100 = 71.43%
    assert data["net_profit"] == "750.00"
    assert data["keep_percent"] == "71.43"
    # Goal = 1000, earned 1050 -> capped at 100.00, goal_reached True
    assert data["goal_progress_percent"] == "100.00"
    assert data["goal_reached"] is True

    # Rolling 7-day totals: income = 1050 + 700 = 1750; spend = 300 + 100 + 40 + 20 = 460
    assert data["last_7_days"]["income"] == "1750.00"
    assert data["last_7_days"]["spend"] == "460.00"
    assert len(data["recent_spends"]) == 5
