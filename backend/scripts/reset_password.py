#!/usr/bin/env python3
"""Admin CLI to reset a rider's password directly in PostgreSQL."""

import argparse
import sys
from getpass import getpass
from pathlib import Path

# Ensure backend/ is on sys.path when executed directly
BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from sqlalchemy import select  # noqa: E402

from app.core.db import SessionLocal  # noqa: E402
from app.core.security import hash_password, normalize_phone  # noqa: E402
from app.models.user import User  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser(description="Reset a Rider Khata user's password.")
    parser.add_argument("--phone", required=True, help="User phone number (10 digits or +91...)")
    parser.add_argument("--password", help="New password (min 6 chars). Prompts if omitted.")
    args = parser.parse_args()

    try:
        phone = normalize_phone(args.phone)
    except ValueError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    new_password = args.password
    if not new_password:
        new_password = getpass("New password (min 6 chars): ")
        confirm = getpass("Confirm new password: ")
        if new_password != confirm:
            print("Error: Passwords do not match.", file=sys.stderr)
            return 1

    if len(new_password) < 6:
        print("Error: Password must be at least 6 characters.", file=sys.stderr)
        return 1

    with SessionLocal() as db:
        user = db.scalar(select(User).where(User.phone == phone))
        if user is None:
            print(f"Error: No user found with phone {phone}.", file=sys.stderr)
            return 1

        user.password_hash = hash_password(new_password)
        db.add(user)
        db.commit()
        print(f"Password reset for {user.name} ({user.phone}).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
