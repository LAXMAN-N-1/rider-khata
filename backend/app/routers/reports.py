from datetime import date

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.core.constants import today_ist
from app.core.db import get_db
from app.core.deps import get_current_user
from app.core.errors import AppError
from app.models.user import User
from app.schemas.report import (
    IncomeAnalysisOut,
    ReportPeriod,
    ReportSummaryOut,
    SpendAnalysisOut,
)
from app.services.reports import (
    build_income_analysis,
    build_report_summary,
    build_spend_analysis,
)

router = APIRouter(prefix="/reports", tags=["reports"])


def _validate_range(from_date: date | None, to_date: date | None) -> tuple[date | None, date | None]:
    if from_date is not None and to_date is None:
        to_date = today_ist()
    if from_date is None and to_date is not None:
        raise AppError(
            status_code=422,
            detail="Both 'from' and 'to' dates are required when filtering by custom range",
            code="validation_error",
        )
    if from_date is not None and to_date is not None and from_date > to_date:
        raise AppError(
            status_code=422,
            detail="'from' date must be on or before 'to' date",
            code="validation_error",
        )
    return from_date, to_date


@router.get("/summary", response_model=ReportSummaryOut)
def get_reports_summary(
    period: ReportPeriod = Query(default="week"),
    target_date: date | None = Query(default=None, alias="date"),
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ReportSummaryOut:
    """Return week/month/custom-range income, spend, net, efficiency, and smart insights."""
    custom_from, custom_to = _validate_range(from_date, to_date)
    ref_date = custom_to or target_date or today_ist()
    return build_report_summary(
        db,
        current_user,
        period,
        ref_date,
        custom_from=custom_from,
        custom_to=custom_to,
    )


@router.get("/income-analysis", response_model=IncomeAnalysisOut)
def get_income_analysis(
    period: ReportPeriod = Query(default="week"),
    target_date: date | None = Query(default=None, alias="date"),
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> IncomeAnalysisOut:
    """Return daily earnings series, split percentages, best weekday (8w), and comparisons."""
    custom_from, custom_to = _validate_range(from_date, to_date)
    ref_date = custom_to or target_date or today_ist()
    return build_income_analysis(
        db,
        current_user.id,
        period,
        ref_date,
        custom_from=custom_from,
        custom_to=custom_to,
    )


@router.get("/spend-analysis", response_model=SpendAnalysisOut)
def get_spend_analysis(
    period: ReportPeriod = Query(default="week"),
    target_date: date | None = Query(default=None, alias="date"),
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendAnalysisOut:
    """Return spend category breakdown with percentages, live colors/names, and daily series."""
    custom_from, custom_to = _validate_range(from_date, to_date)
    ref_date = custom_to or target_date or today_ist()
    return build_spend_analysis(
        db,
        current_user.id,
        period,
        ref_date,
        custom_from=custom_from,
        custom_to=custom_to,
    )
