"""Enforce single active day entry per user/date, archive duplicates, and add adjustment/dismiss columns

Revision ID: 0008_one_day_entry_and_cleanup
Revises: 0007_orders_duty_and_categories
Create Date: 2026-12-18 07:35:00.000000

"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0008_one_day_entry_and_cleanup"
down_revision: Union[str, Sequence[str], None] = "0007_orders_duty_and_categories"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # 1. Allow order_count = 0 for kind = 'bulk' (amount-only adjustment)
    op.drop_constraint("ck_orders_count_positive", "orders", type_="check")
    op.create_check_constraint(
        "ck_orders_count_positive",
        "orders",
        "order_count >= 0 AND (order_count >= 1 OR kind = 'bulk')",
    )

    # 2. Allow dismissing unlinked-fuel prompts per petrol spend without deleting the spend
    op.add_column(
        "spend_entries",
        sa.Column(
            "fuel_unlinked_dismissed",
            sa.Boolean(),
            nullable=False,
            server_default=sa.text("false"),
        ),
    )

    # 3. Backup archive table for deduplicated day entries
    op.create_table(
        "duplicate_income_entries_backup",
        sa.Column(
            "backup_id",
            postgresql.UUID(as_uuid=True),
            server_default=sa.text("gen_random_uuid()"),
            nullable=False,
        ),
        sa.Column("original_income_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("entry_date", sa.Date(), nullable=False),
        sa.Column("order_earnings", sa.Numeric(10, 2), nullable=False),
        sa.Column("incentive", sa.Numeric(10, 2), nullable=False),
        sa.Column("tips", sa.Numeric(10, 2), nullable=False),
        sa.Column("orders_count", sa.Integer(), nullable=False),
        sa.Column("hours_worked", sa.Numeric(4, 2), nullable=False),
        sa.Column("odometer_start_km", sa.Numeric(8, 1), nullable=True),
        sa.Column("odometer_end_km", sa.Numeric(8, 1), nullable=True),
        sa.Column("duty_started_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("duty_ended_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("note", sa.Text(), nullable=True),
        sa.Column("client_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("kept_income_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("original_created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("original_updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column(
            "archived_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column("banner_acknowledged_at", sa.DateTime(timezone=True), nullable=True),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("backup_id"),
    )
    op.create_index(
        "ix_dup_income_backup_user_date",
        "duplicate_income_entries_backup",
        ["user_id", "entry_date"],
    )

    # 4. For every user/date with >1 active income_entries row, archive extras & keep latest updated_at
    op.execute(
        """
        WITH ranked AS (
            SELECT
                id,
                user_id,
                entry_date,
                order_earnings,
                incentive,
                tips,
                orders_count,
                hours_worked,
                odometer_start_km,
                odometer_end_km,
                duty_started_at,
                duty_ended_at,
                note,
                client_id,
                created_at,
                updated_at,
                FIRST_VALUE(id) OVER (
                    PARTITION BY user_id, entry_date
                    ORDER BY updated_at DESC, created_at DESC, id DESC
                ) AS kept_id,
                ROW_NUMBER() OVER (
                    PARTITION BY user_id, entry_date
                    ORDER BY updated_at DESC, created_at DESC, id DESC
                ) AS rn
            FROM income_entries
            WHERE deleted_at IS NULL
        ),
        extras AS (
            SELECT * FROM ranked WHERE rn > 1
        ),
        inserted AS (
            INSERT INTO duplicate_income_entries_backup (
                original_income_id,
                user_id,
                entry_date,
                order_earnings,
                incentive,
                tips,
                orders_count,
                hours_worked,
                odometer_start_km,
                odometer_end_km,
                duty_started_at,
                duty_ended_at,
                note,
                client_id,
                kept_income_id,
                original_created_at,
                original_updated_at
            )
            SELECT
                id,
                user_id,
                entry_date,
                order_earnings,
                incentive,
                tips,
                orders_count,
                hours_worked,
                odometer_start_km,
                odometer_end_km,
                duty_started_at,
                duty_ended_at,
                note,
                client_id,
                kept_id,
                created_at,
                updated_at
            FROM extras
            RETURNING original_income_id
        ),
        soft_deleted_incomes AS (
            UPDATE income_entries
            SET deleted_at = NOW(), updated_at = NOW()
            WHERE id IN (SELECT original_income_id FROM inserted)
            RETURNING id
        )
        UPDATE odometer_readings
        SET deleted_at = NOW(), updated_at = NOW()
        WHERE income_entry_id IN (SELECT id FROM soft_deleted_incomes)
          AND deleted_at IS NULL;
        """
    )

    # 5. Soft-delete orphan bulk orders created when zero real (non-bulk) orders exist on that date
    op.execute(
        """
        UPDATE orders AS o
        SET deleted_at = NOW(), updated_at = NOW()
        WHERE o.deleted_at IS NULL
          AND o.kind = 'bulk'
          AND NOT EXISTS (
              SELECT 1
              FROM orders AS real_o
              WHERE real_o.user_id = o.user_id
                AND real_o.order_date = o.order_date
                AND real_o.deleted_at IS NULL
                AND real_o.kind <> 'bulk'
          );
        """
    )

    # 6. Enforce max one active day entry per user and date going forward
    op.create_index(
        "ix_income_entries_user_date_active",
        "income_entries",
        ["user_id", "entry_date"],
        unique=True,
        postgresql_where=sa.text("deleted_at IS NULL"),
    )


def downgrade() -> None:
    op.drop_index("ix_income_entries_user_date_active", table_name="income_entries")
    op.drop_index("ix_dup_income_backup_user_date", table_name="duplicate_income_entries_backup")
    op.drop_table("duplicate_income_entries_backup")
    op.drop_column("spend_entries", "fuel_unlinked_dismissed")
    op.drop_constraint("ck_orders_count_positive", "orders", type_="check")
    op.create_check_constraint(
        "ck_orders_count_positive",
        "orders",
        "order_count >= 1",
    )
