import logging

from fastapi import FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from slowapi.errors import RateLimitExceeded

logger = logging.getLogger("rider_khata.errors")


class AppError(Exception):
    """Application-level HTTP error with a consistent detail + machine code."""

    def __init__(self, status_code: int, detail: str, code: str) -> None:
        self.status_code = status_code
        self.detail = detail
        self.code = code
        super().__init__(detail)


def error_response(status_code: int, detail: str, code: str) -> JSONResponse:
    """Build a JSON error response matching the API error schema."""
    return JSONResponse(
        status_code=status_code,
        content={"detail": detail, "code": code},
    )


def register_exception_handlers(app: FastAPI) -> None:
    """Register global exception handlers so every error returns {detail, code}."""

    @app.exception_handler(AppError)
    async def handle_app_error(_request: Request, exc: AppError) -> JSONResponse:
        return error_response(exc.status_code, exc.detail, exc.code)

    @app.exception_handler(HTTPException)
    async def handle_http_exception(_request: Request, exc: HTTPException) -> JSONResponse:
        code = "http_error"
        detail = exc.detail
        if isinstance(exc.detail, dict):
            code = str(exc.detail.get("code", code))
            detail = str(exc.detail.get("detail", "Request error"))
        elif exc.status_code == 401:
            code = "unauthorized"
        elif exc.status_code == 404:
            code = "not_found"
        return error_response(exc.status_code, str(detail), code)

    @app.exception_handler(RequestValidationError)
    async def handle_validation_error(_request: Request, exc: RequestValidationError) -> JSONResponse:
        first = exc.errors()[0] if exc.errors() else None
        if first:
            loc = ".".join(str(part) for part in first.get("loc", []) if part != "body")
            msg = first.get("msg", "Invalid request")
            detail = f"{loc}: {msg}" if loc else msg
        else:
            detail = "Invalid request"
        return error_response(422, detail, "validation_error")

    @app.exception_handler(RateLimitExceeded)
    async def handle_rate_limit(_request: Request, _exc: RateLimitExceeded) -> JSONResponse:
        return error_response(
            429,
            "Too many attempts. Please wait a minute and try again.",
            "rate_limited",
        )

    @app.exception_handler(Exception)
    async def handle_unexpected_error(request: Request, exc: Exception) -> JSONResponse:
        logger.exception("Unhandled error on %s %s: %s", request.method, request.url.path, exc)
        return error_response(
            500,
            "Something went wrong on the server. Please retry.",
            "internal_error",
        )
