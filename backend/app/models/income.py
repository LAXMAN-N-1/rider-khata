import uuid
from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    Text,
    UniqueConstraint,
    func,
    text,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base


class IncomeEntry(Base):
    """Rider shift/day earnings split into order earnings, incentive, and tips."""

    __tablename__ = "income_entries"
    __table_args__ = (
        CheckConstraint("order_earnings >= 0", name="ck_income_order_earnings_non_neg"),
        CheckConstraint("incentive >= 0", name="ck_income_incentive_non_neg"),
        CheckConstraint("tips >= 0", name="ck_income_tips_non_neg"),
        CheckConstraint("orders_count >= 0", name="ck_income_orders_count_non_neg"),
        CheckConstraint("hours_worked >= 0", name="ck_income_hours_worked_non_neg"),
        UniqueConstraint("user_id", "client_id", name="uq_income_user_client_id"),
        Index("ix_income_entries_user_date", "user_id", "entry_date"),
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
    entry_date: Mapped[date] = mapped_column(Date, nullable=False)
    order_earnings: Mapped[Decimal] = mapped_column(
        Numeric(10, 2),
        nullable=False,
        default=Decimal("0.00"),
        server_default=text("0"),
    )
    incentive: Mapped[Decimal] = mapped_column(
        Numeric(10, 2),
        nullable=False,
        default=Decimal("0.00"),
        server_default=text("0"),
    )
    tips: Mapped[Decimal] = mapped_column(
        Numeric(10, 2),
        nullable=False,
        default=Decimal("0.00"),
        server_default=text("0"),
    )
    orders_count: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=0,
        server_default=text("0"),
    )
    hours_worked: Mapped[Decimal] = mapped_column(
        Numeric(4, 2),
        nullable=False,
        default=Decimal("0.00"),
        server_default=text("0"),
    )
    odometer_start_km: Mapped[Decimal | None] = mapped_column(Numeric(8, 1), nullable=True)
    odometer_end_km: Mapped[Decimal | None] = mapped_column(Numeric(8, 1), nullable=True)
    duty_started_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    duty_ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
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

    @property
    def total(self) -> Decimal:
        """Computed total earnings (never stored in DB)."""
        return (self.order_earnings + self.incentive + self.tips).quantize(Decimal("0.01"))
