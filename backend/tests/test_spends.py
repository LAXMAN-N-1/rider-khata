from datetime import timedelta
import uuid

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


def test_spend_crud_soft_delete_and_restore(client: TestClient) -> None:
    headers = _auth_headers(client, "9876510001")
    today = today_ist()
    yesterday = today - timedelta(days=1)

    s1 = client.post(
        "/api/v1/spends",
        headers=headers,
        json={
            "entry_date": today.isoformat(),
            "amount": 250.75,
            "category": "petrol",
            "note": "Full tank",
        },
    )
    assert s1.status_code == 201
    s1_data = s1.json()
    assert isinstance(s1_data["amount"], str)
    assert s1_data["amount"] == "250.75"
    assert s1_data["category"] == "petrol"

    s2 = client.post(
        "/api/v1/spends",
        headers=headers,
        json={
            "entry_date": yesterday.isoformat(),
            "amount": 120,
            "category": "food",
            "note": "Lunch",
        },
    )
    assert s2.status_code == 201

    only_petrol = client.get("/api/v1/spends?category=petrol", headers=headers)
    assert only_petrol.status_code == 200
    assert only_petrol.json()["total"] == 1
    assert only_petrol.json()["items"][0]["id"] == s1_data["id"]

    updated = client.put(
        f"/api/v1/spends/{s1_data['id']}",
        headers=headers,
        json={"amount": 300, "category": "bike_repair", "note": "Oil change"},
    )
    assert updated.status_code == 200
    assert updated.json()["amount"] == "300.00"
    assert updated.json()["category"] == "bike_repair"

    # Soft delete returns 204 and is idempotent
    assert client.delete(f"/api/v1/spends/{s1_data['id']}", headers=headers).status_code == 204
    assert client.delete(f"/api/v1/spends/{s1_data['id']}", headers=headers).status_code == 204
    assert client.get(f"/api/v1/spends/{s1_data['id']}", headers=headers).status_code == 404

    # Restore brings spend back
    restored = client.post(f"/api/v1/spends/{s1_data['id']}/restore", headers=headers)
    assert restored.status_code == 200
    assert client.get(f"/api/v1/spends/{s1_data['id']}", headers=headers).status_code == 200


def test_dynamic_custom_category_and_isolation(client: TestClient) -> None:
    headers_a = _auth_headers(client, "9876510010")
    headers_b = _auth_headers(client, "9876510011")
    today = today_ist().isoformat()

    cat_res = client.post(
        "/api/v1/categories",
        headers=headers_a,
        json={"name": "Toll & Parking", "icon": "local_parking", "color": "#0EA5E9"},
    )
    assert cat_res.status_code == 201
    slug = cat_res.json()["slug"]
    assert slug == "toll_parking"

    # User A's /app/config includes the custom category; User B's does not
    cfg_a = client.get("/api/v1/app/config", headers=headers_a).json()
    cfg_b = client.get("/api/v1/app/config", headers=headers_b).json()
    assert any(c["slug"] == slug for c in cfg_a["categories"])
    assert not any(c["slug"] == slug for c in cfg_b["categories"])

    # User A can log spend in custom category; User B cannot
    ok_spend = client.post(
        "/api/v1/spends",
        headers=headers_a,
        json={"entry_date": today, "amount": 40, "category": slug},
    )
    assert ok_spend.status_code == 201

    bad_b = client.post(
        "/api/v1/spends",
        headers=headers_b,
        json={"entry_date": today, "amount": 40, "category": slug},
    )
    assert bad_b.status_code == 422


def test_spend_validation(client: TestClient) -> None:
    headers = _auth_headers(client, "9876510002")
    today = today_ist()

    zero = client.post(
        "/api/v1/spends",
        headers=headers,
        json={"entry_date": today.isoformat(), "amount": 0, "category": "petrol"},
    )
    assert zero.status_code == 422

    bad_cat = client.post(
        "/api/v1/spends",
        headers=headers,
        json={"entry_date": today.isoformat(), "amount": 50, "category": "movies"},
    )
    assert bad_cat.status_code == 422

    future = client.post(
        "/api/v1/spends",
        headers=headers,
        json={
            "entry_date": (today + timedelta(days=1)).isoformat(),
            "amount": 50,
            "category": "food",
        },
    )
    assert future.status_code == 422


def test_spend_idempotency_and_user_isolation(client: TestClient) -> None:
    headers_a = _auth_headers(client, "9876510003")
    headers_b = _auth_headers(client, "9876510004")
    cid = str(uuid.uuid4())
    today = today_ist().isoformat()

    created = client.post(
        "/api/v1/spends",
        headers=headers_a,
        json={"entry_date": today, "amount": 150, "category": "recharge", "client_id": cid},
    )
    assert created.status_code == 201
    spend_id = created.json()["id"]

    replay = client.post(
        "/api/v1/spends",
        headers=headers_a,
        json={"entry_date": today, "amount": 999, "category": "other", "client_id": cid},
    )
    assert replay.status_code == 200
    assert replay.json()["id"] == spend_id
    assert replay.json()["amount"] == "150.00"

    assert client.get(f"/api/v1/spends/{spend_id}", headers=headers_b).status_code == 404
    assert (
        client.put(
            f"/api/v1/spends/{spend_id}",
            headers=headers_b,
            json={"amount": 10},
        ).status_code
        == 404
    )
    assert client.delete(f"/api/v1/spends/{spend_id}", headers=headers_b).status_code == 404
