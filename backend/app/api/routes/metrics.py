import logging
from typing import Any

from fastapi import APIRouter, Depends
from sqlmodel import func, select

from app.api.deps import SessionDep, require_role
from app.models import Item, User, UserRole

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/metrics", tags=["metrics"])


@router.get(
    "/",
    dependencies=[Depends(require_role(UserRole.ADMIN, UserRole.MANAGER))],
)
def read_metrics(session: SessionDep) -> dict[str, Any]:
    """
    Retrieve basic platform metrics.

    Returns:
        dict with total_users, total_items, users_by_role counts.
    """
    total_users = session.exec(select(func.count()).select_from(User)).one()
    total_items = session.exec(select(func.count()).select_from(Item)).one()

    # Aggregate counts only — no sensitive user data exposed in metrics
    users_by_role = {}
    for role in UserRole:
        count = session.exec(
            select(func.count()).select_from(User).where(User.role == role)
        ).one()
        users_by_role[role.value] = count

    logger.info(f"Metrics retrieved: {total_users} users, {total_items} items")
    return {
        "total_users": total_users,
        "total_items": total_items,
        "users_by_role": users_by_role,
    }
