from functools import lru_cache

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Application settings loaded from environment variables or .env."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    app_name: str = "Rider Khata API"
    app_env: str = "development"
    api_v1_prefix: str = "/api/v1"

    database_url: str = Field(..., description="SQLAlchemy PostgreSQL connection string")
    direct_database_url: str = Field(
        default="",
        description="Optional unpooled PostgreSQL connection string for Alembic/pg_dump",
    )
    jwt_secret: str = Field(..., min_length=16, description="HS256 signing secret")

    @field_validator("database_url", "direct_database_url")
    @classmethod
    def normalize_database_url(cls, value: str) -> str:
        """Ensure PostgreSQL URLs use the psycopg (v3) SQLAlchemy driver."""
        url = value.strip()
        if not url:
            return ""
        if url.startswith("postgres://"):
            return "postgresql+psycopg://" + url[len("postgres://") :]
        if url.startswith("postgresql://"):
            return "postgresql+psycopg://" + url[len("postgresql://") :]
        return url
    jwt_algorithm: str = "HS256"
    jwt_expire_days: int = Field(default=30, ge=1, le=365)

    app_latest_version: str = "1.0.0"
    app_min_version: str = "1.0.0"
    apk_url: str = ""
    ios_url: str = ""

    christmas_theme_enabled: bool = True
    christmas_starts_at: str = "2026-12-15T00:00:00+05:30"
    christmas_ends_at: str = "2026-12-30T23:59:59+05:30"

    cors_origins: str = "*"
    rate_limit_enabled: bool = True
    sentry_dsn: str = ""

    @property
    def cors_origin_list(self) -> list[str]:
        """Parse comma-separated CORS origins into a list."""
        raw = self.cors_origins.strip()
        if not raw or raw == "*":
            return ["*"]
        return [origin.strip() for origin in raw.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    """Return cached application settings."""
    return Settings()
