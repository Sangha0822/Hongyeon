from types import SimpleNamespace
from uuid import UUID

import jwt

import apple_tokens
from database import async_session
from models import User
from routers import auth_routes
from helpers import auth, reload

APPLE_SUBJECT = "apple-user-1"


def _id_token(subject):
    # Only its "sub" is read; the server trusts it because it comes straight from Apple.
    return jwt.encode({"sub": subject}, "placeholder-key-the-server-never-checks", algorithm="HS256")


def _apple_says(monkeypatch, subject=APPLE_SUBJECT):
    monkeypatch.setattr(auth_routes, "verify_apple_identity_token",
                        lambda token: {"provider_subject": subject, "email": None})


async def _sign_in(client, code=None):
    body = {"identity_token": "anything"}
    if code is not None:
        body["authorization_code"] = code
    response = await client.post("/auth/apple", json=body)
    assert response.status_code == 200
    return response.json()["token"]


async def _user_from(client, session_token):
    me = (await client.get("/me", headers={"Authorization": f"Bearer {session_token}"})).json()
    return await reload(SimpleNamespace(id=UUID(me["id"])))


async def _store_refresh_token(user, refresh_token):
    async with async_session() as session:
        row = await session.get(User, user.id)
        row.apple_refresh_token = refresh_token
        await session.commit()


def _broken_keys(monkeypatch):
    """Yields once per realistic misconfiguration: a cut-off paste, and a Mac path copied to Render."""
    monkeypatch.setenv("APPLE_SIGNIN_KEY_ID", "TESTKEY001")
    monkeypatch.setenv("APPLE_TEAM_ID", "TESTTEAM01")
    monkeypatch.setenv("APPLE_SIGNIN_KEY_CONTENT", "-----BEGIN PRIVATE KEY-----\ncut off")
    yield
    monkeypatch.delenv("APPLE_SIGNIN_KEY_CONTENT")
    monkeypatch.setenv("APPLE_SIGNIN_KEY_PATH", "/no/such/AuthKey.p8")
    yield


# --- the client secret ---

def test_client_secret_is_signed_with_the_key_and_names_this_app(apple_key):
    secret = apple_tokens.make_client_secret()

    assert jwt.get_unverified_header(secret)["kid"] == "TESTKEY001"
    claims = jwt.decode(secret, apple_key, algorithms=["ES256"], audience="https://appleid.apple.com")
    assert claims["iss"] == "TESTTEAM01"
    assert claims["sub"] == "com.sanghajeon.Hongyeon"
    assert claims["exp"] - claims["iat"] == 300


def test_without_a_key_there_is_no_client_secret():
    assert apple_tokens.make_client_secret() is None


# --- sign-in stores the refresh token ---

async def test_sign_in_with_a_code_stores_apples_refresh_token(client, monkeypatch, apple, apple_key):
    _apple_says(monkeypatch)
    apple.token_reply = (200, {"refresh_token": "apple-refresh-1", "id_token": _id_token(APPLE_SUBJECT)})

    user = await _user_from(client, await _sign_in(client, code="one-time-code"))
    assert user.apple_refresh_token == "apple-refresh-1"

    url, form = apple.requests[0]
    assert url == "https://appleid.apple.com/auth/token"
    assert form["code"] == "one-time-code"
    assert form["grant_type"] == "authorization_code"
    assert form["client_id"] == "com.sanghajeon.Hongyeon"
    jwt.decode(form["client_secret"], apple_key, algorithms=["ES256"], audience="https://appleid.apple.com")


async def test_the_refresh_token_is_never_shown_by_me(client, monkeypatch, apple, apple_key):
    _apple_says(monkeypatch)
    apple.token_reply = (200, {"refresh_token": "apple-refresh-1", "id_token": _id_token(APPLE_SUBJECT)})
    session_token = await _sign_in(client, code="one-time-code")

    me = (await client.get("/me", headers={"Authorization": f"Bearer {session_token}"})).text
    assert "apple-refresh-1" not in me


async def test_a_code_for_a_different_apple_user_is_not_stored(client, monkeypatch, apple, apple_key):
    _apple_says(monkeypatch)
    apple.token_reply = (200, {"refresh_token": "someone-elses", "id_token": _id_token("another-apple-user")})

    user = await _user_from(client, await _sign_in(client, code="stolen-code"))
    assert user.apple_refresh_token is None


async def test_sign_in_still_works_when_apple_refuses_or_is_unreachable(client, monkeypatch, apple, apple_key):
    _apple_says(monkeypatch)
    for reply in [(400, {"error": "invalid_grant"}), (ConnectionError("Apple unreachable"), {})]:
        apple.token_reply = reply
        user = await _user_from(client, await _sign_in(client, code="one-time-code"))
        assert user.apple_refresh_token is None


async def test_sign_in_still_works_when_the_key_is_broken(client, monkeypatch, apple):
    _apple_says(monkeypatch)
    for _ in _broken_keys(monkeypatch):
        user = await _user_from(client, await _sign_in(client, code="one-time-code"))
        assert user.apple_refresh_token is None
    assert apple.requests == []


async def test_without_a_key_sign_in_works_and_apple_is_not_called(client, monkeypatch, apple):
    _apple_says(monkeypatch)
    user = await _user_from(client, await _sign_in(client, code="one-time-code"))
    assert user.apple_refresh_token is None
    assert apple.requests == []


async def test_signing_in_without_a_code_keeps_the_stored_token(client, monkeypatch, apple, apple_key):
    _apple_says(monkeypatch)
    apple.token_reply = (200, {"refresh_token": "apple-refresh-1", "id_token": _id_token(APPLE_SUBJECT)})
    await _sign_in(client, code="one-time-code")

    user = await _user_from(client, await _sign_in(client))  # an older app build sends no code
    assert user.apple_refresh_token == "apple-refresh-1"
    assert len(apple.requests) == 1


# --- deleting revokes it ---

async def test_deleting_an_apple_account_revokes_its_token(client, make_user, apple, apple_key):
    user = await make_user()
    await _store_refresh_token(user, "apple-refresh-1")

    response = await client.delete("/me", headers=auth(user))
    assert response.json() == {"deleted": True}

    url, form = apple.requests[-1]
    assert url == "https://appleid.apple.com/auth/revoke"
    assert form["token"] == "apple-refresh-1"
    assert form["token_type_hint"] == "refresh_token"
    assert form["client_id"] == "com.sanghajeon.Hongyeon"


async def test_the_account_is_deleted_even_if_apple_fails_to_revoke(client, make_user, apple, apple_key):
    for reply in [(500, {}), (ConnectionError("Apple unreachable"), {})]:
        user = await make_user()
        await _store_refresh_token(user, "apple-refresh-1")
        apple.revoke_reply = reply

        response = await client.delete("/me", headers=auth(user))
        assert response.json() == {"deleted": True}
        assert await reload(user) is None


async def test_deleting_an_account_without_a_token_does_not_call_apple(client, make_user, apple, apple_key):
    user = await make_user(provider="google")
    await client.delete("/me", headers=auth(user))
    assert apple.requests == []


async def test_the_account_is_deleted_even_if_the_key_is_broken(client, make_user, monkeypatch, apple):
    for _ in _broken_keys(monkeypatch):
        user = await make_user()
        await _store_refresh_token(user, "apple-refresh-1")

        response = await client.delete("/me", headers=auth(user))
        assert response.json() == {"deleted": True}
        assert await reload(user) is None
    assert apple.requests == []
