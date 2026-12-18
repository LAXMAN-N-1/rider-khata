"""Add orders table, income odometer/duty fields, odometer sources, and distinct category colors

Revision ID: 0007_orders_duty_and_categories
Revises: 0006_fuel_and_vehicles
Create Date: 2026-12-18 05:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0007_orders_duty_and_categories"
down_revision: Union[str, Sequence[str], None] = "0006_fuel_and_vehicles"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

_DISTINCT_COLORS = [
    "#E23744",
    "#F59E0B",
    "#2563EB",
    "#8B5CF6",
    "#0D9488",
    "#EC4899",
    "#16A34A",
    "#EA580C",
    "#0284C7",
    "#4F46E5",
    "#65A30D",
    "#C026D3",
    "#D97706",
    "#059669",
    "#DC2626",
    "#7C3AED",
    "#0891B2",
    "#BE185D",
    "#78716C",
    "#475569",
]


def upgrade() -> None:
    op.create_table(
        "orders",
        sa.Column(
            "id",
            postgresql.UUID(as_uuid=True),
            server_default=sa.text("gen_random_uuid()"),
            nullable=False,
        ),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("order_date", sa.Date(), nullable=False),
        sa.Column(
            "ordered_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column("payout", sa.Numeric(10, 2), nullable=False),
        sa.Column("tip", sa.Numeric(10, 2), server_default=sa.text("0"), nullable=False),
        sa.Column("pickup_km", sa.Numeric(5, 1), server_default=sa.text("0"), nullable=False),
        sa.Column("drop_km", sa.Numeric(5, 1), server_default=sa.text("0"), nullable=False),
        sa.Column("order_count", sa.Integer(), server_default=sa.text("1"), nullable=False),
        sa.Column("kind", sa.Text(), server_default=sa.text("'delivered'"), nullable=False),
        sa.Column("restaurant", sa.Text(), nullable=True),
        sa.Column("note", sa.Text(), nullable=True),
        sa.Column("client_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint("payout >= 0", name="ck_orders_payout_non_negative"),
        sa.CheckConstraint("tip >= 0", name="ck_orders_tip_non_negative"),
        sa.CheckConstraint("pickup_km >= 0", name="ck_orders_pickup_km_non_negative"),
        sa.CheckConstraint("drop_km >= 0", name="ck_orders_drop_km_non_negative"),
        sa.CheckConstraint("order_count >= 1", name="ck_orders_count_positive"),
        sa.CheckConstraint(
            "kind IN ('delivered', 'cancelled_paid', 'other', 'bulk')",
            name="ck_orders_kind_valid",
        ),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("user_id", "client_id", name="uq_orders_user_client_id"),
    )
    op.create_index("ix_orders_user_date", "orders", ["user_id", "order_date"])

    op.add_column("income_entries", sa.Column("odometer_start_km", sa.Numeric(8, 1), nullable=True))
    op.add_column("income_entries", sa.Column("odometer_end_km", sa.Numeric(8, 1), nullable=True))
    op.add_column(
        "income_entries",
        sa.Column("duty_started_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.add_column(
        "income_entries",
        sa.Column("duty_ended_at", sa.DateTime(timezone=True), nullable=True),
    )

    op.add_column(
        "odometer_readings",
        sa.Column("source", sa.Text(), server_default=sa.text("'manual'"), nullable=False),
    )
    op.add_column(
        "odometer_readings",
        sa.Column("income_entry_id", postgresql.UUID(as_uuid=True), nullable=True),
    )
    op.create_foreign_key(
        "fk_odometer_readings_income_entry",
        "odometer_readings",
        "income_entries",
        ["income_entry_id"],
        ["id"],
        ondelete="SET NULL",
    )

    # Soft-delete duplicate active quick_adds per user (keep earliest created)
    conn = op.get_bind()
    conn.execute(
        sa.text(
            """
            WITH ranked AS (
                SELECT id,
                       ROW_NUMBER() OVER (
                           PARTITION BY user_id, lower(trim(label)), amount, category
                           ORDER BY sort_order ASC, created_at ASC
                       ) AS rn
                FROM quick_adds
                WHERE deleted_at IS NULL
            )
            UPDATE quick_adds
            SET deleted_at = now()
            WHERE id IN (SELECT id FROM ranked WHERE rn > 1)
            """
        )
    )

    # Remap legacy category colors that collided visually and guarantee unique colors per user
    cat_rows = conn.execute(
        sa.text(
            """
            SELECT id, user_id, color, system_key
            FROM spend_categories
            WHERE is_active = true AND archived_at IS NULL
            ORDER BY user_id NULLS FIRST, sort_order ASC, created_at ASC
            """
        )
    ).fetchall()
    used_by_user: dict[str, set[str]] = {}
    for cid, uid, color, sys_key in cat_rows:
        ukey = str(uid) if uid is not None else "global"
        used = used_by_user.setdefault(ukey, set())
        upper_c = (color or "#475569").upper()
        # Upgrade legacy gray/green/blue defaults to crisp high-contrast palette entries
        if upper_c == "#6B7280":
            upper_c = "#475569"
        elif upper_c == "#3B82F6":
            upper_c = "#2563EB"
        elif upper_c == "#14B8A6":
            upper_c = "#0D9488"
        elif upper_c == "#1F9D55" and sys_key != "petrol":
            upper_c = "#16A34A"

        if upper_c not in _DISTINCT_COLORS or upper_c in used:
            for candidate in _DISTINCT_COLORS:
                if candidate not in used:
                    upper_c = candidate
                    break
        used.add(upper_c)
        if upper_c != (color or "").upper():
            conn.execute(
                sa.text("UPDATE spend_categories SET color = :c WHERE id = :id"),
                {"c": upper_c, "id": cid},
            )


def downgrade() -> None:
    op.drop_constraint("fk_odometer_readings_income_entry", "odometer_readings", type_="foreignkey")
    op.drop_column("odometer_readings", "income_entry_id")
    op.drop_column("odometer_readings", "source")

    op.drop_column("income_entries", "duty_ended_at")
    op.drop_column("income_entries", "duty_started_at")
    op.drop_column("income_entries", "odometer_end_km")
    op.drop_column("income_entries", "odometer_start_km")

    op.drop_index("ix_orders_user_date", table_name="orders")
    op.drop_table("orders")
