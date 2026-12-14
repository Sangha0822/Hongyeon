from database import async_session
from models import LocationState
from helpers import auth, pair, reload

# Made-up coordinates, not real places.
HERE = {"lat": 1.5, "lng": 2.5}


async def pause(client, user):
    return await client.put("/me/sharing", headers=auth(user), json={"paused": True})


async def resume(client, user):
    return await client.put("/me/sharing", headers=auth(user), json={"paused": False})


async def test_pausing_deletes_my_location(client, make_user):
    mina = await make_user()
    await client.post("/location", headers=auth(mina), json=HERE)

    response = await pause(client, mina)

    assert response.status_code == 200
    assert response.json()["paused"] is True
    async with async_session() as session:
        assert await session.get(LocationState, mina.id) is None


async def test_partner_sees_paused_instead_of_a_location(client, make_user):
    mina = await make_user()
    jamie = await make_user()
    await pair(mina, jamie)
    await client.post("/location", headers=auth(mina), json=HERE)
    await pause(client, mina)

    body = (await client.get("/location", headers=auth(jamie))).json()

    assert body["paired"] is True
    assert body["paused"] is True
    assert body["paused_at"] is not None
    assert (body["lat"], body["lng"], body["updated_at"]) == (None, None, None)


async def test_locations_sent_while_paused_are_not_stored_or_pushed(client, make_user, apns):
    mina = await make_user()
    jamie = await make_user(apns_token="jamie-phone")
    await pair(mina, jamie)
    await pause(client, mina)
    apns.sent.clear()

    # e.g. one background update iOS had already queued before the pause.
    response = await client.post("/location", headers=auth(mina), json=HERE)

    assert response.status_code == 200
    assert response.json() == {"status": "paused"}
    async with async_session() as session:
        assert await session.get(LocationState, mina.id) is None
    assert apns.sent == []


async def test_resuming_lets_a_fresh_location_through(client, make_user):
    mina = await make_user()
    jamie = await make_user()
    await pair(mina, jamie)
    await pause(client, mina)

    response = await resume(client, mina)
    await client.post("/location", headers=auth(mina), json=HERE)

    assert response.json()["paused"] is False
    body = (await client.get("/location", headers=auth(jamie))).json()
    assert body["paused"] is False
    assert body["paused_at"] is None
    assert (body["lat"], body["lng"]) == (1.5, 2.5)


async def test_pausing_and_resuming_push_the_partner(client, make_user, apns):
    mina = await make_user()
    jamie = await make_user(apns_token="jamie-phone")
    await pair(mina, jamie)

    await pause(client, mina)
    await resume(client, mina)

    assert apns.sent == ["jamie-phone", "jamie-phone"]


async def test_pausing_while_unpaired_pushes_nobody(client, make_user, apns):
    mina = await make_user()
    await pause(client, mina)
    assert apns.sent == []


async def test_pausing_twice_keeps_the_first_time(client, make_user):
    mina = await make_user()
    await pause(client, mina)
    first = (await reload(mina)).sharing_paused_at

    await pause(client, mina)

    assert (await reload(mina)).sharing_paused_at == first


async def test_me_shows_my_own_pause(client, make_user):
    mina = await make_user()
    assert (await client.get("/me", headers=auth(mina))).json()["sharing_paused"] is False

    await pause(client, mina)

    assert (await client.get("/me", headers=auth(mina))).json()["sharing_paused"] is True


async def test_pausing_needs_a_signed_in_user(client):
    response = await client.put("/me/sharing", json={"paused": True})
    assert response.status_code in (401, 403)
