from uuid import UUID

from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.constants import DEFAULT_SPEND_CATEGORIES
from app.core.errors import AppError
from app.models.category import SpendCategoryModel
from app.models.spend import SpendEntry
from app.schemas.category import CategoryOut
from app.schemas.spend import SpendOut


def to_category_out(row: SpendCategoryModel) -> CategoryOut:
    """Serialize a SpendCategoryModel row to CategoryOut with icon_key mirror."""
    return CategoryOut(
        id=row.id,
        slug=row.slug,
        system_key=row.system_key,
        name=row.name,
        icon=row.icon,
        icon_key=row.icon,
        color=row.color,
        sort_order=row.sort_order,
        is_default=row.user_id is None or row.system_key is not None,
        archived_at=row.archived_at,
        created_at=row.created_at,
    )


def seed_default_categories_for_user(db: Session, user_id: UUID) -> dict[str, SpendCategoryModel]:
    """Seed the 7 default editable spend categories for a newly registered user."""
    seeded: dict[str, SpendCategoryModel] = {}
    for item in DEFAULT_SPEND_CATEGORIES:
        slug = str(item["slug"])
        cat = SpendCategoryModel(
            user_id=user_id,
            slug=slug,
            system_key=str(item.get("system_key", slug)),
            name=str(item["name"]),
            icon=str(item["icon"]),
            color=str(item["color"]),
            sort_order=int(item["sort_order"]),  # type: ignore[arg-type]
            is_active=True,
        )
        db.add(cat)
        seeded[slug] = cat
    db.flush()
    return seeded


def list_user_categories(
    db: Session,
    user_id: UUID | None = None,
    *,
    include_archived: bool = False,
) -> list[SpendCategoryModel]:
    """Return user's own spend categories (or system templates if unauthenticated)."""
    if user_id is None:
        return list(
            db.scalars(
                select(SpendCategoryModel)
                .where(
                    SpendCategoryModel.user_id.is_(None),
                    SpendCategoryModel.is_active.is_(True),
                    SpendCategoryModel.archived_at.is_(None),
                )
                .order_by(SpendCategoryModel.sort_order.asc(), SpendCategoryModel.created_at.asc())
            ).all()
        )

    filters = [SpendCategoryModel.user_id == user_id]
    if not include_archived:
        filters.extend(
            [
                SpendCategoryModel.is_active.is_(True),
                SpendCategoryModel.archived_at.is_(None),
            ]
        )

    rows = list(
        db.scalars(
            select(SpendCategoryModel)
            .where(*filters)
            .order_by(SpendCategoryModel.sort_order.asc(), SpendCategoryModel.created_at.asc())
        ).all()
    )
    if rows or include_archived:
        return rows

    # Fallback if a legacy user has no user-owned rows yet
    return list_user_categories(db, None, include_archived=False)


def list_active_categories(db: Session, user_id: UUID | None = None) -> list[SpendCategoryModel]:
    """Return active categories for pickers."""
    return list_user_categories(db, user_id, include_archived=False)


def resolve_spend_category(
    db: Session,
    user_id: UUID,
    slug: str | None = None,
    category_id: UUID | None = None,
) -> SpendCategoryModel:
    """Resolve an active category belonging to user (or system template fallback)."""
    base_filters = [
        SpendCategoryModel.is_active.is_(True),
        SpendCategoryModel.archived_at.is_(None),
        or_(
            SpendCategoryModel.user_id == user_id,
            SpendCategoryModel.user_id.is_(None),
        ),
    ]
    if category_id is not None:
        row = db.scalar(
            select(SpendCategoryModel)
            .where(*base_filters, SpendCategoryModel.id == category_id)
            .order_by(SpendCategoryModel.user_id.desc().nulls_last())
        )
        if row is not None:
            return row
        raise AppError(
            status_code=422,
            detail="Unknown or archived spend category",
            code="validation_error",
        )

    cleaned = (slug or "").strip().lower()
    row = db.scalar(
        select(SpendCategoryModel)
        .where(*base_filters, SpendCategoryModel.slug == cleaned)
        .order_by(SpendCategoryModel.user_id.desc().nulls_last())
    )
    if row is None:
        raise AppError(
            status_code=422,
            detail=f"Unknown spend category: {slug}",
            code="validation_error",
        )
    return row


def validate_spend_category(db: Session, slug: str, user_id: UUID) -> str:
    """Ensure category slug exists as active and return its canonical slug."""
    return resolve_spend_category(db, user_id, slug=slug).slug


def build_category_lookup(
    db: Session,
    user_id: UUID,
) -> tuple[dict[UUID, SpendCategoryModel], dict[str, SpendCategoryModel]]:
    """Load user + template categories (including archived) for history/report resolution."""
    rows = db.scalars(
        select(SpendCategoryModel)
        .where(
            or_(
                SpendCategoryModel.user_id == user_id,
                SpendCategoryModel.user_id.is_(None),
            )
        )
        .order_by(SpendCategoryModel.user_id.asc().nulls_first())
    ).all()
    by_id: dict[UUID, SpendCategoryModel] = {}
    by_slug: dict[str, SpendCategoryModel] = {}
    for row in rows:
        by_id[row.id] = row
        by_slug[row.slug] = row
    return by_id, by_slug


def spend_to_out(
    entry: SpendEntry,
    by_id: dict[UUID, SpendCategoryModel],
    by_slug: dict[str, SpendCategoryModel],
    *,
    fuel_log_id: UUID | None = None,
) -> SpendOut:
    """Serialize SpendEntry with live category metadata resolved by category_id or slug."""
    cat = by_id.get(entry.category_id) if entry.category_id else None
    if cat is None:
        cat = by_slug.get(entry.category)
    return SpendOut(
        id=entry.id,
        entry_date=entry.entry_date,
        amount=entry.amount,
        category=cat.slug if cat is not None else entry.category,
        category_id=cat.id if cat is not None else entry.category_id,
        category_name=cat.name if cat is not None else None,
        category_color=cat.color if cat is not None else None,
        category_icon=cat.icon if cat is not None else None,
        note=entry.note,
        client_id=entry.client_id,
        fuel_log_id=fuel_log_id,
        created_at=entry.created_at,
        updated_at=entry.updated_at,
    )
