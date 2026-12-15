"""Add token_version, soft deletes, and dynamic spend_categories

Revision ID: 0003_hardening_dynamic_config
Revises: 0002_income_spend_quick_adds
Create Date: 2026-12-15 18:45:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from app.core.constants import DEFAULT_SPEND_CATEGORIES

# revision identifiers, used by Alembic.
revision: str = "0003_hardening_dynamic_config"
down_revision: Union[str, Sequence[str], None] = "0002_income_spend_quick_adds"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("token_version", sa.Integer(), server_default=sa.text("1"), nullable=False),
    )

    op.add_column("income_entries", sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True))
    op.add_column("spend_entries", sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True))
    op.add_column("quick_adds", sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True))
    op.add_column(
        "quick_adds",
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
    )

    op.drop_constraint("ck_spend_category_valid", "spend_entries", type_="check")
    op.drop_constraint("ck_quick_add_category_valid", "quick_adds", type_="check")

    spend_categories_table = op.create_table(
        "spend_categories",
        sa.Column(
            "id",
            postgresql.UUID(as_uuid=True),
            server_default=sa.text("gen_random_uuid()"),
            nullable=False,
        ),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("slug", sa.Text(), nullable=False),
        sa.Column("name", sa.Text(), nullable=False),
        sa.Column("icon", sa.Text(), server_default=sa.text("'category'"), nullable=False),
        sa.Column("color", sa.Text(), server_default=sa.text("'#6B7280'"), nullable=False),
        sa.Column("sort_order", sa.Integer(), server_default=sa.text("0"), nullable=False),
        sa.Column("is_active", sa.Boolean(), server_default=sa.text("true"), nullable=False),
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
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        "uq_spend_categories_system_slug",
        "spend_categories",
        ["slug"],
        unique=True,
        postgresql_where=sa.text("user_id IS NULL"),
    )
    op.create_index(
        "uq_spend_categories_user_slug",
        "spend_categories",
        ["user_id", "slug"],
        unique=True,
        postgresql_where=sa.text("user_id IS NOT NULL"),
    )
    op.create_index("ix_spend_categories_user_sort", "spend_categories", ["user_id", "sort_order"])

    op.bulk_insert(
        spend_categories_table,
        [
            {
                "user_id": None,
                "slug": str(cat["slug"]),
                "name": str(cat["name"]),
                "icon": str(cat["icon"]),
                "color": str(cat["color"]),
                "sort_order": int(cat["sort_order"]),  # type: ignore[arg-type]
                "is_active": True,
            }
            for cat in DEFAULT_SPEND_CATEGORIES
        ],
    )


def downgrade() -> None:
    op.drop_index("ix_spend_categories_user_sort", table_name="spend_categories")
    op.drop_index("uq_spend_categories_user_slug", table_name="spend_categories")
    op.drop_index("uq_spend_categories_system_slug", table_name="spend_categories")
    op.drop_table("spend_categories")

    cats_sql = "('petrol', 'food', 'bike_repair', 'recharge', 'rent', 'emi', 'other')"
    op.create_check_constraint("ck_quick_add_category_valid", "quick_adds", f"category IN {cats_sql}")
    op.create_check_constraint("ck_spend_category_valid", "spend_entries", f"category IN {cats_sql}")

    op.drop_column("quick_adds", "updated_at")
    op.drop_column("quick_adds", "deleted_at")
    op.drop_column("spend_entries", "deleted_at")
    op.drop_column("income_entries", "deleted_at")
    op.drop_column("users", "token_version")
