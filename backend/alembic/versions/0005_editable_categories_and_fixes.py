"""Add per-user editable spend categories and category_id FKs

Revision ID: 0005_editable_categories
Revises: 0004_create_targets
Create Date: 2026-12-16 06:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0005_editable_categories"
down_revision: Union[str, Sequence[str], None] = "0004_create_targets"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("spend_categories", sa.Column("system_key", sa.Text(), nullable=True))
    op.add_column(
        "spend_categories",
        sa.Column("archived_at", sa.DateTime(timezone=True), nullable=True),
    )

    op.execute(
        """
        UPDATE spend_categories
        SET system_key = slug
        WHERE user_id IS NULL AND system_key IS NULL;
        """
    )

    # Deduplicate any accidental case-insensitive user category names before indexing
    op.execute(
        """
        WITH ranked AS (
            SELECT id,
                   ROW_NUMBER() OVER (
                       PARTITION BY user_id, lower(name)
                       ORDER BY created_at ASC, id ASC
                   ) AS rn
            FROM spend_categories
            WHERE user_id IS NOT NULL
        )
        UPDATE spend_categories sc
        SET name = sc.name || ' (' || ranked.rn || ')'
        FROM ranked
        WHERE sc.id = ranked.id AND ranked.rn > 1;
        """
    )

    op.create_index(
        "uq_spend_categories_user_lower_name",
        "spend_categories",
        ["user_id", sa.text("lower(name)")],
        unique=True,
        postgresql_where=sa.text("user_id IS NOT NULL"),
    )

    op.add_column(
        "spend_entries",
        sa.Column("category_id", postgresql.UUID(as_uuid=True), nullable=True),
    )
    op.create_foreign_key(
        "fk_spend_entries_category_id",
        "spend_entries",
        "spend_categories",
        ["category_id"],
        ["id"],
        ondelete="SET NULL",
    )
    op.create_index("ix_spend_entries_category_id", "spend_entries", ["category_id"])

    op.add_column(
        "quick_adds",
        sa.Column("category_id", postgresql.UUID(as_uuid=True), nullable=True),
    )
    op.create_foreign_key(
        "fk_quick_adds_category_id",
        "quick_adds",
        "spend_categories",
        ["category_id"],
        ["id"],
        ondelete="SET NULL",
    )
    op.create_index("ix_quick_adds_category_id", "quick_adds", ["category_id"])

    # Copy system defaults into every existing user's own editable category set
    op.execute(
        """
        INSERT INTO spend_categories (
            user_id, slug, system_key, name, icon, color, sort_order, is_active
        )
        SELECT u.id, sc.slug, COALESCE(sc.system_key, sc.slug), sc.name, sc.icon, sc.color, sc.sort_order, true
        FROM users u
        CROSS JOIN spend_categories sc
        WHERE sc.user_id IS NULL
        ON CONFLICT DO NOTHING;
        """
    )

    # Backfill spend_entries.category_id -> user-owned category (fallback to system category)
    op.execute(
        """
        UPDATE spend_entries se
        SET category_id = sc.id
        FROM spend_categories sc
        WHERE se.category_id IS NULL
          AND sc.user_id = se.user_id
          AND sc.slug = se.category;
        """
    )
    op.execute(
        """
        UPDATE spend_entries se
        SET category_id = sc.id
        FROM spend_categories sc
        WHERE se.category_id IS NULL
          AND sc.user_id IS NULL
          AND sc.slug = se.category;
        """
    )

    # Backfill quick_adds.category_id -> user-owned category
    op.execute(
        """
        UPDATE quick_adds qa
        SET category_id = sc.id
        FROM spend_categories sc
        WHERE qa.category_id IS NULL
          AND sc.user_id = qa.user_id
          AND sc.slug = qa.category;
        """
    )


def downgrade() -> None:
    op.drop_index("ix_quick_adds_category_id", table_name="quick_adds")
    op.drop_constraint("fk_quick_adds_category_id", "quick_adds", type_="foreignkey")
    op.drop_column("quick_adds", "category_id")

    op.drop_index("ix_spend_entries_category_id", table_name="spend_entries")
    op.drop_constraint("fk_spend_entries_category_id", "spend_entries", type_="foreignkey")
    op.drop_column("spend_entries", "category_id")

    op.drop_index("uq_spend_categories_user_lower_name", table_name="spend_categories")
    op.drop_column("spend_categories", "archived_at")
    op.drop_column("spend_categories", "system_key")
