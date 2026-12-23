from fastapi.testclient import TestClient


def _register_and_headers(client: TestClient, phone: str = "9123456780") -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register",
        json={
            "name": "Mahesh",
            "phone": phone,
            "password": "password1",
            "zomato_id": "ZOM777",
        },
    )
    assert res.status_code == 201
    token = res.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_me_requires_auth(client: TestClient) -> None:
    res = client.get("/api/v1/me")
    assert res.status_code == 401
    assert res.json()["code"] == "unauthorized"


def test_get_and_update_me(client: TestClient) -> None:
    headers = _register_and_headers(client)

    me_res = client.get("/api/v1/me", headers=headers)
    assert me_res.status_code == 200
    assert me_res.json()["phone"] == "9123456780"

    upd_res = client.put(
        "/api/v1/me",
        headers=headers,
        json={
            "name": "Mahesh Babu",
            "zomato_id": "ZOM888",
            "daily_goal": 1500,
            "reminder_enabled": False,
            "reminder_time": "21:30:00",
        },
    )
    assert upd_res.status_code == 200
    data = upd_res.json()
    assert data["name"] == "Mahesh Babu"
    assert data["zomato_id"] == "ZOM888"
    assert data["daily_goal"] == "1500.00"
    assert data["reminder_enabled"] is False
    assert data["reminder_time"] == "21:30:00"


def test_change_password_revokes_old_tokens(client: TestClient) -> None:
    headers = _register_and_headers(client, phone="9123456781")

    wrong_old = client.put(
        "/api/v1/me/password",
        headers=headers,
        json={"old_password": "wrong", "new_password": "newpassword1"},
    )
    assert wrong_old.status_code == 400
    assert wrong_old.json()["code"] == "invalid_password"

    ok = client.put(
        "/api/v1/me/password",
        headers=headers,
        json={"old_password": "password1", "new_password": "newpassword1"},
    )
    assert ok.status_code == 200

    # Old token issued before password change is immediately revoked
    assert client.get("/api/v1/me", headers=headers).status_code == 401

    old_login = client.post(
        "/api/v1/auth/login",
        json={"phone": "9123456781", "password": "password1"},
    )
    assert old_login.status_code == 401

    new_login = client.post(
        "/api/v1/auth/login",
        json={"phone": "9123456781", "password": "newpassword1"},
    )
    assert new_login.status_code == 200
    new_headers = {"Authorization": f"Bearer {new_login.json()['access_token']}"}
    assert client.get("/api/v1/me", headers=new_headers).status_code == 200


def test_delete_me_requires_password_and_removes_user(client: TestClient) -> None:
    headers = _register_and_headers(client, phone="9123456782")

    bad_pw = client.request(
        "DELETE",
        "/api/v1/me",
        headers=headers,
        json={"password": "wrong"},
    )
    assert bad_pw.status_code == 400
    assert bad_pw.json()["code"] == "invalid_password"

    ok = client.request(
        "DELETE",
        "/api/v1/me",
        headers=headers,
        json={"password": "password1"},
    )
    assert ok.status_code == 200

    after_me = client.get("/api/v1/me", headers=headers)
    assert after_me.status_code == 401


def test_me_preferences_merge_and_reject_unknown_keys(client: TestClient) -> None:
    headers = _register_and_headers(client, phone="9123456783")

    initial = client.get("/api/v1/me", headers=headers)
    assert initial.status_code == 200
    assert initial.json()["preferences"] == {}

    patch1 = client.put(
        "/api/v1/me",
        headers=headers,
        json={
            "preferences": {
                "style": "regular",
                "mode": "dark",
                "high_contrast": False,
                "animation_tier": "balanced",
                "ride_buddy_enabled": True,
                "ride_buddy_frequency": "sometimes",
                "sounds_enabled": False,
                "haptics_enabled": True,
            }
        },
    )
    assert patch1.status_code == 200
    assert patch1.json()["preferences"]["style"] == "regular"
    assert patch1.json()["preferences"]["mode"] == "dark"

    # Second partial update merges rather than wiping prior keys
    patch2 = client.put(
        "/api/v1/me",
        headers=headers,
        json={"preferences": {"mode": "light", "high_contrast": True}},
    )
    assert patch2.status_code == 200
    prefs = patch2.json()["preferences"]
    assert prefs["mode"] == "light"
    assert prefs["high_contrast"] is True
    assert prefs["style"] == "regular"

    bad = client.put(
        "/api/v1/me",
        headers=headers,
        json={"preferences": {"unknown_key": 123}},
    )
    assert bad.status_code == 422
