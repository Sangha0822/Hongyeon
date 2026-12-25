import asyncio
import random
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import or_, update

from database import async_session
from models import User
from push import send_alert_push
from dependencies import get_current_user

router = APIRouter()

# The app already batches a burst of taps into one request; this only stops a flood.
NUDGE_GAP = timedelta(seconds=2)


class NudgeRequest(BaseModel):
    count: int = Field(ge=1, le=9999)  # taps in one combo


# One line is picked at random for each nudge, so it never feels automatic: (one tap, a combo).
NUDGE_LINES = [
    ("{name} sent you a heart ♡", "{name} sent you {count} hearts ♡"),
    ("{name} is thinking of you ♡", "{name} is thinking of you ×{count} ♡"),
    ("{name} misses you ♡", "{name} misses you ×{count} ♡"),
    ("{name} sent love from across the miles ♡", "{name} sent {count} hearts from across the miles ♡"),
]


# App Review's demo partner sends hearts back after a short pause, so a reviewer sees a real
# notification arrive and the heart jar fill, not only the sending side.
DEMO_REPLY_DELAY = 5  # seconds


def nudge_text(name: str, count: int) -> str:
    one_tap, combo = random.choice(NUDGE_LINES)
    return (combo if count > 1 else one_tap).format(name=name, count=count)


async def demo_hearts_back(sender_id) -> None:
    await asyncio.sleep(DEMO_REPLY_DELAY)
    count = random.randint(1, 5)
    async with async_session() as session:
        await session.execute(update(User).where(User.id == sender_id).values(unseen_hearts=User.unseen_hearts + count))
        await session.commit()
        sender = await session.get(User, sender_id)
    await send_alert_push(sender.id, sender.apns_token, sender.apns_environment, {"body": nudge_text("Demo", count)})


@router.post("/nudge")
async def send_nudge(request: NudgeRequest, background_tasks: BackgroundTasks,
                     current_user: User = Depends(get_current_user)):
    now = datetime.now(timezone.utc)
    async with async_session() as session:
        user = await session.get(User, current_user.id)
        partner = await session.get(User, user.partner_id) if user.partner_id else None
        if partner is None:
            raise HTTPException(status_code=409, detail="Not paired")

        # Check and claim the gap in one UPDATE, so two requests at once can't both pass.
        claimed = await session.execute(
            update(User)
            .where(User.id == user.id, or_(User.last_nudge_at.is_(None), User.last_nudge_at <= now - NUDGE_GAP))
            .values(last_nudge_at=now)
            .returning(User.id)
        )
        if claimed.scalar_one_or_none() is None:
            raise HTTPException(status_code=429, detail="Too soon", headers={"Retry-After": str(int(NUDGE_GAP.total_seconds()))})
        # Added inside the database, so two additions at once can't overwrite each other.
        await session.execute(
            update(User).where(User.id == partner.id).values(unseen_hearts=User.unseen_hearts + request.count)
        )
        await session.commit()

    name = user.display_name or "Your partner"
    alert = {"body": nudge_text(name, request.count)}
    await send_alert_push(partner.id, partner.apns_token, partner.apns_environment, alert)
    if partner.auth_provider == "demo":
        # Runs after the response, so the reviewer's tap isn't kept waiting.
        background_tasks.add_task(demo_hearts_back, user.id)
    return {"status": "sent"}


@router.post("/nudge/claim")
async def claim_hearts(current_user: User = Depends(get_current_user)):
    """Hands over the hearts my partner sent since I last looked, and resets them, so the app
    shows them once as one heart jar."""
    async with async_session() as session:
        # Locks my row until the commit: a second claim at the same moment waits, then reads 0.
        user = await session.get(User, current_user.id, with_for_update=True)
        count = user.unseen_hearts
        user.unseen_hearts = 0
        partner = await session.get(User, user.partner_id) if user.partner_id else None
        await session.commit()

    if partner is None:
        # Hearts from before a disconnect are cleared, not shown.
        return {"count": 0, "from": None}
    return {"count": count, "from": partner.display_name or "Your partner"}
