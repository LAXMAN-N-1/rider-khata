"""Add achievements table for server-evaluated milestones and celebrations

Revision ID: 0011_add_achievements
Revises: 0010_add_user_preferences
Create Date: 2026-12-23 11:00:00.000000

"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects.postgresql import JSONB, UUID

revision: str = "0011_add_achievements"
down_revision: Union[str, Sequence[str], None] = "0010_add_user_preferences"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "achievements",
        sa.Column(
            "id",
            UUID(as_uuid=True),
            primary_key=True,
            server_default=sa.text("gen_random_uuid()"),
        ),
        sa.Column(
            "user_id",
            UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("key", sa.Text(), nullable=False),
        sa.Column("tier", sa.Text(), nullable=False),
        sa.Column(
            "metadata",
            JSONB(),
            nullable=False,
            server_default=sa.text("'{}'::jsonb"),
        ),
        sa.Column(
            "earned_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column("seen_at", sa.DateTime(timezone=True), nullable=True),
        sa.CheckConstraint(
            "tier IN ('small', 'medium', 'big')",
            name="ck_achievement_tier_valid",
        ),
        sa.UniqueConstraint("user_id", "key", name="uq_achievement_user_key"),
    )
    op.create_index("ix_achievements_user_seen", "achievements", ["user_id", "seen_at"])


def downgrade() -> None:
    op.drop_index("ix_achievements_user_seen", table_name="achievements")
    op.drop_table("achievements")
