from datetime import datetime, timezone
from fastapi import APIRouter, Depends
from pydantic import BaseModel
from database import async_session
from models import LocationState, User
from push import send_silent_push
from dependencies import get_current_user

router = APIRouter()


class Location(BaseModel):
    lat: float
    lng: float

@router.post("/location")
async def post_location(location: Location, current_user: User = Depends(get_current_user)):
    # Paused: iOS may still deliver an update queued before the pause, so the server decides.
    # Answered with 200 so the phone doesn't retry it.
    if current_user.sharing_paused_at is not None:
        return {"status": "paused"}

    async with async_session() as session:
        state = await session.get(LocationState, current_user.id)
        if state is None:
            state = LocationState(user_id=current_user.id)
            session.add(state)
        state.lat = location.lat
        state.lng = location.lng
        state.updated_at = datetime.now(timezone.utc)
        await session.commit()

    if current_user.partner_id is not None:
        async with async_session() as session:
            partner = await session.get(User, current_user.partner_id)
        if partner is not None:
            await send_silent_push(partner.id, partner.apns_token, partner.apns_environment)

    return {"status": "received"}

@router.get("/location")
async def get_location(current_user: User = Depends(get_current_user)):
    if current_user.partner_id is None:
        return {"paired": False, "paused": False, "paused_at": None, "lat": None, "lng": None, "updated_at": None}

    async with async_session() as session:
        partner = await session.get(User, current_user.partner_id)
        state = await session.get(LocationState, current_user.partner_id)

    if partner is not None and partner.sharing_paused_at is not None:
        return {"paired": True, "paused": True, "paused_at": partner.sharing_paused_at,
                "lat": None, "lng": None, "updated_at": None}

    if state is None:
        return {"paired": True, "paused": False, "paused_at": None, "lat": None, "lng": None, "updated_at": None}

    return {"paired": True, "paused": False, "paused_at": None,
            "lat": state.lat, "lng": state.lng, "updated_at": state.updated_at}
