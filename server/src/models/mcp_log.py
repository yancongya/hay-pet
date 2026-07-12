from sqlalchemy import Column, String, Integer, DateTime, Index
from datetime import datetime
import uuid
from ..database import Base
from ..utils.time import utc_now


class MCPCallLog(Base):
    __tablename__ = "mcp_call_logs"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, nullable=False, index=True)
    pat_id = Column(String, nullable=True, index=True)
    pat_prefix = Column(String(20), nullable=True)  # Cached for display
    pat_name = Column(String(100), nullable=True)  # Cached to avoid JOIN
    tool_name = Column(String, nullable=False, index=True)
    args_summary = Column(String(200), nullable=True)  # Truncated args
    status = Column(String, nullable=False)  # ok/error
    error_message = Column(String, nullable=True)
    duration_ms = Column(Integer, nullable=True)
    client_ip = Column(String, nullable=True)
    called_at = Column(DateTime, default=utc_now, index=True)

    # Composite index for common queries
    __table_args__ = (
        Index("ix_mcp_calls_user_called", "user_id", "called_at"),
        Index("ix_mcp_calls_user_tool", "user_id", "tool_name"),
    )
