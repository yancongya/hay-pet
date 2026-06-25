from sqlalchemy import Column, String, Integer, DateTime
from datetime import datetime
import uuid
from ..database import Base


class MCPCallLog(Base):
    __tablename__ = "mcp_call_logs"

    id = Column(String, primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String, nullable=False, index=True)
    pat_id = Column(String, nullable=True)
    tool_name = Column(String, nullable=False)
    arguments = Column(String, nullable=True)  # JSON
    status = Column(String, nullable=False)  # success/error
    result_summary = Column(String, nullable=True)
    duration_ms = Column(Integer, nullable=True)
    client_ip = Column(String, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
