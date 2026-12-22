import uuid
from datetime import UTC, date, datetime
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


class Order(Base):
    """Per-order delivery entry with payout, tip, and pickup/drop kilometres."""

    __tablename__ = "orders"
    __table_args__ = (
        CheckConstraint("payout >= 0", name="ck_orders_payout_non_negative"),
        CheckConstraint("tip >= 0", name="ck_orders_tip_non_negative"),
        CheckConstraint("pickup_km >= 0", name="ck_orders_pickup_km_non_negative"),
        CheckConstraint("drop_km >= 0", name="ck_orders_drop_km_non_negative"),
        CheckConstraint(
            "order_count >= 0 AND (order_count >= 1 OR kind = 'bulk')",
            name="ck_orders_count_positive",
        ),
        CheckConstraint(
            "kind IN ('delivered', 'cancelled_paid', 'other', 'bulk')",
            name="ck_orders_kind_valid",
        ),
        CheckConstraint(
            "km_mode IN ('split', 'total')",
            name="ck_orders_km_mode_valid",
        ),
        UniqueConstraint("user_id", "client_id", name="uq_orders_user_client_id"),
        Index("ix_orders_user_date", "user_id", "order_date"),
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
    order_date: Mapped[date] = mapped_column(Date, nullable=False)
    ordered_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(UTC),
        server_default=func.now(),
    )
    payout: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    tip: Mapped[Decimal] = mapped_column(
        Numeric(10, 2),
        nullable=False,
        default=Decimal("0.00"),
        server_default=text("0"),
    )
    pickup_km: Mapped[Decimal] = mapped_column(
        Numeric(5, 1),
        nullable=False,
        default=Decimal("0.0"),
        server_default=text("0"),
    )
    drop_km: Mapped[Decimal] = mapped_column(
        Numeric(5, 1),
        nullable=False,
        default=Decimal("0.0"),
        server_default=text("0"),
    )
    order_count: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=1,
        server_default=text("1"),
    )
    kind: Mapped[str] = mapped_column(
        Text,
        nullable=False,
        default="delivered",
        server_default=text("'delivered'"),
    )
    km_mode: Mapped[str] = mapped_column(
        Text,
        nullable=False,
        default="split",
        server_default=text("'split'"),
    )
    restaurant: Mapped[str | None] = mapped_column(Text, nullable=True)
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
        """Total payout + tip for this order."""
        return (self.payout + self.tip).quantize(Decimal("0.01"))

    @property
    def order_km(self) -> Decimal:
        """Total pickup + drop km for this order."""
        return (self.pickup_km + self.drop_km).quantize(Decimal("0.1"))
