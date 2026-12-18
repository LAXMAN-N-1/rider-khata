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


def test_income_crud_soft_delete_idempotent_and_restore(client: TestClient) -> None:
    headers = _auth_headers(client, "9876500001")
    today = today_ist().isoformat()
    yesterday = (today_ist() - timedelta(days=1)).isoformat()

    morning = client.post(
        "/api/v1/income",
        headers=headers,
        json={
            "entry_date": today,
            "order_earnings": 520.5,
            "incentive": 100,
            "tips": 30,
            "orders_count": 11,
            "hours_worked": 4.5,
            "note": "Morning shift",
        },
    )
    assert morning.status_code == 201
    m_data = morning.json()
    assert isinstance(m_data["total"], str)
    assert m_data["total"] == "650.50"
    assert m_data["orders_count"] == 11
    assert m_data["hours_worked"] == "4.50"

    evening = client.post(
        "/api/v1/income",
        headers=headers,
        json={
            "entry_date": yesterday,
            "order_earnings": 600,
            "incentive": 50,
            "tips": 0,
            "orders_count": 12,
            "hours_worked": 5,
        },
    )
    assert evening.status_code == 201

    listing = client.get("/api/v1/income", headers=headers)
    assert listing.status_code == 200
    assert listing.json()["total"] == 2
    assert len(listing.json()["items"]) == 2

    fetched = client.get(f"/api/v1/income/{m_data['id']}", headers=headers)
    assert fetched.status_code == 200
    assert fetched.json()["note"] == "Morning shift"

    updated = client.put(
        f"/api/v1/income/{m_data['id']}",
        headers=headers,
        json={"tips": 50, "note": "Updated morning shift"},
    )
    assert updated.status_code == 200
    assert updated.json()["total"] == "670.50"
    assert updated.json()["note"] == "Updated morning shift"

    # Soft delete returns 204, and second DELETE is idempotent 204
    deleted = client.delete(f"/api/v1/income/{m_data['id']}", headers=headers)
    assert deleted.status_code == 204
    deleted_again = client.delete(f"/api/v1/income/{m_data['id']}", headers=headers)
    assert deleted_again.status_code == 204

    assert client.get(f"/api/v1/income/{m_data['id']}", headers=headers).status_code == 404
    assert client.get("/api/v1/income", headers=headers).json()["total"] == 1

    # Restore brings the soft-deleted entry back (persistent Undo)
    restored = client.post(f"/api/v1/income/{m_data['id']}/restore", headers=headers)
    assert restored.status_code == 200
    assert restored.json()["id"] == m_data["id"]
    assert client.get("/api/v1/income", headers=headers).json()["total"] == 2


def test_income_validation_allows_zero_earnings_when_hours_positive(client: TestClient) -> None:
    headers = _auth_headers(client, "9876500002")
    today = today_ist()
    tomorrow = (today + timedelta(days=1)).isoformat()

    # Zero earnings AND zero hours is rejected
    all_zero = client.post(
        "/api/v1/income",
        headers=headers,
        json={
            "entry_date": today.isoformat(),
            "order_earnings": 0,
            "incentive": 0,
            "tips": 0,
            "hours_worked": 0,
        },
    )
    assert all_zero.status_code == 422
    assert all_zero.json()["code"] == "validation_error"

    # Zero earnings WITH hours_worked > 0 is allowed (worked shift with 0 orders)
    zero_orders_shift = client.post(
        "/api/v1/income",
        headers=headers,
        json={
            "entry_date": today.isoformat(),
            "order_earnings": 0,
            "incentive": 0,
            "tips": 0,
            "orders_count": 0,
            "hours_worked": 3.0,
            "note": "No orders in rain",
        },
    )
    assert zero_orders_shift.status_code == 201
    assert zero_orders_shift.json()["total"] == "0.00"
    assert zero_orders_shift.json()["hours_worked"] == "3.00"

    negative = client.post(
        "/api/v1/income",
        headers=headers,
        json={"entry_date": today.isoformat(), "order_earnings": -10, "incentive": 100},
    )
    assert negative.status_code == 422

    future = client.post(
        "/api/v1/income",
        headers=headers,
        json={"entry_date": tomorrow, "order_earnings": 200},
    )
    assert future.status_code == 422

    # Updating to zero earnings AND zero hours is rejected
    zero_update = client.put(
        f"/api/v1/income/{zero_orders_shift.json()['id']}",
        headers=headers,
        json={"hours_worked": 0},
    )
    assert zero_update.status_code == 422


def test_income_client_id_idempotency_and_user_isolation(client: TestClient) -> None:
    headers_a = _auth_headers(client, "9876500003")
    headers_b = _auth_headers(client, "9876500004")
    shared_client_id = str(uuid.uuid4())
    today = today_ist().isoformat()

    first = client.post(
        "/api/v1/income",
        headers=headers_a,
        json={"entry_date": today, "order_earnings": 400, "client_id": shared_client_id},
    )
    assert first.status_code == 201
    row_id = first.json()["id"]

    replay = client.post(
        "/api/v1/income",
        headers=headers_a,
        json={"entry_date": today, "order_earnings": 999, "client_id": shared_client_id},
    )
    assert replay.status_code == 200
    assert replay.json()["id"] == row_id
    assert replay.json()["order_earnings"] == "400.00"

    # User B can use the same client_id independently
    other_user_create = client.post(
        "/api/v1/income",
        headers=headers_b,
        json={"entry_date": today, "order_earnings": 300, "client_id": shared_client_id},
    )
    assert other_user_create.status_code == 201
    assert other_user_create.json()["id"] != row_id

    # User B cannot read, update, delete, or restore User A's record (always 404, never 403)
    assert client.get(f"/api/v1/income/{row_id}", headers=headers_b).status_code == 404
    assert (
        client.put(
            f"/api/v1/income/{row_id}",
            headers=headers_b,
            json={"order_earnings": 100},
        ).status_code
        == 404
    )
    assert client.delete(f"/api/v1/income/{row_id}", headers=headers_b).status_code == 404
    assert client.post(f"/api/v1/income/{row_id}/restore", headers=headers_b).status_code == 404


def test_income_date_filtering_and_pagination(client: TestClient) -> None:
    headers = _auth_headers(client, "9876500005")
    today = today_ist()
    for offset in range(4):
        d = (today - timedelta(days=offset)).isoformat()
        res = client.post(
            "/api/v1/income",
            headers=headers,
            json={"entry_date": d, "order_earnings": 100 + offset},
        )
        assert res.status_code == 201

    from_d = (today - timedelta(days=2)).isoformat()
    to_d = (today - timedelta(days=1)).isoformat()
    filtered = client.get(f"/api/v1/income?from={from_d}&to={to_d}", headers=headers)
    assert filtered.status_code == 200
    assert filtered.json()["total"] == 2

    paged = client.get("/api/v1/income?limit=2&offset=1", headers=headers)
    assert paged.status_code == 200
    assert paged.json()["total"] == 4
    assert len(paged.json()["items"]) == 2
