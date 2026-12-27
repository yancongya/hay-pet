"""Device management API — track devices, sessions, and online status."""

from fastapi import APIRouter, Depends, Query, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy import desc, func, and_
from typing import Optional
from datetime import datetime, timedelta

from ..database import get_db
from ..models.user import User
from ..models.device import Device
from ..schemas.device import DeviceCreate, DeviceHeartbeat, DeviceResponse, DeviceListResponse
from ..utils.auth import get_current_user
from ..utils.time import utc_now

router = APIRouter(prefix="/api/v1/devices", tags=["devices"])

# Online threshold: device is "online" if seen within this duration
ONLINE_THRESHOLD_MINUTES = 15


def _is_online(device: Device) -> bool:
    """Check if device is currently online."""
    if not device.last_seen_at:
        return False
    threshold = utc_now() - timedelta(minutes=ONLINE_THRESHOLD_MINUTES)
    return device.last_seen_at > threshold


def _device_to_response(device: Device) -> dict:
    """Convert Device model to response dict."""
    return {
        "id": device.id,
        "name": device.name,
        "platform": device.platform,
        "app_version": device.app_version,
        "os_version": device.os_version,
        "device_model": device.device_model,
        "last_ip": device.last_ip,
        "last_seen_at": device.last_seen_at.isoformat()
        if device.last_seen_at
        else None,
        "created_at": device.created_at.isoformat() if device.created_at else None,
        "is_online": _is_online(device),
    }


@router.get("", response_model=DeviceListResponse)
def list_devices(
    view: str = Query("deduped", description="View mode: 'deduped' or 'sessions'"),
    active_within_days: int = Query(
        30, ge=1, le=365, description="Filter active devices within N days"
    ),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """List devices for the current user."""
    cutoff = utc_now() - timedelta(days=active_within_days)

    query = db.query(Device).filter(
        Device.user_id == user.id,
        Device.revoked_at.is_(None),
        Device.last_seen_at >= cutoff,
    )

    if view == "deduped":
        # Group by (name, platform, device_model) and take the most recent
        devices = query.order_by(desc(Device.last_seen_at)).all()

        # Deduplicate by (name, platform, device_model)
        seen = set()
        deduped = []
        for d in devices:
            key = (d.name, d.platform, d.device_model)
            if key not in seen:
                seen.add(key)
                deduped.append(d)

        items = [_device_to_response(d) for d in deduped]
    else:
        # Return all sessions
        devices = query.order_by(desc(Device.last_seen_at)).all()
        items = [_device_to_response(d) for d in devices]

    # Count online devices
    online_count = sum(1 for item in items if item["is_online"])

    return DeviceListResponse(
        items=items,
        total=len(items),
        online_count=online_count,
    )


@router.post("", response_model=DeviceResponse)
def register_device(
    data: DeviceCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Register or update a device."""
    # Check if device already exists (by name + platform + user)
    existing = (
        db.query(Device)
        .filter(
            Device.user_id == user.id,
            Device.name == data.name,
            Device.platform == data.platform,
            Device.revoked_at.is_(None),
        )
        .first()
    )

    if existing:
        # Update existing device
        if data.app_version is not None:
            existing.app_version = data.app_version
        existing.os_version = data.os_version
        existing.device_model = data.device_model
        existing.last_seen_at = utc_now()
        db.commit()
        db.refresh(existing)
        return _device_to_response(existing)

    # Create new device
    device = Device(
        user_id=user.id,
        name=data.name,
        platform=data.platform,
        app_version=data.app_version,
        os_version=data.os_version,
        device_model=data.device_model,
        last_seen_at=utc_now(),
    )
    db.add(device)
    db.commit()
    db.refresh(device)

    return _device_to_response(device)


@router.post("/{device_id}/heartbeat")
def device_heartbeat(
    device_id: str,
    data: Optional[DeviceHeartbeat] = None,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Update device last seen time."""
    device = (
        db.query(Device)
        .filter(
            Device.id == device_id,
            Device.user_id == user.id,
            Device.revoked_at.is_(None),
        )
        .first()
    )

    if not device:
        raise HTTPException(status_code=404, detail="Device not found")

    device.last_seen_at = utc_now()
    if data is not None and data.app_version is not None:
        device.app_version = data.app_version
    db.commit()

    return {"status": "ok"}


@router.post("/{device_id}/revoke")
def revoke_device(
    device_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Revoke a device (mark as revoked, invalidate sessions)."""
    device = (
        db.query(Device)
        .filter(Device.id == device_id, Device.user_id == user.id)
        .first()
    )

    if not device:
        raise HTTPException(status_code=404, detail="Device not found")

    device.revoked_at = utc_now()
    db.commit()

    return {"status": "revoked", "device_id": device_id}


@router.get("/online")
def get_online_devices(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Get currently online devices."""
    threshold = utc_now() - timedelta(minutes=ONLINE_THRESHOLD_MINUTES)

    devices = (
        db.query(Device)
        .filter(
            Device.user_id == user.id,
            Device.revoked_at.is_(None),
            Device.last_seen_at >= threshold,
        )
        .order_by(desc(Device.last_seen_at))
        .all()
    )

    return {
        "items": [_device_to_response(d) for d in devices],
        "count": len(devices),
    }
