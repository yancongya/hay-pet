"""
CSV 导出端点
对齐 BeeCount: 流式导出
"""

import csv
import io
from fastapi import APIRouter, Depends, Query
from fastapi.responses import StreamingResponse
from sqlalchemy.orm import Session
from ..database import get_db
from ..utils.auth import get_current_user
from ..models.weight import WeightRecord
from ..models.expense import ExpenseRecord
from ..models.event import EventRecord

router = APIRouter(tags=["export"])


@router.get("/export/csv")
async def export_csv(
    year: int = Query(None),
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """导出 CSV"""
    user_id = current_user.id
    
    # 获取数据
    weights = db.query(WeightRecord).filter(WeightRecord.pet_id == current_user.id).all()
    expenses = db.query(ExpenseRecord).filter(ExpenseRecord.pet_id == current_user.id).all()
    events = db.query(EventRecord).filter(EventRecord.pet_id == current_user.id).all()
    
    # 创建 CSV
    output = io.StringIO()
    writer = csv.writer(output)
    
    # 写入表头
    writer.writerow(["Type", "Date", "Amount/Weight", "Category", "Description"])
    
    # 写入体重记录
    for w in weights:
        writer.writerow(["Weight", w.date, w.weight, "", w.notes or ""])
    
    # 写入花费记录
    for e in expenses:
        writer.writerow(["Expense", e.date, e.amount, e.category, e.description or ""])
    
    # 写入事件记录
    for e in events:
        writer.writerow(["Event", e.date, "", e.record_type, e.description or ""])
    
    output.seek(0)
    
    return StreamingResponse(
        iter([output.getvalue()]),
        media_type="text/csv",
        headers={"Content-Disposition": "attachment; filename=haypet-export.csv"},
    )
