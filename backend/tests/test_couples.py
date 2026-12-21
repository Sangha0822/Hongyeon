from datetime import date, datetime, timedelta, timezone

from sqlalchemy import func, select

from couples import KEEP_AFTER_DISCONNECT, delete_expired_couples
from database import async_session
from models import Couple, Plan
from helpers import anniversary_seen_by, auth, pair

SEOUL = {"title": "Winter in Seoul", "kind": "meetup", "start": "2026-12-20"}


async def _count(model):
    async with async_session() as session:
        return await session.scalar(select(func.count()).select_from(model))


async def _join(client, creator, joiner):
    code = (await client.post("/pairing/create", headers=auth(creator))).json()["code"]
    return await client.post("/pairing/join", headers=auth(joiner), json={"code": code})


async def _end_couple(days_ago):
    async with async_session() as session:
        couple = (await session.execute(select(Couple))).scalar_one()
        couple.ended_at = datetime.now(timezone.utc) - timedelta(days=days_ago)
        await session.commit()


async def test_reconnecting_brings_back_our_plans_and_date(client, make_user):
    alex = await make_user(anniversary=date(2023, 7, 15))
    mina = await make_user()
    await _join(client, alex, mina)
    await client.post("/plans", headers=auth(alex), json=SEOUL)
    await client.post("/pairing/unpair", headers=auth(mina))
    assert (await client.get("/plans", headers=auth(alex))).json()["plans"] == []

    await _join(client, mina, alex)

    plans = (await client.get("/plans", headers=auth(mina))).json()["plans"]
    assert [plan["title"] for plan in plans] == ["Winter in Seoul"]
    assert await anniversary_seen_by(client, mina) == "2023-07-15"


async def test_a_new_partner_never_sees_old_plans(client, make_user):
    alex = await make_user()
    mina = await make_user()
    jamie = await make_user()
    await _join(client, alex, mina)
    await client.post("/plans", headers=auth(alex), json=SEOUL)
    await client.post("/pairing/unpair", headers=auth(alex))

    await _join(client, alex, jamie)

    assert (await client.get("/plans", headers=auth(jamie))).json()["plans"] == []
    assert (await client.get("/plans", headers=auth(alex))).json()["plans"] == []


async def test_a_reunited_couple_without_a_date_takes_a_new_answer(client, make_user):
    alex = await make_user()
    mina = await make_user()
    await _join(client, alex, mina)
    await client.post("/pairing/unpair", headers=auth(alex))
    await client.put("/me/anniversary", headers=auth(alex), json={"anniversary": "2024-02-14"})

    await _join(client, alex, mina)

    assert await anniversary_seen_by(client, mina) == "2024-02-14"


async def test_cleanup_removes_couples_ended_over_30_days_ago_with_their_plans(make_user, client):
    alex = await make_user()
    mina = await make_user()
    await pair(alex, mina)
    await client.post("/plans", headers=auth(alex), json=SEOUL)
    await client.post("/pairing/unpair", headers=auth(alex))
    await _end_couple(days_ago=KEEP_AFTER_DISCONNECT.days + 1)

    removed = await delete_expired_couples()

    assert removed == 1
    assert (await _count(Couple), await _count(Plan)) == (0, 0)


async def test_cleanup_keeps_recently_ended_and_current_couples(make_user, client):
    alex = await make_user()
    mina = await make_user()
    await pair(alex, mina)
    await client.post("/plans", headers=auth(alex), json=SEOUL)
    await client.post("/pairing/unpair", headers=auth(alex))
    await _end_couple(days_ago=KEEP_AFTER_DISCONNECT.days - 1)
    jamie = await make_user()
    sam = await make_user()
    await pair(jamie, sam)

    assert await delete_expired_couples() == 0
    assert (await _count(Couple), await _count(Plan)) == (2, 1)


async def test_deleting_an_account_deletes_the_couple_and_plans_right_away(make_user, client):
    alex = await make_user()
    mina = await make_user()
    await pair(alex, mina)
    await client.post("/plans", headers=auth(alex), json=SEOUL)

    await client.delete("/me", headers=auth(mina))

    assert (await _count(Couple), await _count(Plan)) == (0, 0)
