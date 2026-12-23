import sentry_sdk
from fastapi import Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware
from slowapi.middleware import SlowAPIMiddleware
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.db import get_db
from app.core.errors import AppError, register_exception_handlers
from app.core.rate_limit import limiter
from app.routers import (
    achievements,
    app_info,
    auth,
    categories,
    dashboard,
    fuel,
    income,
    me,
    orders,
    quick_adds,
    reports,
    spends,
    targets,
)


def create_app() -> FastAPI:
    """Create and configure the FastAPI application."""
    settings = get_settings()
    if settings.sentry_dsn.strip():
        sentry_sdk.init(
            dsn=settings.sentry_dsn.strip(),
            environment=settings.app_env,
            send_default_pii=False,
        )
    application = FastAPI(
        title=settings.app_name,
        version="1.4.0",
        docs_url="/docs",
        redoc_url="/redoc",
    )

    application.state.limiter = limiter
    application.add_middleware(SlowAPIMiddleware)
    application.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    register_exception_handlers(application)

    @application.get("/health", tags=["health"])
    def health_check() -> dict[str, str]:
        """Lightweight liveness check that does not wake serverless Postgres."""
        return {"status": "ok"}

    @application.get("/health/db", tags=["health"])
    def health_db_check(db: Session = Depends(get_db)) -> dict[str, str]:
        """Verify PostgreSQL connectivity explicitly when needed."""
        try:
            db.execute(text("SELECT 1"))
        except Exception as exc:
            raise AppError(
                status_code=503,
                detail="Database unavailable",
                code="database_unavailable",
            ) from exc
        return {"status": "ok"}

    application.include_router(auth.router, prefix=settings.api_v1_prefix)
    application.include_router(me.router, prefix=settings.api_v1_prefix)
    application.include_router(income.router, prefix=settings.api_v1_prefix)
    application.include_router(orders.router, prefix=settings.api_v1_prefix)
    application.include_router(spends.router, prefix=settings.api_v1_prefix)
    application.include_router(quick_adds.router, prefix=settings.api_v1_prefix)
    application.include_router(categories.router, prefix=settings.api_v1_prefix)
    application.include_router(targets.router, prefix=settings.api_v1_prefix)
    application.include_router(reports.router, prefix=settings.api_v1_prefix)
    application.include_router(dashboard.router, prefix=settings.api_v1_prefix)
    application.include_router(fuel.router, prefix=settings.api_v1_prefix)
    application.include_router(achievements.router, prefix=settings.api_v1_prefix)
    application.include_router(app_info.router, prefix=settings.api_v1_prefix)

    return application


app = create_app()
