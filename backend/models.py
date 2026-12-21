from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column
from sqlalchemy import Boolean, Float, DateTime, Date, Integer, UniqueConstraint
from datetime import datetime, date
import uuid
from sqlalchemy import String, ForeignKey, Uuid
from sqlalchemy.orm import Mapped, mapped_column


class Base(DeclarativeBase):
    pass

class LocationState(Base):
    __tablename__ = "location_states"

    user_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("users.id"), primary_key=True)
    lat: Mapped[float] = mapped_column(Float)
    lng: Mapped[float] = mapped_column(Float)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))

class User(Base):
    __tablename__ = "users"
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key = True, default = uuid.uuid4)
    auth_provider: Mapped[str] = mapped_column(String)
    provider_subject: Mapped[str] = mapped_column(String, unique=True)
    email: Mapped[str | None] = mapped_column(String, nullable = True)
    partner_id: Mapped[uuid.UUID | None] = mapped_column(Uuid, ForeignKey("users.id"), nullable = True)
    apns_token: Mapped[str | None] = mapped_column(String, nullable=True)
    display_name: Mapped[str | None] = mapped_column(String(20), nullable=True)
    # A calendar day with no time zone, so both partners read the same date wherever they are.
    # Only this person's own answer before pairing; pairing moves it onto the couple.
    anniversary: Mapped[date | None] = mapped_column(Date, nullable=True)
    # Apple's long-lived token for this account, kept only so it can be revoked on deletion.
    # Useless on its own: using it needs the private key that lives in .env / Render.
    apple_refresh_token: Mapped[str | None] = mapped_column(String, nullable=True)
    # Which Apple push server apns_token belongs to: "sandbox" (Xcode builds) or "production".
    apns_environment: Mapped[str | None] = mapped_column(String, nullable=True)
    # When this person paused sharing their location, or None while sharing. While paused their
    # location row is deleted and new locations are ignored.
    sharing_paused_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    # When this person last nudged their partner; only the latest, used for the gap between pushes.
    last_nudge_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    # Hearts my partner has sent since I last opened the app; shown as one heart jar, then reset.
    unseen_hearts: Mapped[int] = mapped_column(Integer, default=0, server_default="0")

class PairingCode(Base):
    __tablename__ = "pairing_codes"
    code: Mapped[str] = mapped_column(String, primary_key = True)
    creator_id: Mapped[uuid.UUID] = mapped_column(Uuid,ForeignKey("users.id"))
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))


class Couple(Base):
    """Two people while paired, and for 30 days after they disconnect, so pairing the same two
    accounts again brings back what they shared. The ids are stored lower first, so each pair
    of people has exactly one row."""
    __tablename__ = "couples"
    __table_args__ = (UniqueConstraint("user_a_id", "user_b_id"),)
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_a_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("users.id"))
    user_b_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("users.id"))
    anniversary: Mapped[date | None] = mapped_column(Date, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    # None while together; set on disconnect, and the couple is deleted 30 days later.
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

class Plan(Base):
    """Something a couple has planned, on calendar days (no times, so both partners' phones
    agree whatever their time zones). Deleted with its couple."""
    __tablename__ = "plans"
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    couple_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("couples.id", ondelete="CASCADE"), index=True)
    created_by: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("users.id"))
    title: Mapped[str] = mapped_column(String(40))
    kind: Mapped[str] = mapped_column(String(20))  # meetup, call, special_day or other
    start_date: Mapped[date] = mapped_column(Date)
    end_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    place: Mapped[str | None] = mapped_column(String(40), nullable=True)
    note: Mapped[str | None] = mapped_column(String(200), nullable=True)
    is_tentative: Mapped[bool] = mapped_column(Boolean, default=False)
    # Who marked it "not sure yet", so the other one is asked to confirm. None once confirmed.
    tentative_by: Mapped[uuid.UUID | None] = mapped_column(Uuid, ForeignKey("users.id"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
