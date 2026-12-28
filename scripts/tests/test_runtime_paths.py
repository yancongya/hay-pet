import importlib.util
from pathlib import Path
import unittest

path=Path(__file__).resolve().parents[1]/'qa'/'check_runtime_paths.py'
spec=importlib.util.spec_from_file_location('check_runtime_paths',path)
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)

class RuntimePathsTest(unittest.TestCase):
    def test_runtime_secrets_and_data_blocked(self):
        for p in ('server/data/.jwt_secret','server/data/.initial_admin_password','legacy/server/data/runtime.json','server/.env','frontend/.env.production.local','flutter/android/key.properties','release/key.p12','server/private.sqlite3','nested/.jwt_secret'):
            with self.subTest(p=p):self.assertTrue(module.unsafe_path(p))
    def test_public_template_and_test_source_allowed(self):
        for p in ('server/.env.example','.env.production','server/src/defaults/pet_config.json','flutter/test/media_test.dart','frontend/public/defaults/cat-avatar.jpg'):
            with self.subTest(p=p):self.assertFalse(module.unsafe_path(p))
if __name__=='__main__':unittest.main()
