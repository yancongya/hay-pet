"""
Bootstrap 机制
对齐 BeeCount: JWT_SECRET 自动生成 + 持久化
"""

import os
import secrets
from pathlib import Path


def get_or_create_jwt_secret(data_dir: str = "/data") -> str:
    """
    获取或创建 JWT_SECRET
    - 优先使用环境变量
    - 否则从文件读取或自动生成
    - 持久化到 {data_dir}/.jwt_secret
    """
    # 1. 优先使用环境变量
    env_secret = os.getenv("JWT_SECRET")
    if env_secret and len(env_secret) >= 32:
        return env_secret

    # 2. 尝试从文件读取
    secret_file = Path(data_dir) / ".jwt_secret"
    if secret_file.exists():
        try:
            secret = secret_file.read_text().strip()
            if len(secret) >= 32:
                return secret
        except Exception:
            pass

    # 3. 自动生成新密钥
    secret = secrets.token_hex(32)  # 64 hex chars = 32 bytes

    # 4. 持久化到文件
    try:
        Path(data_dir).mkdir(parents=True, exist_ok=True)
        secret_file.write_text(secret)
        # chmod 600 (仅所有者可读写)
        secret_file.chmod(0o600)
    except Exception as e:
        print(f"[bootstrap] Warning: Failed to persist JWT_SECRET: {e}")

    return secret
