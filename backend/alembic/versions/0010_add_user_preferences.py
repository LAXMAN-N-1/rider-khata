"""Add preferences JSONB column to users for synced appearance and buddy choices

Revision ID: 0010_add_user_preferences
Revises: 0009_multi_order_km_mode
Create Date: 2026-12-23 09:35:00.000000

"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects.postgresql import JSONB

revision: str = "0010_add_user_preferences"
down_revision: Union[str, Sequence[str], None] = "0009_multi_order_km_mode"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column(
            "preferences",
            JSONB(),
            nullable=False,
            server_default=sa.text("'{}'::jsonb"),
        ),
    )


def downgrade() -> None:
    op.drop_column("users", "preferences")
