from datetime import date, datetime, timedelta, timezone
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy import delete, select
from database import async_session
from models import LocationState, PairingCode, User
from auth import verify_apple_identity_token, verify_google_identity_token, create_session_token
from dependencies import get_current_user
from push import send_silent_push
from couples import current_couple, delete_couples_of
from apple_tokens import exchange_code_for_refresh_token, revoke_refresh_token

router = APIRouter()

class AppleAuthRequest(BaseModel):
    identity_token: str
    # Apple's one-time code from the same sign-in. Optional so older app builds still sign in.
    authorization_code: str | None = None

@router.post("/auth/apple")
async def auth_apple(request: AppleAuthRequest):
    claims = verify_apple_identity_token(request.identity_token)

    # Kept so the account's Apple access can be revoked if it's ever deleted. Done before
    # opening the database session, so no connection is held while waiting on Apple.
    refresh_token = None
    if request.authorization_code:
        refresh_token = await exchange_code_for_refresh_token(
            request.authorization_code, expected_subject=claims["provider_subject"]
        )

    async with async_session() as session:
        result = await session.execute(
            select(User).where(User.provider_subject == claims["provider_subject"])
        )
        user = result.scalar_one_or_none()
        if user is None:
            user = User(
                auth_provider="apple",
                provider_subject=claims["provider_subject"],
                email=claims.get("email"),
            )
            session.add(user)
        if refresh_token is not None:
            user.apple_refresh_token = refresh_token
        await session.commit()
        token = create_session_token(str(user.id))
    return {"token": token}

class GoogleAuthRequest(BaseModel):
    identity_token: str

@router.post("/auth/google")
async def auth_google(request: GoogleAuthRequest):
    claims = verify_google_identity_token(request.identity_token)
    async with async_session() as session:
        result = await session.execute(
            select(User).where(User.provider_subject == claims["provider_subject"])
        )
        user = result.scalar_one_or_none()
        if user is None:
            user = User(
                auth_provider="google",
                provider_subject=claims["provider_subject"],
                email=claims.get("email"),
            )
            session.add(user)
            await session.commit()
        token = create_session_token(str(user.id))
    return {"token": token}

@router.get("/me")
async def read_me(current_user: User = Depends(get_current_user)):
    paired_bool = False if current_user.partner_id is None else True

    # The partner's name, for screens that show both of you. Only the name is shared,
    # nothing else about the partner's account.
    partner_name = None
    anniversary = current_user.anniversary  # my own answer while unpaired
    if current_user.partner_id is not None:
        async with async_session() as session:
            partner = await session.get(User, current_user.partner_id)
            if partner is not None:
                partner_name = partner.display_name
            couple = await current_couple(session, current_user)
            anniversary = couple.anniversary if couple is not None else None

    return {"id": str(current_user.id), "email": current_user.email, "auth_provider": current_user.auth_provider, "paired": paired_bool, "display_name": current_user.display_name, "partner_name": partner_name, "anniversary": anniversary.isoformat() if anniversary else None, "sharing_paused": current_user.sharing_paused_at is not None}

class NameRequest(BaseModel):
    display_name: str

@router.put("/me/name")
async def update_name(request: NameRequest, current_user: User = Depends(get_current_user)):
    name = request.display_name.strip()
    if len(name) == 0 or len(name) > 20:
        raise HTTPException(status_code=422, detail="Name must be 1 to 20 characters")

    async with async_session() as session:
        user = await session.get(User, current_user.id)
        user.display_name = name
        await session.commit()

    return {"display_name": name}

class AnniversaryRequest(BaseModel):
    anniversary: date

@router.put("/me/anniversary")
async def update_anniversary(request: AnniversaryRequest, current_user: User = Depends(get_current_user)):
    # One day of slack: the server runs on UTC, and in time zones ahead of UTC
    # (like Korea) the user's "today" is still tomorrow here for part of the day.
    latest_allowed = datetime.now(timezone.utc).date() + timedelta(days=1)
    if request.anniversary > latest_allowed:
        raise HTTPException(status_code=422, detail="Anniversary can't be in the future")
    if request.anniversary < date(1900, 1, 1):
        raise HTTPException(status_code=422, detail="Anniversary is too far in the past")

    partner = None
    async with async_session() as session:
        user = await session.get(User, current_user.id)
        # Paired, the date belongs to the couple, so both partners read the same one.
        couple = await current_couple(session, user)
        if couple is not None:
            couple.anniversary = request.anniversary
            partner = await session.get(User, user.partner_id)
        else:
            user.anniversary = request.anniversary
        await session.commit()

    # Sent after the commit, so the partner's phone refreshes into the saved date.
    if partner is not None:
        await send_silent_push(partner.id, partner.apns_token, partner.apns_environment)

    return {"anniversary": request.anniversary.isoformat()}

class SharingRequest(BaseModel):
    paused: bool

@router.put("/me/sharing")
async def update_sharing(request: SharingRequest, current_user: User = Depends(get_current_user)):
    partner = None
    async with async_session() as session:
        user = await session.get(User, current_user.id)
        if request.paused:
            # Pausing again keeps the first time, so "paused since" doesn't jump.
            if user.sharing_paused_at is None:
                user.sharing_paused_at = datetime.now(timezone.utc)
            # Nothing about where this person is stays on the server while paused.
            state = await session.get(LocationState, user.id)
            if state is not None:
                await session.delete(state)
        else:
            user.sharing_paused_at = None
        if user.partner_id is not None:
            partner = await session.get(User, user.partner_id)
        await session.commit()

    # After the commit, so the partner's phone refreshes into "paused" (or back to a distance).
    if partner is not None:
        await send_silent_push(partner.id, partner.apns_token, partner.apns_environment)

    return {"paused": request.paused}

@router.delete("/me")
async def delete_account(current_user: User = Depends(get_current_user)):
    partner = None
    async with async_session() as session:
        user = await session.get(User, current_user.id)
        apple_refresh_token = user.apple_refresh_token

        # Free the partner first, the same way unpair does: their row points at this one.
        if user.partner_id is not None:
            partner = await session.get(User, user.partner_id)
            if partner is not None:
                partner.partner_id = None

        # Every couple this person was part of goes now, with its plans and date: deleting an
        # account deletes, with no 30-day wait.
        await delete_couples_of(session, user.id)

        # Everything else that points at this user goes before the user row itself;
        # Postgres refuses to delete a row that other rows still reference.
        await session.execute(delete(LocationState).where(LocationState.user_id == user.id))
        await session.execute(delete(PairingCode).where(PairingCode.creator_id == user.id))
        await session.delete(user)

        # One commit: if anything fails, nothing is deleted.
        await session.commit()

    if partner is not None:
        await send_silent_push(partner.id, partner.apns_token, partner.apns_environment)

    # After the commit, so the account is gone even if Apple can't be reached.
    if apple_refresh_token:
        await revoke_refresh_token(apple_refresh_token)

    return {"deleted": True}
