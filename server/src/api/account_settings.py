"""Read the authenticated account's effective settings without moving cursors."""

from fastapi import APIRouter, Depends, HTTPException, Response
from sqlalchemy.orm import Session

from ..database import get_db
from ..services.account_settings import settings_snapshot
from ..services.record_sync import RecordSyncError
from ..utils.auth import get_current_user


router = APIRouter(prefix="/api/v1/settings", tags=["settings"])


@router.get("")
def read_settings(response: Response, db: Session = Depends(get_db),
                  user=Depends(get_current_user)):
    response.headers["Cache-Control"] = "no-store"
    try:
        return settings_snapshot(db, user.id)
    except RecordSyncError as error:
        raise HTTPException(status_code=409, detail=error.detail,
                            headers={"Cache-Control": "no-store"}) from None
