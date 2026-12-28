"""Remote object-storage contracts used by backup jobs."""

from __future__ import annotations

import hashlib
import hmac
import json
from base64 import urlsafe_b64encode
from datetime import UTC, datetime
from pathlib import Path
from urllib.parse import quote, urljoin, urlparse

import httpx
from cryptography.fernet import Fernet, InvalidToken

from ...config import settings

SUPPORTED_PROVIDERS = {"webdav", "s3"}
SECRET_FIELDS = {"password", "secret_key", "service_key", "access_token"}


def _fernet() -> Fernet:
    key = hashlib.sha256((settings.JWT_SECRET + ":backup-config").encode()).digest()
    return Fernet(urlsafe_b64encode(key))


def seal_config(config: dict) -> str:
    return "enc:v1:" + _fernet().encrypt(json.dumps(config).encode()).decode()


def open_config(value: str) -> dict:
    if value.startswith("enc:v1:"):
        try:
            return json.loads(_fernet().decrypt(value[7:].encode()))
        except (InvalidToken, ValueError, json.JSONDecodeError) as exc:
            raise ValueError("Backup remote credentials cannot be decrypted") from exc
    return json.loads(value)


def redact_config(config: dict) -> dict:
    return {
        key: ("********" if key in SECRET_FIELDS and value else value)
        for key, value in config.items()
    }


def validate_config(provider: str, config: dict) -> None:
    required = {
        "webdav": {"url", "username", "password"},
        "s3": {"endpoint", "region", "bucket", "access_key", "secret_key"},
    }
    if provider not in SUPPORTED_PROVIDERS:
        raise ValueError(f"Unsupported backup provider: {provider}")
    unexpected = set(config) - required[provider] - {"path"}
    if unexpected:
        raise ValueError("Unsupported backup configuration fields")
    missing = sorted(key for key in required[provider] if not config.get(key))
    if missing:
        raise ValueError(f"Missing {provider} configuration: {', '.join(missing)}")


def retire_unsupported_remotes(db) -> int:
    """Disable retired configurations and affected schedules; never delete
    existing archives, object-storage data, or historical encrypted configs.
    """
    from ...models.sync import BackupRemote, BackupSchedule

    retired = db.query(BackupRemote).filter(
        BackupRemote.provider.notin_(SUPPORTED_PROVIDERS)
    ).all()
    if not retired:
        return 0
    ids_by_user = {}
    changed = 0
    for remote in retired:
        ids_by_user.setdefault(remote.user_id, set()).add(remote.id)
        if remote.is_enabled:
            remote.is_enabled = False
            changed += 1
    for schedule in db.query(BackupSchedule).filter(BackupSchedule.is_enabled.is_(True)):
        try:
            options = json.loads(schedule.name).get("options", {})
        except (ValueError, TypeError, AttributeError):
            continue
        if ids_by_user.get(schedule.user_id, set()).intersection(options.get("remote_ids") or []):
            schedule.is_enabled = False
            changed += 1
    if changed:
        db.commit()
    return changed


class RemoteClient:
    def __init__(self, provider: str, config: dict, client: httpx.Client | None = None):
        validate_config(provider, config)
        self.provider = provider
        self.config = config
        self.client = client or httpx.Client(timeout=30)

    def test(self) -> None:
        if self.provider == "webdav":
            response = self.client.request(
                "PROPFIND",
                self._webdav_url(""),
                headers={"Depth": "0"},
                auth=self._webdav_auth(),
            )
        else:
            response = self._s3_request(
                "GET", "", params={"list-type": "2", "max-keys": "1"}
            )
        response.raise_for_status()

    def upload(self, source: Path, object_name: str, progress=None) -> None:
        data = source.read_bytes()
        if progress:
            progress(0, len(data))
        if self.provider == "webdav":
            response = self.client.put(
                self._webdav_url(object_name), content=data, auth=self._webdav_auth()
            )
        else:
            response = self._s3_request("PUT", object_name, content=data)
        response.raise_for_status()
        if progress:
            progress(len(data), len(data))

    def download(self, object_name: str) -> bytes:
        if self.provider == "webdav":
            response = self.client.get(
                self._webdav_url(object_name), auth=self._webdav_auth()
            )
        else:
            response = self._s3_request("GET", object_name)
        response.raise_for_status()
        return response.content

    def _webdav_auth(self):
        return (self.config["username"], self.config["password"])

    def _webdav_url(self, name: str) -> str:
        base = self.config["url"].rstrip("/") + "/"
        path = self.config.get("path", "haypet-backups").strip("/")
        return urljoin(base, quote(f"{path}/{name}".strip("/")))

    def _s3_request(
        self,
        method: str,
        name: str,
        *,
        content: bytes = b"",
        params: dict | None = None,
    ):
        endpoint = self.config["endpoint"].rstrip("/")
        bucket = quote(self.config["bucket"], safe="")
        prefix = self.config.get("path", "haypet-backups").strip("/")
        key = quote(f"{prefix}/{name}".strip("/"), safe="/")
        url = f"{endpoint}/{bucket}" + (f"/{key}" if key else "")
        parsed = urlparse(url)
        now = datetime.now(UTC)
        amz_date, date = now.strftime("%Y%m%dT%H%M%SZ"), now.strftime("%Y%m%d")
        payload_hash = hashlib.sha256(content).hexdigest()
        query = "&".join(
            f"{quote(str(k))}={quote(str(v))}"
            for k, v in sorted((params or {}).items())
        )
        headers = {
            "host": parsed.netloc,
            "x-amz-content-sha256": payload_hash,
            "x-amz-date": amz_date,
        }
        signed = ";".join(headers)
        canonical_headers = "".join(f"{k}:{headers[k]}\n" for k in headers)
        canonical = "\n".join(
            [method, parsed.path, query, canonical_headers, signed, payload_hash]
        )
        scope = f"{date}/{self.config['region']}/s3/aws4_request"
        to_sign = "\n".join(
            [
                "AWS4-HMAC-SHA256",
                amz_date,
                scope,
                hashlib.sha256(canonical.encode()).hexdigest(),
            ]
        )

        def sign(key: bytes, value: str) -> bytes:
            return hmac.new(key, value.encode(), hashlib.sha256).digest()

        signing = sign(
            sign(
                sign(
                    sign(("AWS4" + self.config["secret_key"]).encode(), date),
                    self.config["region"],
                ),
                "s3",
            ),
            "aws4_request",
        )
        signature = hmac.new(signing, to_sign.encode(), hashlib.sha256).hexdigest()
        headers["Authorization"] = (
            f"AWS4-HMAC-SHA256 Credential={self.config['access_key']}/{scope}, SignedHeaders={signed}, Signature={signature}"
        )
        return self.client.request(
            method, url, params=params, content=content, headers=headers
        )
