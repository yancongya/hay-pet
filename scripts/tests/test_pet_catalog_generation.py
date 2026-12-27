import json
from pathlib import Path
import runpy
import unittest

ROOT = Path(__file__).resolve().parents[2]


class PetCatalogGenerationTests(unittest.TestCase):
    def test_generated_snapshots_are_exact(self):
        generator = runpy.run_path(str(ROOT / "scripts/generate-pet-config.py"))
        for path, expected in generator["generated_outputs"]().items():
            self.assertEqual(path.read_bytes(), expected, str(path))

    def test_reference_integrity_and_no_duplicate_ids(self):
        catalog = json.loads((ROOT / "server/src/defaults/pet_config.json").read_text(encoding="utf-8"))
        for group in ("types", "breeds", "colors", "avatar_presets", "age_stages"):
            ids = [item["id"] for item in catalog[group]]
            self.assertEqual(len(ids), len(set(ids)), group)
        types = {item["id"] for item in catalog["types"]}
        colors = {item["id"] for item in catalog["colors"]}
        self.assertEqual(len(catalog["breeds"]), 45)
        for breed in catalog["breeds"]:
            self.assertIn(breed["type"], types)
            self.assertLessEqual(set(breed.get("colors", [])), colors)
        for item in catalog["avatar_presets"]:
            self.assertTrue((ROOT / "frontend/public" / item["asset"].lstrip("/")).is_file())
        for group, items in catalog["record_categories"].items():
            ids = {item["id"] for item in items}
            self.assertEqual(len(ids), len(items), group)
            for item in items:
                self.assertFalse(ids.intersection(item.get("aliases", [])), group)
