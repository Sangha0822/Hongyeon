from datetime import datetime, timedelta, timezone

from sqlalchemy import delete, select

from database import async_session
from models import Couple, User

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
