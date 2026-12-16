from fastapi import APIRouter, Depends, Request, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.constants import DEFAULT_QUICK_ADDS
from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.core.rate_limit import enforce_phone_rate_limit, limiter
from app.core.security import create_access_token, hash_password, verify_password
from app.models.quick_add import QuickAdd
from app.models.user import User
from app.models.vehicle import Vehicle
from app.schemas.user import AuthResponse, LoginRequest, MessageResponse, RegisterRequest, UserOut
from app.services.categories import seed_default_categories_for_user

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post(
    "/register",
    response_model=AuthResponse,
    status_code=status.HTTP_201_CREATED,
)
@limiter.limit("30/minute")
def register(
    request: Request,
    payload: RegisterRequest,
    db: Session = Depends(get_db),
) -> AuthResponse:
    """Register a new rider account and return a 30-day access token."""
    enforce_phone_rate_limit("register", payload.phone)

    existing = db.scalar(select(User).where(User.phone == payload.phone))
    if existing is not None:
        raise AppError(
            status_code=status.HTTP_409_CONFLICT,
            detail="This phone number is already registered",
            code="phone_already_registered",
        )

    user = User(
        name=payload.name,
        phone=payload.phone,
        password_hash=hash_password(payload.password),
        zomato_id=payload.zomato_id,
    )
    db.add(user)
    try:
        db.flush()
        db.add(Vehicle(user_id=user.id, name="My bike", fuel_type="petrol"))
        seeded_cats = seed_default_categories_for_user(db, user.id)
        for qa in DEFAULT_QUICK_ADDS:
            cat_slug = str(qa["category"])
            cat_row = seeded_cats.get(cat_slug)
            db.add(
                QuickAdd(
                    user_id=user.id,
                    label=str(qa["label"]),
                    amount=qa["amount"],  # type: ignore[arg-type]
                    category=cat_slug,
                    category_id=cat_row.id if cat_row else None,
                    sort_order=int(qa["sort_order"]),  # type: ignore[arg-type]
                )
            )
        db.commit()
    except IntegrityError as err:
        db.rollback()
        raise AppError(
            status_code=status.HTTP_409_CONFLICT,
            detail="This phone number is already registered",
            code="phone_already_registered",
        ) from err
    db.refresh(user)

    token = create_access_token(user.id, user.token_version)
    return AuthResponse(access_token=token, user=UserOut.model_validate(user))


@router.post("/login", response_model=AuthResponse)
@limiter.limit("30/minute")
def login(
    request: Request,
    payload: LoginRequest,
    db: Session = Depends(get_db),
) -> AuthResponse:
    """Authenticate with phone and password."""
    enforce_phone_rate_limit("login", payload.phone)

    user = db.scalar(select(User).where(User.phone == payload.phone))
    if user is None or not verify_password(payload.password, user.password_hash):
        raise AppError(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid phone number or password",
            code="invalid_credentials",
        )

    token = create_access_token(user.id, user.token_version)
    return AuthResponse(access_token=token, user=UserOut.model_validate(user))


@router.post("/logout-all", response_model=MessageResponse)
def logout_all_sessions(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> MessageResponse:
    """Revoke all active JWT tokens for the current user by incrementing token_version."""
    current_user.token_version += 1
    db.add(current_user)
    db.commit()
    return MessageResponse(detail="Logged out from all devices")
