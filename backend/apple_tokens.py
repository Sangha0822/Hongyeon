import os
import time

import httpx
import jwt

from auth import APPLE_AUDIENCE, APPLE_ISSUER

APPLE_TOKEN_URL = "https://appleid.apple.com/auth/token"
APPLE_REVOKE_URL = "https://appleid.apple.com/auth/revoke"


def _signing_key() -> str | None:
    """The Sign in with Apple private key (.p8), from Render's environment or a local file."""
    if os.environ.get("APPLE_SIGNIN_KEY_CONTENT"):
        return os.environ["APPLE_SIGNIN_KEY_CONTENT"]
    if os.environ.get("APPLE_SIGNIN_KEY_PATH"):
        with open(os.environ["APPLE_SIGNIN_KEY_PATH"]) as key_file:
            return key_file.read()
    return None


def make_client_secret() -> str | None:
    """Proves to Apple that a request comes from this app's server. Apple requires a JWT
    signed with the app's private key; it lives 5 minutes, so it is made fresh per request.
    None when the key isn't configured, and callers then skip talking to Apple."""
    key = _signing_key()
    key_id = os.environ.get("APPLE_SIGNIN_KEY_ID")
    team_id = os.environ.get("APPLE_TEAM_ID")
    if not (key and key_id and team_id):
        return None

    now = int(time.time())
    return jwt.encode(
        {"iss": team_id, "iat": now, "exp": now + 300, "aud": APPLE_ISSUER, "sub": APPLE_AUDIENCE},
        key,
        algorithm="ES256",
        headers={"kid": key_id},
    )


async def _post_to_apple(url: str, data: dict) -> httpx.Response:
    async with httpx.AsyncClient(timeout=10) as client:
        return await client.post(url, data=data)


async def exchange_code_for_refresh_token(authorization_code: str, expected_subject: str) -> str | None:
    """Swaps the one-time code from a sign-in for Apple's long-lived refresh token.
    Best-effort: any failure returns None, and sign-in carries on without a stored token."""
    try:
        # Inside the try: a broken key (bad paste, missing file) must not break sign-in.
        client_secret = make_client_secret()
        if client_secret is None:
            print("Apple code exchange skipped: Sign in with Apple key not configured")
            return None
        response = await _post_to_apple(APPLE_TOKEN_URL, {
            "client_id": APPLE_AUDIENCE,
            "client_secret": client_secret,
            "code": authorization_code,
            "grant_type": "authorization_code",
        })
        if response.status_code != 200:
            print(f"Apple code exchange failed: HTTP {response.status_code}")
            return None
        body = response.json()
        # The id_token came straight from Apple over HTTPS in reply to our signed request,
        # so its contents are trusted without re-checking the signature. It must name the
        # same Apple user who is signing in, or a code from another account was sent.
        subject = jwt.decode(body["id_token"], options={"verify_signature": False})["sub"]
        if subject != expected_subject:
            print("Apple code exchange rejected: the code belongs to a different Apple user")
            return None
        return body["refresh_token"]
    except Exception as e:
        print(f"Apple code exchange failed: {e}")
        return None


async def revoke_refresh_token(refresh_token: str) -> bool:
    """Tells Apple this app no longer has access to the user's Apple ID, as App Review
    requires on account deletion. Best-effort: a failure is logged and never raised."""
    try:
        client_secret = make_client_secret()
        if client_secret is None:
            print("Apple token revoke skipped: Sign in with Apple key not configured")
            return False
        response = await _post_to_apple(APPLE_REVOKE_URL, {
            "client_id": APPLE_AUDIENCE,
            "client_secret": client_secret,
            "token": refresh_token,
            "token_type_hint": "refresh_token",
        })
        print(f"Apple token revoke: HTTP {response.status_code}")
        return response.status_code == 200
    except Exception as e:
        print(f"Apple token revoke failed: {e}")
        return False
