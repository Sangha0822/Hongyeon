from auth import create_session_token
from database import async_session
from models import User
from couples import start_couple


def auth(user):
    """Request headers signed in as this user."""
    return {"Authorization": f"Bearer {create_session_token(user.id)}"}


async def reload(user):
    """The user's row as it is in the database now."""
    async with async_session() as session:
        return await session.get(User, user.id)


async def pair(a, b):
    """Pairs two users directly, skipping the code flow, the same way a join does."""
    async with async_session() as session:
        first = await session.get(User, a.id)
        second = await session.get(User, b.id)
        await start_couple(session, creator=first, joiner=second)
        await session.commit()


async def anniversary_seen_by(client, user):
    """The couple's date as the app sees it."""
    return (await client.get("/me", headers=auth(user))).json()["anniversary"]
