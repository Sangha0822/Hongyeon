from datetime import datetime, timedelta, timezone
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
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
    # Wording candidates, chosen in the dev menu while I try them (#198).
    style: Literal["hearts", "thinking", "short", "title"] = "hearts"


def nudge_alert(style: str, name: str, count: int) -> dict:
    if style == "thinking":
        return {"body": f"{name} is thinking of you ♡" + (f" ×{count}" if count > 1 else "")}
    if style == "short":
        return {"body": f"{count} ♡ from {name}" if count > 1 else f"♡ from {name}"}
    if style == "title":
        return {"title": name, "body": "Thinking of you ♡" + (f" ×{count}" if count > 1 else "")}
    return {"body": f"{name} sent you {count} hearts ♡" if count > 1 else f"{name} sent you a heart ♡"}


@router.post("/nudge")
async def send_nudge(request: NudgeRequest, current_user: User = Depends(get_current_user)):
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
        await session.commit()

    name = user.display_name or "Your partner"
    alert = nudge_alert(request.style, name, request.count)
    # The app reads this to play the heart shower when my partner opens it.
    data = {"nudge": {"count": request.count, "from": name}}
    await send_alert_push(partner.id, partner.apns_token, partner.apns_environment, alert, data)
    return {"status": "sent"}
