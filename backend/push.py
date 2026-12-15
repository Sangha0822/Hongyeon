import os
import uuid
from aioapns import APNs, NotificationRequest, PushType
from database import async_session
from models import User

apns_clients = {}

def get_apns_client(environment: str | None):
    """One client per Apple push server. Xcode builds get sandbox tokens; TestFlight and
    App Store builds get production ones, and each only works on its own server.
    No environment means a token registered before the app said which, all from Xcode."""
    use_sandbox = environment != "production"
    if use_sandbox not in apns_clients:
        if os.environ.get("APNS_KEY_CONTENT"):
            apns_key = os.environ["APNS_KEY_CONTENT"]
        else:
            apns_key = open(os.environ["APNS_KEY_PATH"]).read()

        apns_clients[use_sandbox] = APNs(
            key=apns_key,
            key_id=os.environ["APNS_KEY_ID"],
            team_id=os.environ["APNS_TEAM_ID"],
            topic=os.environ["APNS_TOPIC"],
            use_sandbox=use_sandbox,
        )
    return apns_clients[use_sandbox]


async def send_silent_push(user_id: uuid.UUID, device_token: str | None, environment: str | None) -> None:
    """Wakes the user's app in the background so it refreshes. Shows nothing on screen.

    Best-effort: a failed push is logged and never raised, so it can't turn the
    request that triggered it into an error. The app also refreshes on its own when opened.
    """
    await _send(user_id, device_token, environment, {"aps": {"content-available": 1}}, PushType.BACKGROUND)


async def send_alert_push(user_id: uuid.UUID, device_token: str | None, environment: str | None, alert: dict, data: dict) -> None:
    """Shows a notification on the user's phone, even when the app is closed. Best-effort, like
    the silent push. thread-id groups repeated ones into one stack on the Lock Screen; data rides
    along outside "aps" for the app to read."""
    message = {"aps": {"alert": alert, "sound": "default", "thread-id": "nudge"}, **data}
    await _send(user_id, device_token, environment, message, PushType.ALERT)


async def _send(user_id: uuid.UUID, device_token: str | None, environment: str | None, message: dict, push_type: PushType) -> None:
    if not device_token:
        return

    push_request = NotificationRequest(
        device_token=device_token,
        message=message,
        push_type=push_type,
    )
    try:
        response = await get_apns_client(environment).send_notification(push_request)
        print(f"Push send result: is_successful={response.is_successful}, description={response.description}")

        # Apple says this token will never work again (e.g. the app was deleted), so forget it,
        # unless the phone has already registered a newer token in the meantime.
        if response.description in ("BadDeviceToken", "Unregistered"):
            async with async_session() as session:
                user = await session.get(User, user_id)
                if user is not None and user.apns_token == device_token:
                    user.apns_token = None
                    await session.commit()
    except Exception as e:
        print(f"Push send failed: {e}")
