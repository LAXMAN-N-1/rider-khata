import os
import secrets
from collections.abc import Generator

# Ensure required settings are populated for tests before importing app modules.
os.environ.setdefault(
    "DATABASE_URL",
    os.environ.get(
        "TEST_DATABASE_URL",
        "postgresql+psycopg://rider_khata:rider_khata_dev@localhost:5432/rider_khata_test",
    ),
)
os.environ.setdefault("JWT_SECRET", secrets.token_hex(32))
os.environ.setdefault("RATE_LIMIT_ENABLED", "true")

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text
from sqlalchemy.orm import Session, sessionmaker

from app.core.config import get_settings
from app.core.constants import DEFAULT_SPEND_CATEGORIES
from app.core.db import Base, get_db
from app.core.rate_limit import limiter
from app.main import app
from app.models.category import SpendCategoryModel

get_settings.cache_clear()

TEST_DATABASE_URL = os.environ["DATABASE_URL"]
test_engine = create_engine(TEST_DATABASE_URL, pool_pre_ping=True, future=True)
TestingSessionLocal = sessionmaker(
    bind=test_engine,
    autoflush=False,
    autocommit=False,
    expire_on_commit=False,
)


@pytest.fixture(scope="session", autouse=True)
def prepare_test_database() -> Generator[None, None, None]:
    """Create tables and seed system spend categories once per session."""
    with test_engine.begin() as conn:
        conn.execute(text("CREATE EXTENSION IF NOT EXISTS pgcrypto;"))
    Base.metadata.drop_all(bind=test_engine)
    Base.metadata.create_all(bind=test_engine)

    with TestingSessionLocal() as db:
        for cat in DEFAULT_SPEND_CATEGORIES:
            db.add(
                SpendCategoryModel(
                    user_id=None,
                    slug=str(cat["slug"]),
                    system_key=str(cat["system_key"]),
                    name=str(cat["name"]),
                    icon=str(cat["icon"]),
                    color=str(cat["color"]),
                    sort_order=int(cat["sort_order"]),  # type: ignore[arg-type]
                    is_active=True,
                )
            )
        db.commit()

    yield
    Base.metadata.drop_all(bind=test_engine)


@pytest.fixture(autouse=True)
def clean_state() -> Generator[None, None, None]:
    """Clear user-owned rows (preserving system categories) and rate limits before each test."""
    with test_engine.begin() as conn:
        conn.execute(text("DELETE FROM spend_categories WHERE user_id IS NOT NULL;"))
        conn.execute(text("DELETE FROM users;"))
    limiter._storage.reset()
    yield


@pytest.fixture()
def db_session() -> Generator[Session, None, None]:
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


@pytest.fixture()
def client(db_session: Session) -> Generator[TestClient, None, None]:
    def _override_get_db() -> Generator[Session, None, None]:
        yield db_session

    app.dependency_overrides[get_db] = _override_get_db
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.clear()
