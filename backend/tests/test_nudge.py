from datetime import datetime, timedelta, timezone

import pytest
from aioapns import PushType

from database import async_session
from models import User
from helpers import auth, pair


async def nudge(client, user, count=1, style=None):
    body = {"count": count}
    if style is not None:
        body["style"] = style
    return await client.post("/nudge", headers=auth(user), json=body)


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


async def test_the_push_carries_the_count_and_name_for_the_heart_shower(client, make_user, apns):
    alex, _ = await couple(make_user)

    await nudge(client, alex, count=12)

    assert apns.requests[0].message["nudge"] == {"count": 12, "from": "Alex"}



async def test_a_huge_combo_is_fine(client, make_user, apns):
    alex, _ = await couple(make_user)

    response = await nudge(client, alex, count=9999)

    assert response.status_code == 200
    assert apns.requests[0].message["aps"]["alert"] == {"body": "Alex sent you 9999 hearts ♡"}


@pytest.mark.parametrize("style, count, alert", [
    ("thinking", 1, {"body": "Alex is thinking of you ♡"}),
    ("thinking", 3, {"body": "Alex is thinking of you ♡ ×3"}),
    ("short", 1, {"body": "♡ from Alex"}),
    ("short", 3, {"body": "3 ♡ from Alex"}),
    ("title", 1, {"title": "Alex", "body": "Thinking of you ♡"}),
    ("title", 3, {"title": "Alex", "body": "Thinking of you ♡ ×3"}),
])
async def test_each_wording_style(client, make_user, apns, style, count, alert):
    alex, _ = await couple(make_user)

    await nudge(client, alex, count=count, style=style)

    assert apns.requests[0].message["aps"]["alert"] == alert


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


@pytest.mark.parametrize("body", [{"count": 0}, {"count": 10000}, {"count": 1, "style": "shouting"}])
async def test_bad_requests_are_rejected(client, make_user, apns, body):
    alex, _ = await couple(make_user)

    response = await client.post("/nudge", headers=auth(alex), json=body)

    assert response.status_code == 422
    assert apns.sent == []


async def test_nudging_needs_a_signed_in_user(client):
    response = await client.post("/nudge", json={"count": 1})
    assert response.status_code in (401, 403)
