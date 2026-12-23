"""Add priority, pause/archive, icon_key, and monthly recurrence columns to targets

Revision ID: 0012_targets_overhaul
Revises: 0011_add_achievements
Create Date: 2026-12-23 11:30:00.000000

"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op

revision: str = "0012_targets_overhaul"
down_revision: Union[str, Sequence[str], None] = "0011_add_achievements"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "targets",
        sa.Column("priority", sa.Integer(), nullable=False, server_default=sa.text("0")),
    )
    op.add_column(
        "targets",
        sa.Column("paused_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.add_column(
        "targets",
        sa.Column("archived_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.add_column(
        "targets",
        sa.Column("icon_key", sa.Text(), nullable=False, server_default=sa.text("'flag'")),
    )
    op.add_column(
        "targets",
        sa.Column("recurrence", sa.Text(), nullable=False, server_default=sa.text("'none'")),
    )
    op.add_column(
        "targets",
        sa.Column("recurrence_day", sa.Integer(), nullable=True),
    )
    op.add_column(
        "targets",
        sa.Column("next_due_date", sa.Date(), nullable=True),
    )
    op.create_check_constraint(
        "ck_target_recurrence_valid",
        "targets",
        "recurrence IN ('none', 'monthly')",
    )
    op.create_check_constraint(
        "ck_target_recurrence_day_valid",
        "targets",
        "recurrence_day IS NULL OR (recurrence_day >= 1 AND recurrence_day <= 31)",
    )


def downgrade() -> None:
    op.drop_constraint("ck_target_recurrence_day_valid", "targets", type_="check")
    op.drop_constraint("ck_target_recurrence_valid", "targets", type_="check")
    op.drop_column("targets", "next_due_date")
    op.drop_column("targets", "recurrence_day")
    op.drop_column("targets", "recurrence")
    op.drop_column("targets", "icon_key")
    op.drop_column("targets", "archived_at")
    op.drop_column("targets", "paused_at")
    op.drop_column("targets", "priority")
