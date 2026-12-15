from datetime import date

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.core.constants import today_ist
from app.core.db import get_db
from app.core.deps import get_current_user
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


@router.get("/summary", response_model=ReportSummaryOut)
def get_reports_summary(
    period: ReportPeriod = Query(default="week"),
    target_date: date | None = Query(default=None, alias="date"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ReportSummaryOut:
    """Return calendar week/month income, spend, net, efficiency, and smart insights."""
    ref_date = target_date or today_ist()
    return build_report_summary(db, current_user, period, ref_date)


@router.get("/income-analysis", response_model=IncomeAnalysisOut)
def get_income_analysis(
    period: ReportPeriod = Query(default="week"),
    target_date: date | None = Query(default=None, alias="date"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> IncomeAnalysisOut:
    """Return daily earnings series, split percentages, best weekday (8w), and comparisons."""
    ref_date = target_date or today_ist()
    return build_income_analysis(db, current_user.id, period, ref_date)


@router.get("/spend-analysis", response_model=SpendAnalysisOut)
def get_spend_analysis(
    period: ReportPeriod = Query(default="week"),
    target_date: date | None = Query(default=None, alias="date"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SpendAnalysisOut:
    """Return spend category breakdown with percentages and daily series."""
    ref_date = target_date or today_ist()
    return build_spend_analysis(db, current_user.id, period, ref_date)
