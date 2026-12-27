from concurrent.futures import ThreadPoolExecutor
from threading import Barrier
from types import SimpleNamespace

from fastapi import HTTPException
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from src.api.pet_config import _save_global_config
from src.defaults.pet_config import default_pet_config
from src.models.pet_config import PetConfigVersion


def test_two_independent_sqlite_sessions_cannot_both_save_stale_catalog(tmp_path):
    engine = create_engine("sqlite:///" + (tmp_path / "catalog.db").as_posix())
    PetConfigVersion.__table__.create(engine)
    session = sessionmaker(bind=engine)
    with session() as db:
        db.add(PetConfigVersion(version=1, config_json=default_pet_config()))
        db.commit()
    barrier = Barrier(2)

    def save(label):
        with session() as db:
            config = default_pet_config()
            config["types"][0]["label"] = label
            barrier.wait(timeout=5)
            try:
                result = _save_global_config(db, config, SimpleNamespace(id="test-admin"), expected_version=1)
                return (200, result["version"], label)
            except HTTPException as error:
                db.rollback()
                return (error.status_code, None, label)

    try:
        with ThreadPoolExecutor(max_workers=2) as pool:
            outcomes = list(pool.map(save, ["A", "B"]))
        assert sorted(item[0] for item in outcomes) == [200, 409]
        winner = next(item for item in outcomes if item[0] == 200)
        assert winner[1] == 2
        with session() as db:
            rows = db.query(PetConfigVersion).order_by(PetConfigVersion.version).all()
            assert [row.version for row in rows] == [1, 2]
            assert rows[-1].config_json["types"][0]["label"] == winner[2]
    finally:
        engine.dispose()
