from datetime import date, datetime, timedelta, timezone

from sqlalchemy import func, select

from database import async_session
from models import LocationState, PairingCode, User
from helpers import anniversary_seen_by, auth, pair, reload


async def _count(model, **filters):
    async with async_session() as session:
        query = select(func.count()).select_from(model).filter_by(**filters)
        return await session.scalar(query)


async def test_deleting_requires_sign_in(client):
    response = await client.delete("/me")
    assert response.status_code == 401


async def test_deleting_removes_the_account_and_signs_it_out(client, make_user):
    user = await make_user(name="Mina")
    headers = auth(user)

    response = await client.delete("/me", headers=headers)
    assert response.status_code == 200
    assert response.json() == {"deleted": True}
    assert await reload(user) is None
    # The old session token now points at nothing, so it stops working.
    assert (await client.get("/me", headers=headers)).status_code == 401


async def test_deleting_removes_your_location_and_pairing_codes(client, make_user):
    user = await make_user()
    await client.post("/location", headers=auth(user), json={"lat": 1.5, "lng": 2.5})
    await client.post("/pairing/create", headers=auth(user))

    await client.delete("/me", headers=auth(user))
    assert await _count(LocationState, user_id=user.id) == 0
    assert await _count(PairingCode, creator_id=user.id) == 0


async def test_deleting_while_paired_frees_the_partner_and_pushes_them(client, make_user, apns):
    mina = await make_user(anniversary=date(2022, 5, 1))
    jamie = await make_user(anniversary=date(2022, 5, 1), apns_token="jamie-phone")
    await pair(mina, jamie)
    await client.post("/location", headers=auth(jamie), json={"lat": 3.5, "lng": 4.5})

    await client.delete("/me", headers=auth(mina))

    jamie_now = await reload(jamie)
    assert jamie_now.partner_id is None
    assert await anniversary_seen_by(client, jamie) is None  # the date belonged to the couple
    assert await _count(LocationState, user_id=jamie.id) == 1  # their own data stays
    assert apns.sent == ["jamie-phone"]
    # The partner's account keeps working and can pair again.
    assert (await client.get("/me", headers=auth(jamie))).json()["paired"] is False


async def test_deleting_leaves_everyone_else_untouched(client, make_user):
    leaving = await make_user()
    other = await make_user(name="Other", apns_token="other-phone")
    other_partner = await make_user()
    await pair(other, other_partner)
    async with async_session() as session:
        session.add(PairingCode(code="KEEP22", creator_id=other_partner.id,
                                expires_at=datetime.now(timezone.utc) + timedelta(hours=1)))
        await session.commit()

    await client.delete("/me", headers=auth(leaving))

    assert (await reload(other)).partner_id == other_partner.id
    assert (await reload(other)).apns_token == "other-phone"
    assert await _count(PairingCode, code="KEEP22") == 1
    assert await _count(User) == 2


async def test_deleting_when_not_paired_sends_no_push(client, make_user, apns):
    user = await make_user(apns_token="my-phone")
    await client.delete("/me", headers=auth(user))
    assert apns.sent == []
