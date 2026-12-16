from fastapi.testclient import TestClient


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


def test_default_quick_adds_seeded_and_max_8_enforced(client: TestClient) -> None:
    headers = _auth_headers(client, "9876520001")

    res = client.get("/api/v1/quick-adds", headers=headers)
    assert res.status_code == 200
    items = res.json()
    assert len(items) == 4
    assert [(x["label"], x["amount"], x["category"]) for x in items] == [
        ("Petrol", "250.00", "petrol"),
        ("Lunch", "120.00", "food"),
        ("Tea", "20.00", "food"),
        ("Recharge", "299.00", "recharge"),
    ]

    # Add 4 more to reach max 8
    for i in range(4):
        created = client.post(
            "/api/v1/quick-adds",
            headers=headers,
            json={"label": f"Custom {i}", "amount": 50 + i, "category": "other", "sort_order": 4 + i},
        )
        assert created.status_code == 201

    # 9th fails with 400
    overflow = client.post(
        "/api/v1/quick-adds",
        headers=headers,
        json={"label": "Too many", "amount": 10, "category": "other"},
    )
    assert overflow.status_code == 400
    assert overflow.json()["code"] == "quick_add_limit_reached"


def test_quick_add_update_delete_and_user_isolation(client: TestClient) -> None:
    headers_a = _auth_headers(client, "9876520002")
    headers_b = _auth_headers(client, "9876520003")

    qa_id = client.get("/api/v1/quick-adds", headers=headers_a).json()[0]["id"]

    upd = client.put(
        f"/api/v1/quick-adds/{qa_id}",
        headers=headers_a,
        json={"label": "Petrol Full", "amount": 300},
    )
    assert upd.status_code == 200
    assert upd.json()["label"] == "Petrol Full"
    assert upd.json()["amount"] == "300.00"

    # User B cannot update or delete User A's quick add
    assert (
        client.put(
            f"/api/v1/quick-adds/{qa_id}",
            headers=headers_b,
            json={"amount": 10},
        ).status_code
        == 404
    )
    assert client.delete(f"/api/v1/quick-adds/{qa_id}", headers=headers_b).status_code == 404

    assert client.delete(f"/api/v1/quick-adds/{qa_id}", headers=headers_a).status_code == 204
    assert client.delete(f"/api/v1/quick-adds/{qa_id}", headers=headers_a).status_code == 204
    assert len(client.get("/api/v1/quick-adds", headers=headers_a).json()) == 3

    # Duplicate label + amount + category is blocked (case-insensitive)
    client.post(
        "/api/v1/quick-adds",
        headers=headers_a,
        json={"label": "Red", "amount": 25, "category": "other"},
    )
    dup = client.post(
        "/api/v1/quick-adds",
        headers=headers_a,
        json={"label": "  red ", "amount": "25.00", "category": "other"},
    )
    assert dup.status_code == 409
    assert dup.json()["code"] == "duplicate_quick_add"
