from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from typing import List
import hashlib
import secrets
import json
from datetime import datetime, timedelta
from ..database import get_db
from ..models.user import User
from ..models.pat import PersonalAccessToken
from ..schemas.pat import PATCreate, PATResponse, PATCreatedResponse
from ..utils.auth import get_current_user
from ..utils.time import utc_now

router = APIRouter(prefix="/api/v1/pats", tags=["pats"])


def generate_token() -> tuple[str, str, str]:
    """Generate a new PAT token. Returns (token, hash, prefix)"""
    token = f"hpmcp_{secrets.token_urlsafe(32)}"
    token_hash = hashlib.sha256(token.encode()).hexdigest()
    prefix = token[:12]
    return token, token_hash, prefix


@router.get("", response_model=List[PATResponse])
def list_pats(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """List all PATs for the current user"""
    return (
        db.query(PersonalAccessToken)
        .filter(
            PersonalAccessToken.user_id == user.id,
            PersonalAccessToken.revoked_at.is_(None),
        )
        .all()
    )


@router.post("", response_model=PATCreatedResponse)
def create_pat(
    data: PATCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Create a new PAT"""
    token, token_hash, prefix = generate_token()

    expires_at = None
    if data.expires_in_days:
        expires_at = utc_now() + timedelta(days=data.expires_in_days)

    pat = PersonalAccessToken(
        user_id=user.id,
        name=data.name,
        token_hash=token_hash,
        prefix=prefix,
        scopes=json.dumps(data.scopes),
        expires_at=expires_at,
    )
    db.add(pat)
    db.commit()
    db.refresh(pat)

    return PATCreatedResponse(
        id=pat.id,
        name=pat.name,
        prefix=pat.prefix,
        scopes=data.scopes,
        expires_at=pat.expires_at,
        created_at=pat.created_at,
        token=token,  # Only time the full token is returned
    )


@router.delete("/{pat_id}")
def revoke_pat(
    pat_id: str, user: User = Depends(get_current_user), db: Session = Depends(get_db)
):
    """Revoke a PAT"""
    pat = (
        db.query(PersonalAccessToken)
        .filter(
            PersonalAccessToken.id == pat_id, PersonalAccessToken.user_id == user.id
        )
        .first()
    )
    if not pat:
        raise HTTPException(status_code=404, detail="PAT not found")

    pat.revoked_at = utc_now()
    db.commit()
    return {"message": "PAT revoked"}
