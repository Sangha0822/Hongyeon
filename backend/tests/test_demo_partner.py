import pytest
from sqlalchemy import func, select

from couples import delete_unpaired_demo_partners
from database import async_session
from models import LocationState, Plan, User
from helpers import auth, pair, reload

DEMO_CODE = "REVIEW1"


@pytest.fixture
def demo_code(monkeypatch):
    monkeypatch.setenv("DEMO_PAIRING_CODE", DEMO_CODE)


async def join(client, user, code=DEMO_CODE):
    return await client.post("/pairing/join", headers=auth(user), json={"code": code})


async def _partner(user):
    me = await reload(user)
    async with async_session() as session:
        return await session.get(User, me.partner_id)


async def test_the_demo_code_pairs_a_reviewer_with_a_demo_partner(client, make_user, demo_code):
    reviewer = await make_user(name="Reviewer")

    response = await join(client, reviewer, "hy-review1")  # typed however the app allows

    assert response.status_code == 200
    partner = await _partner(reviewer)
    assert partner.display_name == "Demo"
    assert partner.auth_provider == "demo"
    assert (await client.get("/me", headers=auth(reviewer))).json()["partner_name"] == "Demo"


async def test_the_demo_partner_has_a_location_a_plan_and_hearts_waiting(client, make_user, demo_code):
    reviewer = await make_user(name="Reviewer")
    await join(client, reviewer)

    location = (await client.get("/location", headers=auth(reviewer))).json()
    plans = (await client.get("/plans", headers=auth(reviewer))).json()["plans"]
    hearts = (await client.post("/nudge/claim", headers=auth(reviewer))).json()

    assert location["lat"] is not None and location["lng"] is not None
    assert [plan["kind"] for plan in plans] == ["meetup"]
    assert hearts == {"count": 5, "from": "Demo"}


async def test_each_reviewer_gets_their_own_demo_partner(client, make_user, demo_code):
    first = await make_user()
    second = await make_user()

    await join(client, first)
    await join(client, second)

    assert (await _partner(first)).id != (await _partner(second)).id


async def test_without_the_setting_the_demo_code_is_just_a_wrong_code(client, make_user, monkeypatch):
    monkeypatch.delenv("DEMO_PAIRING_CODE", raising=False)
    reviewer = await make_user()

    response = await join(client, reviewer)

    assert response.status_code == 400
    assert response.json()["detail"]["code"] == "code_not_found"


async def test_someone_already_paired_cant_use_it(client, make_user, demo_code):
    alex = await make_user()
    mina = await make_user()
    await pair(alex, mina)

    response = await join(client, alex)

    assert response.json()["detail"]["code"] == "already_paired"


async def test_cleanup_removes_demo_partners_no_longer_paired(client, make_user, demo_code):
    reviewer = await make_user()
    await join(client, reviewer)
    demo = await _partner(reviewer)
    await client.post("/pairing/unpair", headers=auth(reviewer))

    removed = await delete_unpaired_demo_partners()

    assert removed == 1
    assert await reload(demo) is None
    async with async_session() as session:
        assert await session.get(LocationState, demo.id) is None


async def test_cleanup_keeps_paired_demo_partners_and_real_people(client, make_user, demo_code):
    reviewer = await make_user()
    await join(client, reviewer)
    loner = await make_user()

    assert await delete_unpaired_demo_partners() == 0
    assert await reload(loner) is not None
    assert (await _partner(reviewer)).display_name == "Demo"


@pytest.fixture
def instant_reply(monkeypatch):
    """No waiting in tests, and a fixed number of hearts back."""
    from routers import nudge as nudge_router
    monkeypatch.setattr(nudge_router, "DEMO_REPLY_DELAY", 0)
    monkeypatch.setattr(nudge_router.random, "randint", lambda low, high: 3)


async def test_demo_hearts_you_back_with_a_notification(client, make_user, apns, demo_code, instant_reply):
    reviewer = await make_user(name="Reviewer", apns_token="reviewer-phone")
    await join(client, reviewer)
    await client.post("/nudge/claim", headers=auth(reviewer))  # the 5 waiting at the start
    apns.sent.clear()

    await client.post("/nudge", headers=auth(reviewer), json={"count": 4})

    assert apns.sent == ["reviewer-phone"]
    assert "Demo" in apns.requests[-1].message["aps"]["alert"]["body"]
    hearts = (await client.post("/nudge/claim", headers=auth(reviewer))).json()
    assert hearts == {"count": 3, "from": "Demo"}


async def test_a_real_partner_doesnt_heart_back_automatically(client, make_user, apns, instant_reply):
    alex = await make_user(name="Alex", apns_token="alex-phone")
    mina = await make_user(name="Mina", apns_token="mina-phone")
    await pair(alex, mina)

    await client.post("/nudge", headers=auth(alex), json={"count": 4})

    assert apns.sent == ["mina-phone"]
    assert (await client.post("/nudge/claim", headers=auth(alex))).json()["count"] == 0
