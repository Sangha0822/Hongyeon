import os

# Set before the app is imported: database.py and auth.py read these at import time,
# and load_dotenv() never overrides a variable that is already set.
TEST_DATABASE_URL = os.environ.get("TEST_DATABASE_URL", "postgresql+asyncpg://localhost/hongyeon_test")
if not TEST_DATABASE_URL.rsplit("/", 1)[-1].endswith("_test"):
    # Every test run empties every table, so never point it at a real database.
    raise RuntimeError("Refusing to run: the test database's name must end in _test")
os.environ["DATABASE_URL"] = TEST_DATABASE_URL
os.environ["JWT_SECRET_KEY"] = "test-only-jwt-secret-never-used-outside-tests"

from types import SimpleNamespace

import pytest
import pytest_asyncio
from httpx import ASGITransport, AsyncClient
from sqlalchemy import text

import push
from database import async_session, engine
from main import app
from models import Base, User


@pytest_asyncio.fixture(scope="session", autouse=True)
async def database_schema():
    """Builds the tables from models.py once per run."""
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)
        await conn.run_sync(Base.metadata.create_all)
    yield
    await engine.dispose()


@pytest_asyncio.fixture(autouse=True)
async def empty_tables():
    """Empties every table after each test, so no test sees another's rows."""
    yield
    tables = ", ".join(table.name for table in Base.metadata.sorted_tables)
    async with engine.begin() as conn:
        await conn.execute(text(f"TRUNCATE {tables} CASCADE"))


class FakeAPNs:
    """Stands in for Apple's push service: records each push and answers as told."""

    def __init__(self):
        self.sent = []          # device tokens, in the order they were pushed
        self.servers = []       # "sandbox" or "production" for each push, same order
        self.requests = []      # the full requests, for checking what a push says
        self.answer = "Success"  # or "BadDeviceToken", "Unregistered", or an exception to raise
        self._server = None

    def client_for(self, environment):
        self._server = "production" if environment == "production" else "sandbox"
        return self

    async def send_notification(self, request):
        self.sent.append(request.device_token)
        self.requests.append(request)
        self.servers.append(self._server)
        if isinstance(self.answer, Exception):
            raise self.answer
        ok = self.answer == "Success"
        return SimpleNamespace(is_successful=ok, description=None if ok else self.answer)


@pytest.fixture(autouse=True)
def apns(monkeypatch):
    """Every test gets the fake, so no test can ever send a real push."""
    fake = FakeAPNs()
    monkeypatch.setattr(push, "get_apns_client", fake.client_for)
    return fake


@pytest_asyncio.fixture
async def client():
    """Sends requests straight into the FastAPI app, with no server or network."""
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
        yield client


@pytest.fixture
def make_user():
    """Creates a user row directly, skipping Apple/Google sign-in."""
    count = 0

    async def _make_user(name=None, anniversary=None, apns_token=None, provider="apple", apns_environment=None):
        nonlocal count
        count += 1
        async with async_session() as session:
            user = User(
                auth_provider=provider,
                provider_subject=f"test-subject-{count}",
                display_name=name,
                anniversary=anniversary,
                apns_token=apns_token,
                apns_environment=apns_environment,
            )
            session.add(user)
            await session.commit()
        return user

    return _make_user


class FakeApple:
    """Stands in for appleid.apple.com: records each request and answers as told."""

    def __init__(self):
        self.requests = []  # (url, form data) in order
        self.token_reply = (200, {"refresh_token": "apple-refresh-1", "id_token": None})
        self.revoke_reply = (200, {})

    async def post(self, url, data):
        import httpx
        import apple_tokens

        self.requests.append((url, data))
        status, body = self.token_reply if url == apple_tokens.APPLE_TOKEN_URL else self.revoke_reply
        if isinstance(status, Exception):
            raise status
        return httpx.Response(status, json=body)


@pytest.fixture(autouse=True)
def apple(monkeypatch):
    """Every test gets the fake, and no Apple key unless it asks for one (apple_key),
    so a real key added to .env can never be used by the tests."""
    import apple_tokens

    for name in ["APPLE_SIGNIN_KEY_CONTENT", "APPLE_SIGNIN_KEY_PATH", "APPLE_SIGNIN_KEY_ID", "APPLE_TEAM_ID"]:
        monkeypatch.delenv(name, raising=False)
    fake = FakeApple()
    monkeypatch.setattr(apple_tokens, "_post_to_apple", fake.post)
    return fake


@pytest.fixture
def apple_key(monkeypatch):
    """A throwaway Sign in with Apple key made in memory for this test; returns its public half."""
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric import ec

    private_key = ec.generate_private_key(ec.SECP256R1())
    pem = private_key.private_bytes(
        serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()
    ).decode()
    monkeypatch.setenv("APPLE_SIGNIN_KEY_CONTENT", pem)
    monkeypatch.setenv("APPLE_SIGNIN_KEY_ID", "TESTKEY001")
    monkeypatch.setenv("APPLE_TEAM_ID", "TESTTEAM01")
    return private_key.public_key()
