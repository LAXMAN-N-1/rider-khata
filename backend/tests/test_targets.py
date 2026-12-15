import uuid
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


def test_target_creation_high_cap_and_deadline_rules(client: TestClient) -> None:
    headers = _auth_headers(client, "9876540001")
    today = today_ist()

    # Supports large bike/loan targets up to ₹50,00,000
    bike_loan = client.post(
        "/api/v1/targets",
        headers=headers,
        json={
            "name": "Bike Loan",
            "type": "loan",
            "total_amount": 150000,
            "deadline": (today + timedelta(days=10)).isoformat(),
        },
    )
    assert bike_loan.status_code == 201
    body = bike_loan.json()
    assert body["total_amount"] == "150000.00"
    assert body["paid"] == "0.00"
    assert body["remaining"] == "150000.00"
    assert body["daily_needed"] == "15000.00"
    assert body["estimated_finish_date"] is None
    assert body["status"] == "active"

    # Above ₹50,00,000 rejected
    too_big = client.post(
        "/api/v1/targets",
        headers=headers,
        json={"name": "Too Big", "type": "loan", "total_amount": 5000001},
    )
    assert too_big.status_code == 422

    # Past deadline rejected on create, allowed on edit
    past_create = client.post(
        "/api/v1/targets",
        headers=headers,
        json={
            "name": "Past",
            "type": "savings",
            "total_amount": 5000,
            "deadline": (today - timedelta(days=1)).isoformat(),
        },
    )
    assert past_create.status_code == 422

    past_edit = client.put(
        f"/api/v1/targets/{body['id']}",
        headers=headers,
        json={"deadline": (today - timedelta(days=1)).isoformat()},
    )
    assert past_edit.status_code == 200
    assert past_edit.json()["daily_needed"] is None


def test_contributions_math_idempotency_and_status_flips(client: TestClient) -> None:
    headers = _auth_headers(client, "9876540002")
    today = today_ist()

    # Target: ₹1,400 over 10 days -> daily_needed initially 140.00
    target = client.post(
        "/api/v1/targets",
        headers=headers,
        json={
            "name": "Phone EMI",
            "type": "emi",
            "total_amount": 1400,
            "deadline": (today + timedelta(days=10)).isoformat(),
        },
    ).json()
    tid = target["id"]

    cid = str(uuid.uuid4())
    # Contribute ₹700 today -> avg daily over 14 days = 700 / 14 = 50/day
    # Remaining = 700 -> estimated_finish_date = today + 14 days
    c1 = client.post(
        f"/api/v1/targets/{tid}/contributions",
        headers=headers,
        json={"amount": 700, "contribution_date": today.isoformat(), "client_id": cid},
    )
    assert c1.status_code == 201

    # Replay same client_id returns 200 with no duplicate
    c1_replay = client.post(
        f"/api/v1/targets/{tid}/contributions",
        headers=headers,
        json={"amount": 999, "contribution_date": today.isoformat(), "client_id": cid},
    )
    assert c1_replay.status_code == 200
    assert c1_replay.json()["id"] == c1.json()["id"]

    mid = client.get("/api/v1/targets", headers=headers).json()[0]
    assert mid["paid"] == "700.00"
    assert mid["remaining"] == "700.00"
    assert mid["progress_percent"] == "50.00"
    assert mid["daily_needed"] == "70.00"
    assert mid["estimated_finish_date"] == (today + timedelta(days=14)).isoformat()
    assert mid["status"] == "active"

    # Over-remaining rejected
    over = client.post(
        f"/api/v1/targets/{tid}/contributions",
        headers=headers,
        json={"amount": 701, "contribution_date": today.isoformat()},
    )
    assert over.status_code == 422
    assert over.json()["code"] == "exceeds_remaining"

    # Complete target with remaining ₹700 -> status flips to completed
    c2 = client.post(
        f"/api/v1/targets/{tid}/contributions",
        headers=headers,
        json={"amount": 700, "contribution_date": today.isoformat()},
    )
    assert c2.status_code == 201
    done = client.get("/api/v1/targets", headers=headers).json()[0]
    assert done["status"] == "completed"
    assert done["remaining"] == "0.00"
    assert done["progress_percent"] == "100.00"

    # Deleting second contribution flips status back to active (idempotent 204)
    assert (
        client.delete(
            f"/api/v1/targets/{tid}/contributions/{c2.json()['id']}",
            headers=headers,
        ).status_code
        == 204
    )
    assert (
        client.delete(
            f"/api/v1/targets/{tid}/contributions/{c2.json()['id']}",
            headers=headers,
        ).status_code
        == 204
    )
    reopened = client.get("/api/v1/targets", headers=headers).json()[0]
    assert reopened["status"] == "active"
    assert reopened["remaining"] == "700.00"


def test_target_dashboard_integration_and_user_isolation(client: TestClient) -> None:
    headers_a = _auth_headers(client, "9876540003")
    headers_b = _auth_headers(client, "9876540004")
    today = today_ist()

    # Create income entry for A and link a contribution to it
    inc_a = client.post(
        "/api/v1/income",
        headers=headers_a,
        json={"entry_date": today.isoformat(), "order_earnings": 1200},
    ).json()

    # Create 4 active targets for A; dashboard should return top 3 nearest deadlines
    target_ids: list[str] = []
    for days in (30, 5, 15, 10):
        res = client.post(
            "/api/v1/targets",
            headers=headers_a,
            json={
                "name": f"Goal {days}d",
                "type": "savings",
                "total_amount": 5000,
                "deadline": (today + timedelta(days=days)).isoformat(),
            },
        )
        assert res.status_code == 201
        target_ids.append(res.json()["id"])

    # Set aside ₹400 linked to income entry
    c = client.post(
        f"/api/v1/targets/{target_ids[1]}/contributions",
        headers=headers_a,
        json={
            "amount": 400,
            "contribution_date": today.isoformat(),
            "income_entry_id": inc_a["id"],
        },
    )
    assert c.status_code == 201

    dash = client.get(f"/api/v1/dashboard/today?date={today.isoformat()}", headers=headers_a).json()
    assert dash["last_7_days"]["saved"] == "400.00"
    assert len(dash["top_targets"]) == 3
    assert [t["name"] for t in dash["top_targets"]] == ["Goal 5d", "Goal 10d", "Goal 15d"]

    # Deleting income keeps contributions
    assert client.delete(f"/api/v1/income/{inc_a['id']}", headers=headers_a).status_code == 204
    contribs = client.get(
        f"/api/v1/targets/{target_ids[1]}/contributions",
        headers=headers_a,
    ).json()
    assert len(contribs) == 1

    # User B gets 404 for User A's targets & contributions
    assert (
        client.put(
            f"/api/v1/targets/{target_ids[0]}",
            headers=headers_b,
            json={"name": "Stolen"},
        ).status_code
        == 404
    )
    assert client.delete(f"/api/v1/targets/{target_ids[0]}", headers=headers_b).status_code == 404
    assert (
        client.post(
            f"/api/v1/targets/{target_ids[1]}/contributions",
            headers=headers_b,
            json={"amount": 100, "contribution_date": today.isoformat()},
        ).status_code
        == 404
    )

    # Deleting target soft-deletes target & its contributions (204 idempotent)
    assert client.delete(f"/api/v1/targets/{target_ids[1]}", headers=headers_a).status_code == 204
    assert client.delete(f"/api/v1/targets/{target_ids[1]}", headers=headers_a).status_code == 204
    dash_after = client.get(
        f"/api/v1/dashboard/today?date={today.isoformat()}",
        headers=headers_a,
    ).json()
    assert dash_after["last_7_days"]["saved"] == "0.00"
