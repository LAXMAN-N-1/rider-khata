from datetime import timedelta

from fastapi.testclient import TestClient

from app.core.constants import today_ist


def _auth_headers(client: TestClient, phone: str) -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register",
        json={
            "name": f"Rider {phone[-4:]}",
            "phone": phone,
            "password": "password1",
            "zomato_id": f"ZOM{phone[-4:]}",
        },
    )
    assert res.status_code == 201
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def test_reports_empty_zero_divisors_return_null(client: TestClient) -> None:
    headers = _auth_headers(client, "9876550001")
    today = today_ist().isoformat()

    summary = client.get(f"/api/v1/reports/summary?period=week&date={today}", headers=headers)
    assert summary.status_code == 200
    body = summary.json()
    assert body["income"]["total"] == "0.00"
    assert body["spend_total"] == "0.00"
    assert body["net_profit"] == "0.00"
    assert body["per_order"] is None
    assert body["per_hour"] is None
    assert body["best_day"] is None
    assert body["top_spend_category"] is None
    assert body["change_vs_previous"]["income_percent"] is None

    inc = client.get(f"/api/v1/reports/income-analysis?period=week&date={today}", headers=headers)
    assert inc.status_code == 200
    assert len(inc.json()["daily_series"]) == 7
    assert inc.json()["best_weekday"] is None
    assert inc.json()["per_order"] is None

    spd = client.get(f"/api/v1/reports/spend-analysis?period=week&date={today}", headers=headers)
    assert spd.status_code == 200
    assert spd.json()["total"] == "0.00"
    assert spd.json()["categories"] == []
    assert len(spd.json()["daily_series"]) == 7


def test_reports_hand_calculated_week_comparison_and_insights(client: TestClient) -> None:
    headers = _auth_headers(client, "9876550002")
    today = today_ist()
    # Pick current calendar week Monday as anchor so all week days are <= today
    curr_mon = today - timedelta(days=today.weekday())
    prev_mon = curr_mon - timedelta(days=7)

    # Previous week (prev_mon): income 1000, spend 200 petrol -> net 800
    assert (
        client.post(
            "/api/v1/income",
            headers=headers,
            json={
                "entry_date": prev_mon.isoformat(),
                "order_earnings": 800,
                "incentive": 200,
                "tips": 0,
                "orders_count": 10,
                "hours_worked": 5,
            },
        ).status_code
        == 201
    )
    assert (
        client.post(
            "/api/v1/spends",
            headers=headers,
            json={"entry_date": prev_mon.isoformat(), "amount": 200, "category": "petrol"},
        ).status_code
        == 201
    )

    # Current week (curr_mon): two shifts on curr_mon totaling 1500 (orders=15, hours=10)
    # -> per_order = 100.00, per_hour = 150.00
    # Spends: 300 petrol (+50% vs last week!), 100 food -> total 400 -> net 1100
    # Income change: (1500 - 1000)/1000 = +50.00%
    # Spend change: (400 - 200)/200 = +100.00%
    # Net change: (1100 - 800)/800 = +37.50%
    assert (
        client.post(
            "/api/v1/income",
            headers=headers,
            json={
                "entry_date": curr_mon.isoformat(),
                "order_earnings": 700,
                "incentive": 100,
                "tips": 50,
                "orders_count": 8,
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
                "entry_date": curr_mon.isoformat(),
                "order_earnings": 550,
                "incentive": 100,
                "tips": 0,
                "orders_count": 7,
                "hours_worked": 5,
            },
        ).status_code
        == 201
    )
    assert (
        client.post(
            "/api/v1/spends",
            headers=headers,
            json={"entry_date": curr_mon.isoformat(), "amount": 300, "category": "petrol"},
        ).status_code
        == 201
    )
    assert (
        client.post(
            "/api/v1/spends",
            headers=headers,
            json={"entry_date": curr_mon.isoformat(), "amount": 100, "category": "food"},
        ).status_code
        == 201
    )

    # Target contribution in current week: ₹250
    t = client.post(
        "/api/v1/targets",
        headers=headers,
        json={"name": "Savings", "type": "savings", "total_amount": 5000},
    ).json()
    assert (
        client.post(
            f"/api/v1/targets/{t['id']}/contributions",
            headers=headers,
            json={"amount": 250, "contribution_date": curr_mon.isoformat()},
        ).status_code
        == 201
    )

    summary = client.get(
        f"/api/v1/reports/summary?period=week&date={curr_mon.isoformat()}",
        headers=headers,
    )
    assert summary.status_code == 200
    s = summary.json()
    assert s["from_date"] == curr_mon.isoformat()
    assert s["to_date"] == (curr_mon + timedelta(days=6)).isoformat()
    assert s["income"]["total"] == "1500.00"
    assert s["spend_total"] == "400.00"
    assert s["net_profit"] == "1100.00"
    assert s["contributions_total"] == "250.00"
    assert s["orders_count"] == 15
    assert s["hours_worked"] == "10.00"
    assert s["per_order"] == "100.00"
    assert s["per_hour"] == "150.00"
    assert s["best_day"] == {"date": curr_mon.isoformat(), "income": "1500.00"}
    assert s["top_spend_category"]["category"] == "petrol"
    assert s["top_spend_category"]["category_name"] == "Petrol"
    assert s["top_spend_category"]["amount"] == "300.00"
    assert s["top_spend_category"]["percent"] == "75.00"
    assert s["change_vs_previous"] == {
        "income_percent": "50.00",
        "spend_percent": "100.00",
        "net_percent": "37.50",
    }
    insight_codes = {i["code"]: i["title"] for i in s["insights"]}
    assert insight_codes["category_trend"] == "Petrol is up 50% vs last week"
    # Less than 21 days of history -> best_weekday insight stays hidden
    assert "best_weekday" not in insight_codes

    inc_analysis = client.get(
        f"/api/v1/reports/income-analysis?period=week&date={curr_mon.isoformat()}",
        headers=headers,
    ).json()
    assert inc_analysis["split_percentages"] == {
        "order_earnings": "83.33",
        "incentive": "13.33",
        "tips": "3.33",
    }
    # Two Mondays logged (1000 and 1500) -> avg 1250.00
    assert inc_analysis["best_weekday"] == {
        "weekday": 0,
        "weekday_name": "Monday",
        "average_income": "1250.00",
        "days_logged": 2,
    }

    spd_analysis = client.get(
        f"/api/v1/reports/spend-analysis?period=week&date={curr_mon.isoformat()}",
        headers=headers,
    ).json()
    assert spd_analysis["total"] == "400.00"
    assert [(c["category"], c["amount"], c["percent"], c["category_name"]) for c in spd_analysis["categories"]] == [
        ("petrol", "300.00", "75.00", "Petrol"),
        ("food", "100.00", "25.00", "Food"),
    ]
    assert spd_analysis["change_percent"] == "100.00"


def test_reports_month_period_and_user_isolation(client: TestClient) -> None:
    headers_a = _auth_headers(client, "9876550003")
    headers_b = _auth_headers(client, "9876550004")
    today = today_ist()
    month_start = today.replace(day=1)

    assert (
        client.post(
            "/api/v1/income",
            headers=headers_a,
            json={"entry_date": month_start.isoformat(), "order_earnings": 2000},
        ).status_code
        == 201
    )

    rep_a = client.get(
        f"/api/v1/reports/summary?period=month&date={today.isoformat()}",
        headers=headers_a,
    ).json()
    rep_b = client.get(
        f"/api/v1/reports/summary?period=month&date={today.isoformat()}",
        headers=headers_b,
    ).json()

    assert rep_a["income"]["total"] == "2000.00"
    assert any(i["code"] == "monthly_pace" for i in rep_a["insights"])
    assert rep_b["income"]["total"] == "0.00"
