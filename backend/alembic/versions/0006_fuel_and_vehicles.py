"""Add vehicles, fuel_logs, and odometer_readings tables

Revision ID: 0006_fuel_and_vehicles
Revises: 0005_editable_categories
Create Date: 2026-12-17 04:30:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0006_fuel_and_vehicles"
down_revision: Union[str, Sequence[str], None] = "0005_editable_categories"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "vehicles",
        sa.Column(
            "id",
            postgresql.UUID(as_uuid=True),
            server_default=sa.text("gen_random_uuid()"),
            nullable=False,
        ),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("name", sa.Text(), server_default=sa.text("'My bike'"), nullable=False),
        sa.Column("fuel_type", sa.Text(), server_default=sa.text("'petrol'"), nullable=False),
        sa.Column("tank_capacity_l", sa.Numeric(5, 2), nullable=True),
        sa.Column("initial_odometer_km", sa.Numeric(8, 1), nullable=True),
        sa.Column("archived_at", sa.DateTime(timezone=True), nullable=True),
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
        sa.CheckConstraint(
            "tank_capacity_l IS NULL OR tank_capacity_l > 0",
            name="ck_vehicles_tank_capacity_positive",
        ),
        sa.CheckConstraint(
            "initial_odometer_km IS NULL OR initial_odometer_km >= 0",
            name="ck_vehicles_initial_odometer_non_negative",
        ),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_vehicles_user_archived", "vehicles", ["user_id", "archived_at"])

    op.create_table(
        "fuel_logs",
        sa.Column(
            "id",
            postgresql.UUID(as_uuid=True),
            server_default=sa.text("gen_random_uuid()"),
            nullable=False,
        ),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("vehicle_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("log_date", sa.Date(), nullable=False),
        sa.Column("odometer_km", sa.Numeric(8, 1), nullable=False),
        sa.Column("litres", sa.Numeric(6, 2), nullable=False),
        sa.Column("price_per_litre", sa.Numeric(6, 2), nullable=False),
        sa.Column("amount", sa.Numeric(10, 2), nullable=False),
        sa.Column("is_full_tank", sa.Boolean(), server_default=sa.text("true"), nullable=False),
        sa.Column("odometer_reset", sa.Boolean(), server_default=sa.text("false"), nullable=False),
        sa.Column(
            "mileage_confirmed",
            sa.Boolean(),
            server_default=sa.text("false"),
            nullable=False,
        ),
        sa.Column("spend_entry_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("note", sa.Text(), nullable=True),
        sa.Column("pump", sa.Text(), nullable=True),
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
        sa.CheckConstraint("odometer_km >= 0", name="ck_fuel_logs_odometer_non_negative"),
        sa.CheckConstraint("litres > 0", name="ck_fuel_logs_litres_positive"),
        sa.CheckConstraint("price_per_litre > 0", name="ck_fuel_logs_price_positive"),
        sa.CheckConstraint("amount > 0", name="ck_fuel_logs_amount_positive"),
        sa.ForeignKeyConstraint(["spend_entry_id"], ["spend_entries.id"], ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["vehicle_id"], ["vehicles.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("user_id", "client_id", name="uq_fuel_logs_user_client_id"),
    )
    op.create_index(
        "ix_fuel_logs_user_vehicle_odo",
        "fuel_logs",
        ["user_id", "vehicle_id", "odometer_km"],
    )
    op.create_index("ix_fuel_logs_spend_entry", "fuel_logs", ["spend_entry_id"])

    op.create_table(
        "odometer_readings",
        sa.Column(
            "id",
            postgresql.UUID(as_uuid=True),
            server_default=sa.text("gen_random_uuid()"),
            nullable=False,
        ),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("vehicle_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("reading_date", sa.Date(), nullable=False),
        sa.Column("odometer_km", sa.Numeric(8, 1), nullable=False),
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
        sa.CheckConstraint("odometer_km >= 0", name="ck_odometer_readings_km_non_negative"),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["vehicle_id"], ["vehicles.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("user_id", "client_id", name="uq_odometer_readings_user_client_id"),
    )
    op.create_index(
        "ix_odometer_readings_user_date",
        "odometer_readings",
        ["user_id", "reading_date"],
    )

    # Create a default 'My bike' vehicle for every existing user
    op.execute(
        """
        INSERT INTO vehicles (user_id, name, fuel_type)
        SELECT u.id, 'My bike', 'petrol'
        FROM users u
        WHERE NOT EXISTS (
            SELECT 1 FROM vehicles v WHERE v.user_id = u.id
        );
        """
    )


def downgrade() -> None:
    op.drop_index("ix_odometer_readings_user_date", table_name="odometer_readings")
    op.drop_table("odometer_readings")
    op.drop_index("ix_fuel_logs_spend_entry", table_name="fuel_logs")
    op.drop_index("ix_fuel_logs_user_vehicle_odo", table_name="fuel_logs")
    op.drop_table("fuel_logs")
    op.drop_index("ix_vehicles_user_archived", table_name="vehicles")
    op.drop_table("vehicles")
