from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException
from sqlalchemy.orm import Session
from ..database import get_db
from ..models.user import User
from ..schemas.user import (
    UserCreate,
    UserLogin,
    UserResponse,
    Token,
    AuthTokenResponse,
    PasswordChange,
    MemberCreate,
    MemberUpdate,
    MemberPasswordReset,
)
from ..utils.auth import (
    hash_password,
    verify_password,
    create_access_token,
    get_current_user,
    revoke_user_sessions,
)
from ..websocket_manager import ws_manager

router = APIRouter(prefix="/api/v1/auth", tags=["auth"])


def _ensure_admin(user: User) -> None:
    if not user.is_admin:
        raise HTTPException(status_code=403, detail="需要管理员权限")


@router.post("/register", response_model=AuthTokenResponse)
def register(data: UserCreate, db: Session = Depends(get_db)):
    if db.query(User).filter(User.username == data.username).first():
        raise HTTPException(status_code=400, detail="用户名已存在")
    if db.query(User).filter(User.email == data.email).first():
        raise HTTPException(status_code=400, detail="邮箱已被注册")

    is_first = db.query(User).count() == 0
    user = User(
        username=data.username,
        email=data.email,
        hashed_password=hash_password(data.password),
        is_admin=is_first,
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    token = create_access_token(user.id, user.session_version)
    return AuthTokenResponse(
        access_token=token,
        token_type="bearer",
        user=UserResponse.model_validate(user),
    )


@router.post("/login", response_model=AuthTokenResponse)
def login(data: UserLogin, db: Session = Depends(get_db)):
    user = (
        db.query(User)
        .filter((User.username == data.username) | (User.email == data.username))
        .first()
    )

    if not user or not verify_password(data.password, user.hashed_password):
        raise HTTPException(status_code=401, detail="用户名或密码错误")

    if not user.is_enabled:
        raise HTTPException(status_code=403, detail="账号已被禁用")

    token = create_access_token(user.id, user.session_version)
    return AuthTokenResponse(
        access_token=token,
        token_type="bearer",
        user=UserResponse.model_validate(user),
    )


@router.get("/me", response_model=UserResponse)
def get_me(user: User = Depends(get_current_user)):
    return user


@router.post("/change-password")
def change_password(
    data: PasswordChange,
    background_tasks: BackgroundTasks,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if not verify_password(
        data.old_password, user.hashed_password
    ):
        raise HTTPException(status_code=400, detail="当前密码不正确")
    user.hashed_password = hash_password(data.new_password)
    revoke_user_sessions(db, user.id)
    db.commit()
    background_tasks.add_task(ws_manager.disconnect_user, user.id)
    return {"message": "密码已修改"}


# ── Member management (admin only) ──────────────────────────────────────────


@router.post("/members/{member_id}/password")
def reset_member_password(
    member_id: str,
    data: MemberPasswordReset,
    background_tasks: BackgroundTasks,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    member = db.query(User).filter(User.id == member_id).first()
    if not member:
        raise HTTPException(status_code=404, detail="成员不存在")
    if member.id == user.id:
        raise HTTPException(status_code=400, detail="修改自己的密码需要验证当前密码")
    member.hashed_password = hash_password(data.new_password)
    revoke_user_sessions(db, member.id)
    db.commit()
    background_tasks.add_task(ws_manager.disconnect_user, member.id)
    return {"message": "成员密码已重置"}


@router.get("/members", response_model=list[UserResponse])
def list_members(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    return db.query(User).order_by(User.created_at.desc()).all()


@router.post("/members", response_model=UserResponse)
def create_member(
    data: MemberCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    if db.query(User).filter(User.username == data.username).first():
        raise HTTPException(status_code=400, detail="用户名已存在")
    if db.query(User).filter(User.email == data.email).first():
        raise HTTPException(status_code=400, detail="邮箱已被注册")

    member = User(
        username=data.username,
        email=data.email,
        hashed_password=hash_password(data.password),
        is_admin=data.is_admin,
    )
    db.add(member)
    db.commit()
    db.refresh(member)
    return member


@router.patch("/members/{member_id}", response_model=UserResponse)
def update_member(
    member_id: str,
    data: MemberUpdate,
    background_tasks: BackgroundTasks,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    member = db.query(User).filter(User.id == member_id).first()
    if not member:
        raise HTTPException(status_code=404, detail="成员不存在")
    if member.id == user.id:
        raise HTTPException(status_code=400, detail="不能修改自己")

    if data.is_admin is not None:
        member.is_admin = data.is_admin
    if data.is_enabled is not None:
        member.is_enabled = data.is_enabled
        if not data.is_enabled:
            revoke_user_sessions(db, member.id)
            background_tasks.add_task(ws_manager.disconnect_user, member.id)
    db.commit()
    db.refresh(member)
    return member


@router.delete("/members/{member_id}")
def delete_member(
    member_id: str,
    background_tasks: BackgroundTasks,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _ensure_admin(user)
    member = db.query(User).filter(User.id == member_id).first()
    if not member:
        raise HTTPException(status_code=404, detail="成员不存在")
    if member.id == user.id:
        raise HTTPException(status_code=400, detail="不能删除自己")

    revoke_user_sessions(db, member.id)
    db.delete(member)
    db.commit()
    background_tasks.add_task(ws_manager.disconnect_user, member_id)
    return {"message": "成员已删除"}
