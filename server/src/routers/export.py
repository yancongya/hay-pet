"""
CSV 导出端点
对齐 BeeCount: 流式导出
"""

import csv
import io
import json
from datetime import datetime
from fastapi import APIRouter, Depends, Query
from fastapi.responses import StreamingResponse
from sqlalchemy.orm import Session
from ..database import get_db
from ..utils.auth import get_current_user
from ..models.weight import WeightRecord
from ..models.expense import ExpenseRecord
from ..models.event import EventRecord
from ..models.pet import Pet
from ..models.photo import Photo

router = APIRouter(tags=["export"])


@router.get("/export/csv")
async def export_csv(
    year: int = Query(None),
    db: Session = Depends(get_db),
    current_user=Depends(get_current_user),
):
    """导出 CSV"""
    pet_ids = [
        pet.id for pet in db.query(Pet.id).filter(Pet.user_id == current_user.id).all()
    ]
    if not pet_ids:
        pet_ids = []

    weights_query = db.query(WeightRecord).filter(WeightRecord.pet_id.in_(pet_ids))
    expenses_query = db.query(ExpenseRecord).filter(ExpenseRecord.pet_id.in_(pet_ids))
    events_query = db.query(EventRecord).filter(EventRecord.pet_id.in_(pet_ids))
    photos_query = db.query(Photo).filter(Photo.pet_id.in_(pet_ids))
    if year:
        year_prefix = f"{year:04d}"
        weights_query = weights_query.filter(WeightRecord.date.startswith(year_prefix))
        expenses_query = expenses_query.filter(ExpenseRecord.date.startswith(year_prefix))
        events_query = events_query.filter(EventRecord.date.startswith(year_prefix))
        start = datetime(year, 1, 1)
        end = datetime(year + 1, 1, 1)
        photos_query = photos_query.filter(Photo.created_at >= start, Photo.created_at < end)

    weights = weights_query.all()
    expenses = expenses_query.all()
    events = events_query.all()
    photos = photos_query.all()
    
    # 创建 CSV
    output = io.StringIO()
    writer = csv.writer(output)
    
    # 写入表头
    writer.writerow(
        [
            "Type",
            "Pet ID",
            "Date",
            "Amount/Weight",
            "Category",
            "Description",
            "Media Type",
            "Storage Key",
            "Size Bytes",
            "Metadata",
        ]
    )
    
    # 写入体重记录
    for w in weights:
        writer.writerow(
            ["Weight", w.pet_id, w.date, w.weight, "", w.notes or "", "", "", "", ""]
        )
    
    # 写入花费记录
    for e in expenses:
        writer.writerow(
            ["Expense", e.pet_id, e.date, e.amount, e.category, e.notes or "", "", "", "", ""]
        )
    
    # 写入事件记录
    for e in events:
        writer.writerow(
            [
                "Event",
                e.pet_id,
                e.date,
                "",
                e.record_type,
                e.description or "",
                "",
                "",
                "",
                e.metadata_json or "",
            ]
        )

    for p in photos:
        writer.writerow(
            [
                "Media",
                p.pet_id,
                p.taken_at or p.created_at.isoformat(),
                "",
                p.category or "",
                p.name,
                p.type,
                p.storage_key or "",
                p.size_bytes or "",
                json.dumps(
                    {
                        "source": p.source,
                        "record_id": p.record_id,
                        "record_type": p.record_type,
                        "tags": p.tags,
                        "metadata": p.metadata_json,
                    },
                    ensure_ascii=False,
                ),
            ]
        )
    
    output.seek(0)
    
    return StreamingResponse(
        iter([output.getvalue()]),
        media_type="text/csv",
        headers={"Content-Disposition": "attachment; filename=haypet-export.csv"},
    )
