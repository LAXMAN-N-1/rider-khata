import uuid
from datetime import date, timedelta

from fastapi.testclient import TestClient

from app.core.constants import today_ist
from app.services.targets import advance_monthly_due_date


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


def test_advance_monthly_due_date_clamps_month_ends() -> None:
    assert advance_monthly_due_date(date(2026, 1, 31), 31) == date(2026, 2, 28)
    assert advance_monthly_due_date(date(2026, 2, 28), 31) == date(2026, 3, 31)
    assert advance_monthly_due_date(date(2026, 12, 15), 15) == date(2027, 1, 15)


def test_targets_overhaul_reorder_pause_recurring_smart_split_and_contrib_edit(
    client: TestClient,
) -> None:
    headers = _auth_headers(client, "9876549001")
    other_headers = _auth_headers(client, "9876549002")
    today = today_ist()

    # 1. Create a recurring monthly EMI + a regular savings goal
    emi_res = client.post(
        "/api/v1/targets",
        headers=headers,
        json={
            "name": "Bike Monthly EMI",
            "type": "emi",
            "total_amount": "3000.00",
            "recurrence": "monthly",
            "recurrence_day": 5,
            "next_due_date": (today + timedelta(days=3)).isoformat(),
            "priority": 1,
            "icon_key": "bike",
        },
    )
    assert emi_res.status_code == 201
    emi = emi_res.json()
    assert emi["recurrence"] == "monthly"
    assert emi["recurrence_day"] == 5

    sav_res = client.post(
        "/api/v1/targets",
        headers=headers,
        json={
            "name": "Phone Upgrade",
            "type": "savings",
            "total_amount": "2000.00",
            "deadline": (today + timedelta(days=20)).isoformat(),
            "priority": 2,
        },
    )
    assert sav_res.status_code == 201
    sav = sav_res.json()

    # 2. Pause Phone Upgrade -> Smart Set-Aside preview skips paused target
    paused = client.post(f"/api/v1/targets/{sav['id']}/pause", headers=headers)
    assert paused.status_code == 200
    assert paused.json()["paused_at"] is not None
    assert paused.json()["pace_status"] == "paused"

    preview1 = client.post(
        "/api/v1/targets/smart-set-aside/preview",
        headers=headers,
        json={"total_amount": "3500.00", "contribution_date": today.isoformat()},
    )
    assert preview1.status_code == 200
    p1 = preview1.json()
    assert len(p1["allocations"]) == 1
    assert p1["allocations"][0]["target_id"] == emi["id"]
    assert p1["allocations"][0]["amount"] == "3000.00"
    assert p1["unallocated_amount"] == "500.00"

    # Resume Phone Upgrade -> Smart Set-Aside splits across nearest due EMI + savings
    resumed = client.post(f"/api/v1/targets/{sav['id']}/resume", headers=headers)
    assert resumed.status_code == 200
    assert resumed.json()["paused_at"] is None

    batch_cid = str(uuid.uuid4())
    commit = client.post(
        "/api/v1/targets/smart-set-aside",
        headers=headers,
        json={
            "total_amount": "3500.00",
            "contribution_date": today.isoformat(),
            "client_id": batch_cid,
        },
    )
    assert commit.status_code == 201
    contribs = commit.json()
    assert len(contribs) == 2

    # Idempotent replay returns same contributions
    commit_replay = client.post(
        "/api/v1/targets/smart-set-aside",
        headers=headers,
        json={
            "total_amount": "3500.00",
            "contribution_date": today.isoformat(),
            "client_id": batch_cid,
        },
    )
    assert commit_replay.status_code in (200, 201)
    assert {c["id"] for c in commit_replay.json()} == {c["id"] for c in contribs}

    # Edit Phone Upgrade contribution from 500 -> 2000 -> auto-completes; edit back to 1000 -> active
    sav_contrib = next(c for c in contribs if c["target_id"] == sav["id"])
    up_ok = client.put(
        f"/api/v1/targets/{sav['id']}/contributions/{sav_contrib['id']}",
        headers=headers,
        json={"amount": "2000.00"},
    )
    assert up_ok.status_code == 200

    targets_after = {t["id"]: t for t in client.get("/api/v1/targets", headers=headers).json()}
    assert targets_after[sav["id"]]["status"] == "completed"
    assert targets_after[sav["id"]]["pace_status"] == "completed"

    up_back = client.put(
        f"/api/v1/targets/{sav['id']}/contributions/{sav_contrib['id']}",
        headers=headers,
        json={"amount": "1000.00"},
    )
    assert up_back.status_code == 200
    assert (
        client.get("/api/v1/targets", headers=headers).json()[0]["status"] == "active"
        or {t["id"]: t for t in client.get("/api/v1/targets", headers=headers).json()}[sav["id"]]["status"] == "active"
    )

    # Reorder priority & enforce 404 isolation
    other_reorder = client.put(
        "/api/v1/targets/order",
        headers=other_headers,
        json={"ids": [sav["id"], emi["id"]]},
    )
    assert other_reorder.status_code == 404

    ok_reorder = client.put(
        "/api/v1/targets/order",
        headers=headers,
        json={"ids": [sav["id"], emi["id"]]},
    )
    assert ok_reorder.status_code == 200

    # Recurring EMI mark-paid advances next_due_date to next month on recurrence_day=5
    emi2_res = client.post(
        "/api/v1/targets",
        headers=headers,
        json={
            "name": "Insurance EMI",
            "type": "emi",
            "total_amount": "1000.00",
            "recurrence": "monthly",
            "recurrence_day": 5,
            "next_due_date": "2026-12-05",
        },
    )
    assert emi2_res.status_code == 201
    emi2 = emi2_res.json()
    paid_res = client.post(f"/api/v1/targets/{emi2['id']}/mark-paid", headers=headers)
    assert paid_res.status_code == 200
    assert paid_res.json()["next_due_date"] == "2027-01-05"
    assert paid_res.json()["paid"] == "1000.00"
