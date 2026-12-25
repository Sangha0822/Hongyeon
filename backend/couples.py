import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import delete, select

from database import async_session
from models import Couple, LocationState, Plan, User

# How long a disconnected couple's plans and date wait, in case the same two pair again.
KEEP_AFTER_DISCONNECT = timedelta(days=30)


def _ordered(first_id, second_id):
    return (first_id, second_id) if first_id < second_id else (second_id, first_id)


async def _find(session, first_id, second_id) -> Couple | None:
    a, b = _ordered(first_id, second_id)
    result = await session.execute(select(Couple).where(Couple.user_a_id == a, Couple.user_b_id == b))
    return result.scalar_one_or_none()


async def start_couple(session, creator: User, joiner: User) -> Couple:
    """Pairs two users. The same two pairing again get their old couple back, plans and date
    included; anyone else starts fresh. Their own pre-pairing dates move onto the couple."""
    creator.partner_id = joiner.id
    joiner.partner_id = creator.id

    couple = await _find(session, creator.id, joiner.id)
    if couple is None:
        a, b = _ordered(creator.id, joiner.id)
        couple = Couple(user_a_id=a, user_b_id=b, created_at=datetime.now(timezone.utc))
        session.add(couple)
    couple.ended_at = None
    # The couple's own date wins; otherwise the creator's answer, then the joiner's.
    couple.anniversary = couple.anniversary or creator.anniversary or joiner.anniversary
    creator.anniversary = None
    joiner.anniversary = None
    return couple


async def current_couple(session, user: User) -> Couple | None:
    if user.partner_id is None:
        return None
    couple = await _find(session, user.id, user.partner_id)
    return couple if couple is not None and couple.ended_at is None else None


async def end_couple(session, user: User) -> None:
    """Unpairs a user; their couple waits KEEP_AFTER_DISCONNECT in case they reconnect."""
    couple = await current_couple(session, user)
    if couple is not None:
        couple.ended_at = datetime.now(timezone.utc)


async def delete_couples_of(session, user_id) -> None:
    """For account deletion: every couple the user was part of goes now, plans included."""
    await session.execute(delete(Couple).where((Couple.user_a_id == user_id) | (Couple.user_b_id == user_id)))


async def delete_expired_couples() -> int:
    """Deletes couples that ended more than KEEP_AFTER_DISCONNECT ago; their plans go with them
    (ON DELETE CASCADE). Returns how many were deleted."""
    cutoff = datetime.now(timezone.utc) - KEEP_AFTER_DISCONNECT
    async with async_session() as session:
        result = await session.execute(delete(Couple).where(Couple.ended_at < cutoff).returning(Couple.id))
        removed = len(result.all())
        await session.commit()
    return removed


# For App Review: a reviewer signs in alone, so a reserved code (DEMO_PAIRING_CODE, set only in
# Render) pairs them with a demo partner instead of a person. A made-up spot near the middle of
# the US, so Compass has a distance and a direction; it isn't anyone's real location.
DEMO_LOCATION = (39.5, -98.35)


async def start_demo_couple(session, joiner: User) -> User:
    """Creates a fresh demo partner for this reviewer, with a location, a meetup and a few
    hearts waiting, so every screen has something to show."""
    now = datetime.now(timezone.utc)
    demo = User(id=uuid.uuid4(), auth_provider="demo", provider_subject=f"demo-{uuid.uuid4()}", display_name="Demo")
    session.add(demo)
    await session.flush()
    couple = await start_couple(session, creator=demo, joiner=joiner)
    await session.flush()

    session.add(LocationState(user_id=demo.id, lat=DEMO_LOCATION[0], lng=DEMO_LOCATION[1], updated_at=now))
    first_day = (now + timedelta(days=21)).date()
    session.add(Plan(couple_id=couple.id, created_by=demo.id, title="Our next visit", kind="meetup",
                     start_date=first_day, end_date=first_day + timedelta(days=4), place="Somewhere new",
                     is_tentative=False, created_at=now))
    joiner.unseen_hearts = (joiner.unseen_hearts or 0) + 5
    return demo


async def delete_unpaired_demo_partners() -> int:
    """Deletes demo partners nobody is paired with any more, with their couples and location.
    Returns how many were deleted."""
    async with async_session() as session:
        result = await session.execute(select(User.id).where(User.auth_provider == "demo", User.partner_id.is_(None)))
        ids = list(result.scalars())
        if ids:
            await session.execute(delete(Couple).where(Couple.user_a_id.in_(ids) | Couple.user_b_id.in_(ids)))
            await session.execute(delete(LocationState).where(LocationState.user_id.in_(ids)))
            await session.execute(delete(User).where(User.id.in_(ids)))
            await session.commit()
    return len(ids)
