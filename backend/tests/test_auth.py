from fastapi.testclient import TestClient


def test_health_ok(client: TestClient) -> None:
    res = client.get("/health")
    assert res.status_code == 200
    assert res.json() == {"status": "ok"}


def test_swagger_docs_and_config_accessible(client: TestClient) -> None:
    docs = client.get("/docs")
    assert docs.status_code == 200
    openapi = client.get("/openapi.json")
    assert openapi.status_code == 200
    paths = openapi.json()["paths"]
    assert "/api/v1/auth/register" in paths
    assert "/api/v1/auth/login" in paths
    assert "/api/v1/auth/logout-all" in paths
    assert "/api/v1/app/config" in paths
    assert "/api/v1/categories" in paths

    version = client.get("/api/v1/app/version")
    assert version.status_code == 200
    assert "latest_version" in version.json()

    cfg = client.get("/api/v1/app/config")
    assert cfg.status_code == 200
    cfg_body = cfg.json()
    assert len(cfg_body["categories"]) == 7
    assert cfg_body["limits"]["target_max"] == "5000000.00"
    assert cfg_body["limits"]["spend_max"] == "99999.00"
    assert cfg_body["timezone"] == "Asia/Kolkata"
    assert cfg_body["currency"]["code"] == "INR"
    assert "server_time" in cfg_body
    events = {e["id"]: e for e in cfg_body["events"]}
    assert "christmas_2026" in events
    assert events["christmas_2026"]["enabled"] is True


def test_register_success_and_phone_normalization(client: TestClient) -> None:
    res = client.post(
        "/api/v1/auth/register",
        json={
            "name": "  Ramesh Kumar  ",
            "phone": "+91 98765-43210",
            "password": "secret123",
            "zomato_id": "ZOM12345",
        },
    )
    assert res.status_code == 201
    body = res.json()
    assert body["access_token"]
    assert body["token_type"] == "bearer"
    assert body["user"]["name"] == "Ramesh Kumar"
    assert body["user"]["phone"] == "9876543210"
    assert body["user"]["zomato_id"] == "ZOM12345"
    assert body["user"]["daily_goal"] == "1000.00"
    assert body["user"]["reminder_enabled"] is True
    assert body["user"]["reminder_time"] == "22:00:00"
    assert "password_hash" not in body["user"]


def test_register_duplicate_phone_returns_409(client: TestClient) -> None:
    payload = {
        "name": "Ramesh",
        "phone": "9876543210",
        "password": "secret123",
        "zomato_id": "ZOM1",
    }
    first = client.post("/api/v1/auth/register", json=payload)
    assert first.status_code == 201

    second = client.post(
        "/api/v1/auth/register",
        json={**payload, "phone": "+919876543210"},
    )
    assert second.status_code == 409
    err = second.json()
    assert err["code"] == "phone_already_registered"
    assert "detail" in err


def test_register_rejects_invalid_phone_and_short_password(client: TestClient) -> None:
    bad_phone = client.post(
        "/api/v1/auth/register",
        json={
            "name": "Ramesh",
            "phone": "5123456789",
            "password": "secret123",
            "zomato_id": "ZOM1",
        },
    )
    assert bad_phone.status_code == 422
    assert bad_phone.json()["code"] == "validation_error"

    short_pw = client.post(
        "/api/v1/auth/register",
        json={
            "name": "Ramesh",
            "phone": "9876543210",
            "password": "12345",
            "zomato_id": "ZOM1",
        },
    )
    assert short_pw.status_code == 422
    assert short_pw.json()["code"] == "validation_error"


def test_login_success_and_identical_wrong_phone_wrong_password_error(client: TestClient) -> None:
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "name": "Suresh",
            "phone": "8876543210",
            "password": "mypassword",
            "zomato_id": "ZOM99",
        },
    )
    assert reg.status_code == 201

    ok = client.post(
        "/api/v1/auth/login",
        json={"phone": "+91 88765 43210", "password": "mypassword"},
    )
    assert ok.status_code == 200
    assert ok.json()["access_token"]

    wrong_pw = client.post(
        "/api/v1/auth/login",
        json={"phone": "8876543210", "password": "wrongpassword"},
    )
    wrong_phone = client.post(
        "/api/v1/auth/login",
        json={"phone": "7776543210", "password": "mypassword"},
    )
    assert wrong_pw.status_code == 401
    assert wrong_phone.status_code == 401
    assert wrong_pw.json() == wrong_phone.json()
    assert wrong_pw.json()["code"] == "invalid_credentials"


def test_login_rate_limit_enforced_per_phone_across_forwarded_ips(client: TestClient) -> None:
    for i in range(5):
        res = client.post(
            "/api/v1/auth/login",
            headers={"X-Forwarded-For": f"10.0.0.{i + 1}"},
            json={"phone": "9876543210", "password": "wrongpassword"},
        )
        assert res.status_code == 401

    blocked = client.post(
        "/api/v1/auth/login",
        headers={"X-Forwarded-For": "10.0.0.99"},
        json={"phone": "9876543210", "password": "wrongpassword"},
    )
    assert blocked.status_code == 429
    assert blocked.json()["code"] == "rate_limited"

    # A different phone number on the same IP is NOT blocked by the other user's phone limit
    other_phone = client.post(
        "/api/v1/auth/login",
        headers={"X-Forwarded-For": "10.0.0.99"},
        json={"phone": "9876543219", "password": "wrongpassword"},
    )
    assert other_phone.status_code == 401


def test_logout_all_revokes_existing_jwt(client: TestClient) -> None:
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "name": "Kiran",
            "phone": "9876501111",
            "password": "password1",
            "zomato_id": "ZOM111",
        },
    )
    token1 = reg.json()["access_token"]
    headers1 = {"Authorization": f"Bearer {token1}"}

    assert client.get("/api/v1/me", headers=headers1).status_code == 200
    assert client.post("/api/v1/auth/logout-all", headers=headers1).status_code == 200
    assert client.get("/api/v1/me", headers=headers1).status_code == 401

    login_again = client.post(
        "/api/v1/auth/login",
        json={"phone": "9876501111", "password": "password1"},
    )
    assert login_again.status_code == 200
    token2 = login_again.json()["access_token"]
    assert client.get("/api/v1/me", headers={"Authorization": f"Bearer {token2}"}).status_code == 200
