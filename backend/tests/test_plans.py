import pytest

from helpers import auth, pair

SEOUL = {"title": "Winter in Seoul", "kind": "meetup", "start": "2026-12-20", "end": "2026-12-27", "place": "Seoul"}


async def couple(make_user):
    alex = await make_user(name="Alex")
    mina = await make_user(name="Mina", apns_token="mina-phone")
    await pair(alex, mina)
    return alex, mina


async def add(client, user, plan=SEOUL):
    return await client.post("/plans", headers=auth(user), json=plan)


async def plans_seen_by(client, user):
    return (await client.get("/plans", headers=auth(user))).json()["plans"]


async def test_a_plan_i_add_shows_for_both_of_us(client, make_user):
    alex, mina = await couple(make_user)

    response = await add(client, alex)

    assert response.status_code == 200
    plan = response.json()
    assert plan["title"] == "Winter in Seoul"
    assert plan["kind"] == "meetup"
    assert (plan["start"], plan["end"], plan["place"]) == ("2026-12-20", "2026-12-27", "Seoul")
    assert plan["note"] is None
    assert plan["tentative"] is False
    assert plan["created_by"] == str(alex.id)
    assert await plans_seen_by(client, alex) == [plan]
    assert await plans_seen_by(client, mina) == [plan]


async def test_adding_editing_and_deleting_each_refresh_my_partner(client, make_user, apns):
    alex, _ = await couple(make_user)

    plan = (await add(client, alex)).json()
    await client.put(f"/plans/{plan['id']}", headers=auth(alex), json={**SEOUL, "title": "Seoul again"})
    await client.delete(f"/plans/{plan['id']}", headers=auth(alex))

    assert apns.sent == ["mina-phone"] * 3


async def test_my_partner_can_confirm_my_maybe_plan(client, make_user):
    alex, mina = await couple(make_user)
    plan = (await add(client, alex, {**SEOUL, "tentative": True})).json()

    response = await client.put(f"/plans/{plan['id']}", headers=auth(mina), json={**SEOUL, "tentative": False})

    assert response.status_code == 200
    assert response.json()["tentative"] is False
    assert response.json()["created_by"] == str(alex.id)  # still Alex's idea


async def test_a_deleted_plan_is_gone_for_both(client, make_user):
    alex, mina = await couple(make_user)
    plan = (await add(client, alex)).json()

    response = await client.delete(f"/plans/{plan['id']}", headers=auth(mina))

    assert response.status_code == 200
    assert await plans_seen_by(client, alex) == []


async def test_other_couples_cant_see_or_touch_our_plans(client, make_user):
    alex, _ = await couple(make_user)
    plan = (await add(client, alex)).json()
    jamie = await make_user(name="Jamie")
    sam = await make_user(name="Sam")
    await pair(jamie, sam)

    assert await plans_seen_by(client, jamie) == []
    edit = await client.put(f"/plans/{plan['id']}", headers=auth(jamie), json=SEOUL)
    removal = await client.delete(f"/plans/{plan['id']}", headers=auth(jamie))

    assert (edit.status_code, removal.status_code) == (404, 404)


async def test_unpaired_users_have_no_plans_and_cant_add_one(client, make_user):
    loner = await make_user()

    assert await plans_seen_by(client, loner) == []
    assert (await add(client, loner)).status_code == 409


async def test_text_is_trimmed_and_blank_extras_become_empty(client, make_user):
    alex, _ = await couple(make_user)

    plan = (await add(client, alex, {**SEOUL, "title": "  Seoul  ", "place": "   ", "note": " bring the polaroid "})).json()

    assert (plan["title"], plan["place"], plan["note"]) == ("Seoul", None, "bring the polaroid")


async def test_a_last_day_equal_to_the_first_means_one_day(client, make_user):
    alex, _ = await couple(make_user)
    plan = (await add(client, alex, {**SEOUL, "end": "2026-12-20"})).json()
    assert plan["end"] is None


@pytest.mark.parametrize("change", [
    {"title": "   "},
    {"title": "x" * 41},
    {"kind": "party"},
    {"end": "2026-12-19"},  # before the first day
    {"place": "x" * 41},
    {"note": "x" * 201},
    {"start": "1899-12-31"},
])
async def test_bad_plans_are_rejected(client, make_user, change):
    alex, _ = await couple(make_user)
    assert (await add(client, alex, {**SEOUL, **change})).status_code == 422


async def test_plans_need_a_signed_in_user(client):
    assert (await client.get("/plans")).status_code in (401, 403)


async def test_a_maybe_plan_remembers_who_marked_it(client, make_user):
    alex, _ = await couple(make_user)
    plan = (await add(client, alex, {**SEOUL, "tentative": True})).json()
    assert plan["tentative_by"] == str(alex.id)


async def test_confirming_clears_who_marked_it(client, make_user):
    alex, mina = await couple(make_user)
    plan = (await add(client, alex, {**SEOUL, "tentative": True})).json()

    confirmed = (await client.put(f"/plans/{plan['id']}", headers=auth(mina), json=SEOUL)).json()

    assert confirmed["tentative_by"] is None


async def test_marking_it_maybe_again_makes_it_my_idea_to_confirm(client, make_user):
    # Alex adds a maybe, Mina confirms, then Mina has second thoughts: now Alex confirms.
    alex, mina = await couple(make_user)
    plan = (await add(client, alex, {**SEOUL, "tentative": True})).json()
    await client.put(f"/plans/{plan['id']}", headers=auth(mina), json=SEOUL)

    again = (await client.put(f"/plans/{plan['id']}", headers=auth(mina), json={**SEOUL, "tentative": True})).json()

    assert again["tentative_by"] == str(mina.id)
    assert again["created_by"] == str(alex.id)


async def test_editing_a_maybe_plan_keeps_who_marked_it(client, make_user):
    alex, mina = await couple(make_user)
    plan = (await add(client, alex, {**SEOUL, "tentative": True})).json()

    edited = (await client.put(f"/plans/{plan['id']}", headers=auth(mina),
                               json={**SEOUL, "title": "Seoul, maybe", "tentative": True})).json()

    assert edited["tentative_by"] == str(alex.id)
