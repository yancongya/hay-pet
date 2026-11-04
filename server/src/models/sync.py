"""
同步相关模型
对齐 BeeCount: Event Sourcing + CQRS
"""

from sqlalchemy import Column, String, DateTime, Integer, Text, Boolean, ForeignKey, Index
from sqlalchemy.orm import relationship
from datetime import datetime
import uuid
from ..database import Base
from ..utils.time import utc_now


class SyncChange(Base):
    """同步变更日志 - 不可变的增量事件流"""
    __tablename__ = "sync_changes"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    change_id = Column(Integer, autoincrement=True, unique=True, index=True)
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    
    # 实体信息
    entity_type = Column(String(50), nullable=False, index=True)  # pet, weight, expense, event, photo
    entity_id = Column(String, nullable=False, index=True)
    action = Column(String(20), nullable=False)  # create, update, delete
    
    # 变更数据
    data = Column(Text, nullable=True)  # JSON 格式的变更数据
    request_fingerprint = Column(String(64), nullable=True)
    
    # 设备信息
    device_id = Column(String(100), nullable=True)
    
    # 时间戳
    updated_at = Column(DateTime, nullable=False)
    created_at = Column(DateTime, default=utc_now)
    
    # 索引
    __table_args__ = (
        Index('ix_sync_changes_entity', 'entity_type', 'entity_id'),
        Index('ix_sync_changes_user_type', 'user_id', 'entity_type'),
        Index('ix_sync_changes_user_request', 'user_id', 'request_fingerprint', unique=True),
    )


class SyncCursor(Base):
    """同步游标 - 记录每个用户的同步位置"""
    __tablename__ = "sync_cursors"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, ForeignKey("users.id"), nullable=False, unique=True, index=True)
    last_change_id = Column(Integer, default=0)
    updated_at = Column(DateTime, default=utc_now, onupdate=utc_now)


class BackupRemote(Base):
    """备份远端配置"""
    __tablename__ = "backup_remotes"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    name = Column(String(100), nullable=False)
    provider = Column(String(50), nullable=False)  # s3, b2, gdrive, webdav
    config = Column(Text, nullable=False)  # JSON 格式的配置
    is_enabled = Column(Boolean, default=True)
    created_at = Column(DateTime, default=utc_now)
    updated_at = Column(DateTime, default=utc_now, onupdate=utc_now)


class BackupSchedule(Base):
    """备份计划"""
    __tablename__ = "backup_schedules"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    name = Column(String(100), nullable=False)
    cron_expression = Column(String(50), nullable=False)  # Cron 表达式
    retention_days = Column(Integer, default=30)
    is_enabled = Column(Boolean, default=True)
    created_at = Column(DateTime, default=utc_now)
    updated_at = Column(DateTime, default=utc_now, onupdate=utc_now)


class BackupRun(Base):
    """备份运行记录"""
    __tablename__ = "backup_runs"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, ForeignKey("users.id"), nullable=False, index=True)
    schedule_id = Column(String, ForeignKey("backup_schedules.id"), nullable=True)
    status = Column(String(20), default="pending")  # pending, running, completed, failed
    file_size = Column(Integer, default=0)
    file_path = Column(String, nullable=True)
    error_message = Column(Text, nullable=True)
    started_at = Column(DateTime, default=utc_now)
    completed_at = Column(DateTime, nullable=True)
