"""Create income_entries, spend_entries, and quick_adds tables

Revision ID: 0002_income_spend_quick_adds
Revises: 0001_create_users
Create Date: 2026-12-15 00:30:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

# revision identifiers, used by Alembic.
revision: str = "0002_income_spend_quick_adds"
down_revision: Union[str, Sequence[str], None] = "0001_create_users"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

_SPEND_CATS_SQL = "('petrol', 'food', 'bike_repair', 'recharge', 'rent', 'emi', 'other')"


def upgrade() -> None:
    op.create_table(
        "income_entries",
        sa.Column(
            "id",
            postgresql.UUID(as_uuid=True),
            server_default=sa.text("gen_random_uuid()"),
            nullable=False,
        ),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("entry_date", sa.Date(), nullable=False),
        sa.Column(
            "order_earnings",
            sa.Numeric(precision=10, scale=2),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column(
            "incentive",
            sa.Numeric(precision=10, scale=2),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column(
            "tips",
            sa.Numeric(precision=10, scale=2),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column(
            "orders_count",
            sa.Integer(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column(
            "hours_worked",
            sa.Numeric(precision=4, scale=2),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column("note", sa.Text(), nullable=True),
        sa.Column("client_id", postgresql.UUID(as_uuid=True), nullable=True),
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
        sa.CheckConstraint("order_earnings >= 0", name="ck_income_order_earnings_non_neg"),
        sa.CheckConstraint("incentive >= 0", name="ck_income_incentive_non_neg"),
        sa.CheckConstraint("tips >= 0", name="ck_income_tips_non_neg"),
        sa.CheckConstraint("orders_count >= 0", name="ck_income_orders_count_non_neg"),
        sa.CheckConstraint("hours_worked >= 0", name="ck_income_hours_worked_non_neg"),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("user_id", "client_id", name="uq_income_user_client_id"),
    )
    op.create_index("ix_income_entries_user_date", "income_entries", ["user_id", "entry_date"])

    op.create_table(
        "spend_entries",
        sa.Column(
            "id",
            postgresql.UUID(as_uuid=True),
            server_default=sa.text("gen_random_uuid()"),
            nullable=False,
        ),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("entry_date", sa.Date(), nullable=False),
        sa.Column("amount", sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column("category", sa.Text(), nullable=False),
        sa.Column("note", sa.Text(), nullable=True),
        sa.Column("client_id", postgresql.UUID(as_uuid=True), nullable=True),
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
        sa.CheckConstraint("amount > 0", name="ck_spend_amount_positive"),
        sa.CheckConstraint(f"category IN {_SPEND_CATS_SQL}", name="ck_spend_category_valid"),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("user_id", "client_id", name="uq_spend_user_client_id"),
    )
    op.create_index("ix_spend_entries_user_date", "spend_entries", ["user_id", "entry_date"])

    op.create_table(
        "quick_adds",
        sa.Column(
            "id",
            postgresql.UUID(as_uuid=True),
            server_default=sa.text("gen_random_uuid()"),
            nullable=False,
        ),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("label", sa.Text(), nullable=False),
        sa.Column("amount", sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column("category", sa.Text(), nullable=False),
        sa.Column(
            "sort_order",
            sa.Integer(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint("amount > 0", name="ck_quick_add_amount_positive"),
        sa.CheckConstraint(f"category IN {_SPEND_CATS_SQL}", name="ck_quick_add_category_valid"),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_quick_adds_user_sort", "quick_adds", ["user_id", "sort_order"])


def downgrade() -> None:
    op.drop_index("ix_quick_adds_user_sort", table_name="quick_adds")
    op.drop_table("quick_adds")
    op.drop_index("ix_spend_entries_user_date", table_name="spend_entries")
    op.drop_table("spend_entries")
    op.drop_index("ix_income_entries_user_date", table_name="income_entries")
    op.drop_table("income_entries")
