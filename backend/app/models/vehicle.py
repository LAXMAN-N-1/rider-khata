import uuid
from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    Index,
    Numeric,
    Text,
    UniqueConstraint,
    func,
    text,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base


class Vehicle(Base):
    """Rider vehicle configuration for fuel mileage and range tracking."""

    __tablename__ = "vehicles"
    __table_args__ = (
        CheckConstraint(
            "tank_capacity_l IS NULL OR tank_capacity_l > 0",
            name="ck_vehicles_tank_capacity_positive",
        ),
        CheckConstraint(
            "initial_odometer_km IS NULL OR initial_odometer_km >= 0",
            name="ck_vehicles_initial_odometer_non_negative",
        ),
        Index("ix_vehicles_user_archived", "user_id", "archived_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
        server_default=text("gen_random_uuid()"),
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
    )
    name: Mapped[str] = mapped_column(
        Text,
        nullable=False,
        default="My bike",
        server_default=text("'My bike'"),
    )
    fuel_type: Mapped[str] = mapped_column(
        Text,
        nullable=False,
        default="petrol",
        server_default=text("'petrol'"),
    )
    tank_capacity_l: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    initial_odometer_km: Mapped[Decimal | None] = mapped_column(Numeric(8, 1), nullable=True)
    archived_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )


class FuelLog(Base):
    """Fuel refill log linked to a rider's Petrol spend entry."""

    __tablename__ = "fuel_logs"
    __table_args__ = (
        CheckConstraint("odometer_km >= 0", name="ck_fuel_logs_odometer_non_negative"),
        CheckConstraint("litres > 0", name="ck_fuel_logs_litres_positive"),
        CheckConstraint("price_per_litre > 0", name="ck_fuel_logs_price_positive"),
        CheckConstraint("amount > 0", name="ck_fuel_logs_amount_positive"),
        UniqueConstraint("user_id", "client_id", name="uq_fuel_logs_user_client_id"),
        Index(
            "ix_fuel_logs_user_vehicle_odo",
            "user_id",
            "vehicle_id",
            "odometer_km",
        ),
        Index("ix_fuel_logs_spend_entry", "spend_entry_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
        server_default=text("gen_random_uuid()"),
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
    )
    vehicle_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("vehicles.id", ondelete="CASCADE"),
        nullable=False,
    )
    log_date: Mapped[date] = mapped_column(Date, nullable=False)
    odometer_km: Mapped[Decimal] = mapped_column(Numeric(8, 1), nullable=False)
    litres: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False)
    price_per_litre: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False)
    amount: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    is_full_tank: Mapped[bool] = mapped_column(
        Boolean,
        nullable=False,
        default=True,
        server_default=text("true"),
    )
    odometer_reset: Mapped[bool] = mapped_column(
        Boolean,
        nullable=False,
        default=False,
        server_default=text("false"),
    )
    mileage_confirmed: Mapped[bool] = mapped_column(
        Boolean,
        nullable=False,
        default=False,
        server_default=text("false"),
    )
    spend_entry_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("spend_entries.id", ondelete="SET NULL"),
        nullable=True,
    )
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    pump: Mapped[str | None] = mapped_column(Text, nullable=True)
    client_id: Mapped[uuid.UUID | None] = mapped_column(UUID(as_uuid=True), nullable=True)
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )


class OdometerReading(Base):
    """Standalone daily odometer snapshot for deriving daily km ridden."""

    __tablename__ = "odometer_readings"
    __table_args__ = (
        CheckConstraint("odometer_km >= 0", name="ck_odometer_readings_km_non_negative"),
        UniqueConstraint("user_id", "client_id", name="uq_odometer_readings_user_client_id"),
        Index("ix_odometer_readings_user_date", "user_id", "reading_date"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
        server_default=text("gen_random_uuid()"),
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
    )
    vehicle_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("vehicles.id", ondelete="CASCADE"),
        nullable=False,
    )
    reading_date: Mapped[date] = mapped_column(Date, nullable=False)
    odometer_km: Mapped[Decimal] = mapped_column(Numeric(8, 1), nullable=False)
    source: Mapped[str] = mapped_column(
        Text,
        nullable=False,
        default="manual",
        server_default=text("'manual'"),
    )
    income_entry_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("income_entries.id", ondelete="SET NULL"),
        nullable=True,
    )
    client_id: Mapped[uuid.UUID | None] = mapped_column(UUID(as_uuid=True), nullable=True)
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )
