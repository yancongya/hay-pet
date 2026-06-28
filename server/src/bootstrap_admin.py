"""
管理员自动创建
对齐 BeeCount: 数据库为空时自动创建 admin 用户
"""

import os
import secrets
from pathlib import Path
from sqlalchemy.orm import Session


def bootstrap_admin(db: Session, data_dir: str = "/data") -> None:
    """
    数据库为空时自动创建管理员用户
    - 优先使用环境变量 BOOTSTRAP_ADMIN_EMAIL / BOOTSTRAP_ADMIN_PASSWORD
    - 否则使用 owner@haypet.com + 随机密码
    - 密码持久化到 {data_dir}/.initial_admin_password
    """
    from .models.user import User
    from .utils.auth import hash_password

    # 检查是否已有用户
    user_count = db.query(User).count()
    if user_count > 0:
        return

    # 获取管理员配置
    email = os.getenv("BOOTSTRAP_ADMIN_EMAIL", "owner@haypet.com")
    password = os.getenv("BOOTSTRAP_ADMIN_PASSWORD")

    if not password:
        password = secrets.token_urlsafe(16)
        # 持久化密码
        try:
            password_file = Path(data_dir) / ".initial_admin_password"
            Path(data_dir).mkdir(parents=True, exist_ok=True)
            password_file.write_text(password)
            password_file.chmod(0o600)
        except Exception as e:
            print(f"[bootstrap] Warning: Failed to persist admin password: {e}")

    # 创建管理员用户
    admin = User(
        username="admin",
        email=email,
        hashed_password=hash_password(password),
        is_active=True,
        is_admin=True,
    )
    db.add(admin)
    db.commit()

    # 打印醒目横幅
    print("\n" + "=" * 60)
    print("  Hay!Pet 初次启动 - 管理员账户已创建")
    print("=" * 60)
    print(f"  邮箱: {email}")
    print(f"  密码: {password}")
    print("=" * 60)
    print("  请立即登录并修改密码！")
    print("=" * 60 + "\n")
