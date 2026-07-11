from fastapi import APIRouter, Depends, HTTPException, Query, Response
from sqlalchemy.orm import Session

from ..database import get_db
from ..models.user import User
from ..models.user_tag import UserTag
from ..schemas.user_tag import UserTagCreate, UserTagResponse, UserTagScope, UserTagUpdate
from ..services.user_tag_service import (
    UserTagError,
    create_user_tag,
    delete_user_tag,
    update_user_tag,
)
from ..utils.auth import get_current_user
from ..websocket_manager import ws_manager

router = APIRouter(prefix="/api/v1/tags", tags=["tags"])


def _raise_service_error(error: UserTagError) -> None:
    raise HTTPException(status_code=error.status_code, detail=error.detail) from error


@router.get("", response_model=list[UserTagResponse])
def list_tags(
    scope: UserTagScope | None = Query(default=None),
    include_deleted: bool = Query(default=False),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    query = db.query(UserTag).filter(UserTag.user_id == user.id)
    if scope is not None:
        query = query.filter(UserTag.scope == scope)
    if not include_deleted:
        query = query.filter(UserTag.deleted_at.is_(None))
    return query.order_by(UserTag.scope, UserTag.sort, UserTag.created_at).all()


@router.post("", response_model=UserTagResponse, status_code=201)
async def create_tag(
    data: UserTagCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    try:
        payload = data.model_dump(exclude={"id"})
        tag = create_user_tag(
            db, user.id, payload, entity_id=str(data.id) if data.id else None
        )
        db.commit()
        db.refresh(tag)
        await ws_manager.broadcast_sync_change(
            user_id=user.id,
            entity_type="user_tag",
            entity_id=tag.id,
            action="create",
            device_id=None,
        )
        return tag
    except UserTagError as error:
        db.rollback()
        _raise_service_error(error)


@router.put("/{tag_id}", response_model=UserTagResponse)
async def update_tag(
    tag_id: str,
    data: UserTagUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    try:
        tag = update_user_tag(db, user.id, tag_id, data.model_dump(exclude_unset=True))
        db.commit()
        db.refresh(tag)
        await ws_manager.broadcast_sync_change(
            user_id=user.id,
            entity_type="user_tag",
            entity_id=tag.id,
            action="update",
            device_id=None,
        )
        return tag
    except UserTagError as error:
        db.rollback()
        _raise_service_error(error)


@router.delete("/{tag_id}", status_code=204)
async def delete_tag(
    tag_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    try:
        tag = delete_user_tag(db, user.id, tag_id)
        db.commit()
        await ws_manager.broadcast_sync_change(
            user_id=user.id,
            entity_type="user_tag",
            entity_id=tag.id,
            action="delete",
            device_id=None,
        )
        return Response(status_code=204)
    except UserTagError as error:
        db.rollback()
        _raise_service_error(error)
