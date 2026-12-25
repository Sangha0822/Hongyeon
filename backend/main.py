import asyncio
from contextlib import asynccontextmanager

from fastapi import FastAPI
from sqlalchemy import text
from couples import delete_expired_couples, delete_unpaired_demo_partners
from database import engine
from routers import auth_routes, location, pairing, device, nudge, plans


async def clean_up_daily():
    """Deletes couples that disconnected more than 30 days ago, and App Review's demo partners
    once they're unpaired, at startup and then once a day. The privacy policy promises the first,
    so a failed run is logged and retried the next day."""
    while True:
        try:
            removed = await delete_expired_couples()
            demos = await delete_unpaired_demo_partners()
            print(f"Couple cleanup: removed {removed}, demo partners: {demos}")
        except Exception as e:
            print(f"Couple cleanup failed: {e}")
        await asyncio.sleep(24 * 60 * 60)


@asynccontextmanager
async def lifespan(app):
    cleanup = asyncio.create_task(clean_up_daily())
    yield
    cleanup.cancel()


app = FastAPI(lifespan=lifespan)

@app.get("/health")
async def health_check():
    async with engine.connect() as conn:
        await conn.execute(text("SELECT 1"))
    return {"status": "ok", "db": "connected"}

app.include_router(auth_routes.router)
app.include_router(location.router)
app.include_router(pairing.router)
app.include_router(device.router)
app.include_router(nudge.router)
app.include_router(plans.router)
