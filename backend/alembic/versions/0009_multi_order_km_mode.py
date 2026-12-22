"""Add km_mode column to orders for split vs total-km multi-order entries

Revision ID: 0009_multi_order_km_mode
Revises: 0008_one_day_entry_and_cleanup
Create Date: 2026-12-22 20:00:00.000000

"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op

revision: str = "0009_multi_order_km_mode"
down_revision: Union[str, Sequence[str], None] = "0008_one_day_entry_and_cleanup"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "orders",
        sa.Column(
            "km_mode",
            sa.Text(),
            nullable=False,
            server_default=sa.text("'split'"),
        ),
    )
    op.create_check_constraint(
        "ck_orders_km_mode_valid",
        "orders",
        "km_mode IN ('split', 'total')",
    )


def downgrade() -> None:
    op.drop_constraint("ck_orders_km_mode_valid", "orders", type_="check")
    op.drop_column("orders", "km_mode")
