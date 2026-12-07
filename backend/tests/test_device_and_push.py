import push
from helpers import auth, pair, reload


# --- POST /device-token and DELETE /device-token/{token} ---

async def test_registering_saves_the_token(client, make_user):
    user = await make_user()
    response = await client.post("/device-token", headers=auth(user), json={"token": "phone-1"})
    assert response.json() == {"status": "registered"}
    assert (await reload(user)).apns_token == "phone-1"


async def test_registering_saves_which_push_server_the_token_is_for(client, make_user):
    user = await make_user()
    await client.post("/device-token", headers=auth(user), json={"token": "phone-1", "environment": "production"})
    assert (await reload(user)).apns_environment == "production"


async def test_a_token_without_an_environment_is_from_an_older_xcode_build(client, make_user):
    user = await make_user()
    await client.post("/device-token", headers=auth(user), json={"token": "phone-1"})
    assert (await reload(user)).apns_environment == "sandbox"


async def test_an_unknown_environment_is_refused(client, make_user):
    user = await make_user()
    response = await client.post("/device-token", headers=auth(user), json={"token": "phone-1", "environment": "staging"})
    assert response.status_code == 422
    assert (await reload(user)).apns_token is None


async def test_a_phone_signing_into_another_account_moves_its_token(client, make_user):
    first_account = await make_user(apns_token="shared-phone")
    second_account = await make_user()

    await client.post("/device-token", headers=auth(second_account), json={"token": "shared-phone"})
    assert (await reload(first_account)).apns_token is None
    assert (await reload(second_account)).apns_token == "shared-phone"


async def test_removing_your_current_token_clears_it(client, make_user):
    user = await make_user(apns_token="phone-1")
    response = await client.delete("/device-token/phone-1", headers=auth(user))
    assert response.json() == {"status": "removed"}
    assert (await reload(user)).apns_token is None


async def test_removing_an_old_token_keeps_the_newer_one(client, make_user):
    user = await make_user(apns_token="new-phone")
    response = await client.delete("/device-token/old-phone", headers=auth(user))
    assert response.json() == {"status": "unchanged"}
    assert (await reload(user)).apns_token == "new-phone"


# --- send_silent_push ---

async def test_push_without_a_token_sends_nothing(make_user, apns):
    user = await make_user()
    await push.send_silent_push(user.id, None, None)
    assert apns.sent == []


async def test_each_push_goes_to_the_server_its_token_belongs_to(make_user, apns):
    user = await make_user()
    await push.send_silent_push(user.id, "testflight-phone", "production")
    await push.send_silent_push(user.id, "xcode-phone", "sandbox")
    await push.send_silent_push(user.id, "token-from-before-this-field", None)
    assert apns.servers == ["production", "sandbox", "sandbox"]


async def test_every_partner_push_uses_the_partners_server(client, make_user, apns):
    """Join, anniversary, location, unpair and delete each look up the partner's environment."""
    me = await make_user()
    partner = await make_user(apns_token="partner-phone", apns_environment="production")

    code = (await client.post("/pairing/create", headers=auth(partner))).json()["code"]
    await client.post("/pairing/join", headers=auth(me), json={"code": code})
    await client.put("/me/anniversary", headers=auth(me), json={"anniversary": "2024-05-01"})
    await client.post("/location", headers=auth(me), json={"lat": 1.0, "lng": 2.0})
    await client.post("/pairing/unpair", headers=auth(me))
    await pair(me, partner)
    await client.delete("/me", headers=auth(me))

    assert apns.sent == ["partner-phone"] * 5
    assert apns.servers == ["production"] * 5


async def test_push_success_keeps_the_token(make_user, apns):
    user = await make_user(apns_token="phone-1")
    await push.send_silent_push(user.id, "phone-1", "sandbox")
    assert apns.sent == ["phone-1"]
    assert (await reload(user)).apns_token == "phone-1"


async def test_push_to_a_dead_token_forgets_it(make_user, apns):
    for answer in ["BadDeviceToken", "Unregistered"]:
        user = await make_user(apns_token="dead-phone")
        apns.answer = answer
        await push.send_silent_push(user.id, "dead-phone", "sandbox")
        assert (await reload(user)).apns_token is None, answer


async def test_a_late_rejection_of_an_old_token_keeps_the_newer_one(make_user, apns):
    user = await make_user(apns_token="new-phone")
    apns.answer = "BadDeviceToken"
    await push.send_silent_push(user.id, "old-phone", "sandbox")
    assert (await reload(user)).apns_token == "new-phone"


async def test_a_push_failure_is_never_raised(make_user, apns):
    user = await make_user(apns_token="phone-1")
    apns.answer = ConnectionError("Apple unreachable")
    await push.send_silent_push(user.id, "phone-1", "sandbox")  # must not raise
    assert (await reload(user)).apns_token == "phone-1"
