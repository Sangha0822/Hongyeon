from datetime import datetime, timedelta, timezone

import pytest
from aioapns import PushType

from database import async_session
from models import User
from helpers import auth, pair
from routers import nudge as nudge_router


@pytest.fixture(autouse=True)
def first_line(monkeypatch):
    """Pins the random wording to the first line, so the tests can check exact text."""
    monkeypatch.setattr(nudge_router.random, "choice", lambda lines: lines[0])


async def nudge(client, user, count=1):
    return await client.post("/nudge", headers=auth(user), json={"count": count})


async def couple(make_user, apns_environment=None):
    alex = await make_user(name="Alex")
    mina = await make_user(name="Mina", apns_token="mina-phone", apns_environment=apns_environment)
    await pair(alex, mina)
    return alex, mina


async def test_nudge_shows_a_notification_on_my_partners_phone(client, make_user, apns):
    alex, _ = await couple(make_user)

    response = await nudge(client, alex)

    assert response.status_code == 200
    assert apns.sent == ["mina-phone"]
    request = apns.requests[0]
    assert request.push_type == PushType.ALERT
    assert request.message["aps"]["alert"] == {"body": "Alex sent you a heart ♡"}
    assert request.message["aps"]["sound"] == "default"


async def test_a_combo_becomes_one_push_with_the_count(client, make_user, apns):
    alex, _ = await couple(make_user)

    await nudge(client, alex, count=12)

    assert len(apns.sent) == 1
    assert apns.requests[0].message["aps"]["alert"] == {"body": "Alex sent you 12 hearts ♡"}


async def test_a_huge_combo_is_fine(client, make_user, apns):
    alex, _ = await couple(make_user)

    response = await nudge(client, alex, count=9999)

    assert response.status_code == 200
    assert apns.requests[0].message["aps"]["alert"] == {"body": "Alex sent you 9999 hearts ♡"}


@pytest.mark.parametrize("count, line, body", [
    (1, 1, "Alex is thinking of you ♡"),
    (3, 1, "Alex is thinking of you ×3 ♡"),
    (1, 2, "Alex misses you ♡"),
    (3, 2, "Alex misses you ×3 ♡"),
    (1, 3, "Alex sent love from across the miles ♡"),
    (3, 3, "Alex sent 3 hearts from across the miles ♡"),
])
async def test_each_line_in_the_rotation(client, make_user, apns, monkeypatch, count, line, body):
    monkeypatch.setattr(nudge_router.random, "choice", lambda lines: lines[line])
    alex, _ = await couple(make_user)

    await nudge(client, alex, count=count)

    assert apns.requests[0].message["aps"]["alert"] == {"body": body}


async def test_an_old_dev_builds_style_field_is_ignored(client, make_user, apns):
    alex, _ = await couple(make_user)

    response = await client.post("/nudge", headers=auth(alex), json={"count": 1, "style": "title"})

    assert response.status_code == 200
    assert apns.requests[0].message["aps"]["alert"] == {"body": "Alex sent you a heart ♡"}


async def test_a_second_nudge_right_away_is_refused(client, make_user, apns):
    alex, _ = await couple(make_user)
    await nudge(client, alex)

    response = await nudge(client, alex)

    assert response.status_code == 429
    assert response.headers["Retry-After"] == "2"
    assert apns.sent == ["mina-phone"]


async def test_a_nudge_after_the_gap_goes_through(client, make_user, apns):
    alex, _ = await couple(make_user)
    await nudge(client, alex)
    async with async_session() as session:
        user = await session.get(User, alex.id)
        user.last_nudge_at = datetime.now(timezone.utc) - timedelta(seconds=3)
        await session.commit()

    response = await nudge(client, alex)

    assert response.status_code == 200
    assert apns.sent == ["mina-phone", "mina-phone"]


async def test_my_partners_gap_doesnt_limit_me(client, make_user, apns):
    alex, mina = await couple(make_user)
    await nudge(client, mina)

    response = await nudge(client, alex)

    assert response.status_code == 200


async def test_production_builds_get_the_production_push_server(client, make_user, apns):
    alex, _ = await couple(make_user, apns_environment="production")
    await nudge(client, alex)
    assert apns.servers == ["production"]


async def test_nudging_while_unpaired_is_refused(client, make_user, apns):
    alex = await make_user(name="Alex")

    response = await nudge(client, alex)

    assert response.status_code == 409
    assert apns.sent == []


async def test_a_partner_without_a_push_token_still_counts_as_sent(client, make_user, apns):
    alex = await make_user(name="Alex")
    mina = await make_user(name="Mina")
    await pair(alex, mina)

    response = await nudge(client, alex)

    assert response.status_code == 200
    assert apns.sent == []


@pytest.mark.parametrize("body", [{"count": 0}, {"count": 10000}, {}])
async def test_bad_requests_are_rejected(client, make_user, apns, body):
    alex, _ = await couple(make_user)

    response = await client.post("/nudge", headers=auth(alex), json=body)

    assert response.status_code == 422
    assert apns.sent == []


async def test_nudging_needs_a_signed_in_user(client):
    response = await client.post("/nudge", json={"count": 1})
    assert response.status_code in (401, 403)


async def let_alex_nudge_again(alex):
    """Moves Alex's last nudge back past the gap, as if a few seconds had passed."""
    async with async_session() as session:
        user = await session.get(User, alex.id)
        user.last_nudge_at = datetime.now(timezone.utc) - timedelta(seconds=3)
        await session.commit()


async def claim(client, user):
    return await client.post("/nudge/claim", headers=auth(user))


async def test_hearts_add_up_until_my_partner_opens_the_app(client, make_user, apns):
    alex, mina = await couple(make_user)
    for count in (2, 6, 10):
        await nudge(client, alex, count=count)
        await let_alex_nudge_again(alex)

    response = await claim(client, mina)

    assert response.status_code == 200
    assert response.json() == {"count": 18, "from": "Alex"}


async def test_claimed_hearts_are_not_shown_twice(client, make_user, apns):
    alex, mina = await couple(make_user)
    await nudge(client, alex, count=7)
    await claim(client, mina)

    response = await claim(client, mina)

    assert response.json()["count"] == 0


async def test_hearts_after_a_claim_start_a_new_total(client, make_user, apns):
    alex, mina = await couple(make_user)
    await nudge(client, alex, count=7)
    await claim(client, mina)
    await let_alex_nudge_again(alex)
    await nudge(client, alex, count=3)

    assert (await claim(client, mina)).json()["count"] == 3


async def test_a_refused_nudge_adds_nothing(client, make_user, apns):
    alex, mina = await couple(make_user)
    await nudge(client, alex, count=2)
    await nudge(client, alex, count=50)  # inside the gap: 429

    assert (await claim(client, mina)).json()["count"] == 2


async def test_claiming_after_a_disconnect_clears_old_hearts(client, make_user, apns):
    alex, mina = await couple(make_user)
    await nudge(client, alex, count=4)
    await client.post("/pairing/unpair", headers=auth(alex))

    response = await claim(client, mina)

    assert response.json() == {"count": 0, "from": None}
    assert (await claim(client, mina)).json()["count"] == 0


async def test_claiming_needs_a_signed_in_user(client):
    response = await client.post("/nudge/claim")
    assert response.status_code in (401, 403)
