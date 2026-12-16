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


def test_health_db_endpoint(client: TestClient) -> None:
    res = client.get("/health/db")
    assert res.status_code == 200
    assert res.json() == {"status": "ok"}


def test_editable_categories_rename_color_archive_and_isolation(client: TestClient) -> None:
    headers_a = _auth_headers(client, "9876560001")
    headers_b = _auth_headers(client, "9876560002")
    today = today_ist().isoformat()

    # Invalid palette color or invalid icon is rejected
    bad_color = client.post(
        "/api/v1/categories",
        headers=headers_a,
        json={"name": "BadColor", "icon": "category", "color": "#123456"},
    )
    assert bad_color.status_code == 422

    bad_icon = client.post(
        "/api/v1/categories",
        headers=headers_a,
        json={"name": "BadIcon", "icon": "nonexistent_icon", "color": "#8B5CF6"},
    )
    assert bad_icon.status_code == 422

    # Create category, log spend against it, then rename + change color & icon
    created = client.post(
        "/api/v1/categories",
        headers=headers_a,
        json={"name": "Cigarette", "icon": "smoking_rooms", "color": "#EF4444"},
    )
    assert created.status_code == 201
    cat_id = created.json()["id"]

    spend = client.post(
        "/api/v1/spends",
        headers=headers_a,
        json={"entry_date": today, "amount": 50, "category": created.json()["slug"]},
    )
    assert spend.status_code == 201

    # User B cannot edit or delete User A's category (404)
    assert (
        client.patch(
            f"/api/v1/categories/{cat_id}",
            headers=headers_b,
            json={"name": "Hijack"},
        ).status_code
        == 404
    )
    assert client.delete(f"/api/v1/categories/{cat_id}", headers=headers_b).status_code == 404

    # Rename Cigarette -> Smoke and change to purple + new icon
    patched = client.patch(
        f"/api/v1/categories/{cat_id}",
        headers=headers_a,
        json={"name": "Smoke", "color": "#8B5CF6", "icon_key": "local_cafe"},
    )
    assert patched.status_code == 200
    assert patched.json()["name"] == "Smoke"
    assert patched.json()["color"] == "#8B5CF6"
    assert patched.json()["icon"] == "local_cafe"

    # Old spend and spend-analysis reflect the renamed category name and new color immediately
    spends_list = client.get("/api/v1/spends", headers=headers_a).json()["items"]
    assert spends_list[0]["category_name"] == "Smoke"
    assert spends_list[0]["category_color"] == "#8B5CF6"

    spd_analysis = client.get("/api/v1/reports/spend-analysis?period=week", headers=headers_a).json()
    assert spd_analysis["categories"][0]["category_name"] == "Smoke"
    assert spd_analysis["categories"][0]["color"] == "#8B5CF6"

    # Deleting a used category archives it instead of dropping history
    assert client.delete(f"/api/v1/categories/{cat_id}", headers=headers_a).status_code == 204
    active_cats = client.get("/api/v1/categories", headers=headers_a).json()
    assert not any(c["id"] == cat_id for c in active_cats)
    all_cats = client.get("/api/v1/categories?include_archived=true", headers=headers_a).json()
    assert any(c["id"] == cat_id and c["archived_at"] is not None for c in all_cats)

    # Spend report still shows Smoke
    spd_after = client.get("/api/v1/reports/spend-analysis?period=week", headers=headers_a).json()
    assert spd_after["categories"][0]["category_name"] == "Smoke"

    # Unused category hard-deletes cleanly
    unused = client.post(
        "/api/v1/categories",
        headers=headers_a,
        json={"name": "UnusedTemp", "icon": "umbrella", "color": "#0EA5E9"},
    ).json()
    assert client.delete(f"/api/v1/categories/{unused['id']}", headers=headers_a).status_code == 204
    all_after_del = client.get("/api/v1/categories?include_archived=true", headers=headers_a).json()
    assert not any(c["id"] == unused["id"] for c in all_after_del)

    # Fallback category 'Other' cannot be deleted
    other_cat = next(c for c in active_cats if c["system_key"] == "other")
    assert client.delete(f"/api/v1/categories/{other_cat['id']}", headers=headers_a).status_code == 422

    # Drag-and-drop reorder saves sort_order
    reordered_ids = [c["id"] for c in reversed(active_cats)]
    order_res = client.put(
        "/api/v1/categories/order",
        headers=headers_a,
        json={"ordered_ids": reordered_ids},
    )
    assert order_res.status_code == 200
    assert [c["id"] for c in order_res.json()] == reordered_ids


def test_reports_3_week_best_weekday_gate_custom_range_and_soft_delete_replay(
    client: TestClient,
) -> None:
    headers = _auth_headers(client, "9876560003")
    today = today_ist()
    four_weeks_ago = today - timedelta(days=25)

    # Log 25 days ago so history spans >= 21 days
    assert (
        client.post(
            "/api/v1/income",
            headers=headers,
            json={"entry_date": four_weeks_ago.isoformat(), "order_earnings": 1200},
        ).status_code
        == 201
    )

    # Custom range query on /reports/summary
    summary = client.get(
        f"/api/v1/reports/summary?from={four_weeks_ago.isoformat()}&to={today.isoformat()}",
        headers=headers,
    )
    assert summary.status_code == 200
    body = summary.json()
    assert body["income"]["total"] == "1200.00"
    assert any(i["code"] == "best_weekday" for i in body["insights"])

    # Soft-deleted entry never appears in totals, and client_id replay does not resurrect it
    cid = str(uuid.uuid4())
    sp = client.post(
        "/api/v1/spends",
        headers=headers,
        json={"entry_date": today.isoformat(), "amount": 500, "category": "petrol", "client_id": cid},
    )
    assert sp.status_code == 201
    spend_id = sp.json()["id"]

    assert client.delete(f"/api/v1/spends/{spend_id}", headers=headers).status_code == 204
    replayed = client.post(
        "/api/v1/spends",
        headers=headers,
        json={"entry_date": today.isoformat(), "amount": 500, "category": "petrol", "client_id": cid},
    )
    assert replayed.status_code == 200

    dash = client.get(f"/api/v1/dashboard/today?date={today.isoformat()}", headers=headers).json()
    assert dash["today_spend"] == "0.00"
