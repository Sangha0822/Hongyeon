import uuid
from datetime import date, datetime, timezone
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field, field_validator, model_validator
from sqlalchemy import select

from couples import current_couple
from database import async_session
from dependencies import get_current_user
from models import Plan, User
from push import send_silent_push

router = APIRouter()


class PlanRequest(BaseModel):
    title: str
    kind: Literal["meetup", "call", "special_day", "other"]
    start: date = Field(ge=date(1900, 1, 1), le=date(2200, 12, 31))
    end: date | None = None  # last day of a multi-day plan
    place: str | None = None
    note: str | None = None
    tentative: bool = False  # "not sure yet"; either partner can confirm it

    @field_validator("title", "place", "note")
    @classmethod
    def trimmed(cls, value):
        return value.strip() if value is not None else None

    @model_validator(mode="after")
    def check(self):
        if not 1 <= len(self.title) <= 40:
            raise ValueError("Title must be 1 to 40 characters")
        if self.place is not None and len(self.place) > 40:
            raise ValueError("Place must be at most 40 characters")
        if self.note is not None and len(self.note) > 200:
            raise ValueError("Note must be at most 200 characters")
        if self.end is not None and self.end < self.start:
            raise ValueError("The last day can't be before the first")
        # Blank extras are stored as nothing, and a last day equal to the first is one day.
        self.place = self.place or None
        self.note = self.note or None
        if self.end == self.start:
            self.end = None
        return self


def plan_json(plan: Plan) -> dict:
    return {
        "id": str(plan.id),
        "title": plan.title,
        "kind": plan.kind,
        "start": plan.start_date.isoformat(),
        "end": plan.end_date.isoformat() if plan.end_date else None,
        "place": plan.place,
        "note": plan.note,
        "tentative": plan.is_tentative,
        "tentative_by": str(plan.tentative_by) if plan.tentative_by else None,
        "created_by": str(plan.created_by),
    }


def apply(plan: Plan, request: PlanRequest, user_id: uuid.UUID) -> None:
    # Whoever turns a plan into a maybe is the one waiting for a yes; editing a plan that's
    # already a maybe doesn't change that.
    if request.tentative and not plan.is_tentative:
        plan.tentative_by = user_id
    elif not request.tentative:
        plan.tentative_by = None
    plan.title = request.title
    plan.kind = request.kind
    plan.start_date = request.start
    plan.end_date = request.end
    plan.place = request.place
    plan.note = request.note
    plan.is_tentative = request.tentative


async def refresh_partner(user_id: uuid.UUID) -> None:
    """Silent push so my partner's Home and Plans pick up the change."""
    async with async_session() as session:
        user = await session.get(User, user_id)
        partner = await session.get(User, user.partner_id) if user.partner_id else None
    if partner is not None:
        await send_silent_push(partner.id, partner.apns_token, partner.apns_environment)


async def our_plan(session, user: User, plan_id: uuid.UUID) -> Plan:
    """A plan of my current couple, or 404: another couple's plan looks the same as none."""
    couple = await current_couple(session, user)
    plan = await session.get(Plan, plan_id)
    if couple is None or plan is None or plan.couple_id != couple.id:
        raise HTTPException(status_code=404, detail="Plan not found")
    return plan


@router.get("/plans")
async def list_plans(current_user: User = Depends(get_current_user)):
    async with async_session() as session:
        couple = await current_couple(session, current_user)
        if couple is None:
            return {"plans": []}
        result = await session.execute(
            select(Plan).where(Plan.couple_id == couple.id).order_by(Plan.start_date, Plan.created_at)
        )
        return {"plans": [plan_json(plan) for plan in result.scalars()]}


@router.post("/plans")
async def add_plan(request: PlanRequest, current_user: User = Depends(get_current_user)):
    async with async_session() as session:
        couple = await current_couple(session, current_user)
        if couple is None:
            raise HTTPException(status_code=409, detail="Not paired")
        plan = Plan(couple_id=couple.id, created_by=current_user.id, created_at=datetime.now(timezone.utc))
        apply(plan, request, current_user.id)
        session.add(plan)
        await session.commit()
        body = plan_json(plan)

    await refresh_partner(current_user.id)
    return body


@router.put("/plans/{plan_id}")
async def edit_plan(plan_id: uuid.UUID, request: PlanRequest, current_user: User = Depends(get_current_user)):
    async with async_session() as session:
        plan = await our_plan(session, current_user, plan_id)
        apply(plan, request, current_user.id)
        await session.commit()
        body = plan_json(plan)

    await refresh_partner(current_user.id)
    return body


@router.delete("/plans/{plan_id}")
async def delete_plan(plan_id: uuid.UUID, current_user: User = Depends(get_current_user)):
    async with async_session() as session:
        plan = await our_plan(session, current_user, plan_id)
        await session.delete(plan)
        await session.commit()

    await refresh_partner(current_user.id)
    return {"deleted": True}
