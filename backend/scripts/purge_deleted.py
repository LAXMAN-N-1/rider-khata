#!/usr/bin/env python3
"""Permanently purge soft-deleted rows older than N days (default 30)."""

from __future__ import annotations

import argparse
import sys
from datetime import UTC, datetime, timedelta
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from sqlalchemy import delete  # noqa: E402

from app.core.db import SessionLocal  # noqa: E402
from app.models.income import IncomeEntry  # noqa: E402
from app.models.order import Order  # noqa: E402
from app.models.quick_add import QuickAdd  # noqa: E402
from app.models.spend import SpendEntry  # noqa: E402
from app.models.target import Target, TargetContribution  # noqa: E402
from app.models.vehicle import FuelLog, OdometerReading  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser(description="Purge old soft-deleted rows.")
    parser.add_argument("--days", type=int, default=30, help="Retention window in days.")
    args = parser.parse_args()

    cutoff = datetime.now(UTC) - timedelta(days=max(1, args.days))
    models = (
        FuelLog,
        OdometerReading,
        Order,
        TargetContribution,
        Target,
        SpendEntry,
        IncomeEntry,
        QuickAdd,
    )
    with SessionLocal() as db:
        total = 0
        for model in models:
            res = db.execute(
                delete(model).where(
                    model.deleted_at.is_not(None),
                    model.deleted_at < cutoff,
                )
            )
            count = res.rowcount or 0
            total += count
            print(f"{model.__tablename__}: purged {count} rows")
        db.commit()
    print(f"Total purged: {total}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
