import importlib.util
import pathlib
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT=pathlib.Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("qa_runner",ROOT/"scripts/test-full.py")
qa=importlib.util.module_from_spec(spec);sys.modules[spec.name]=qa;spec.loader.exec_module(qa)

class FullRunnerTest(unittest.TestCase):
    def test_profiles_expand_and_release_blocks_missing_devices(self):
        with tempfile.TemporaryDirectory() as d:
            out=pathlib.Path(d)
            quick=qa.plan("quick",set(qa.SCOPES),out)
            full=qa.plan("full",set(qa.SCOPES),out)
            release=qa.plan("release",set(qa.SCOPES),out)
            self.assertLess(len(quick),len(full))
            self.assertLess(len(full),len(release))
            self.assertTrue(all(s.blocked for s in release if s.id in ("arm64-device","icloud-device","android-ui")))
            self.assertTrue(any(s.id=="docker-two-web" for s in release))
            self.assertEqual([s.id for s in qa.plan("quick",{"flutter"},out)],["flutter-analyze","flutter-onboarding"])
    def test_production_backend_and_strict_provider_plan(self):
        with tempfile.TemporaryDirectory() as d:
            out=pathlib.Path(d)
            steps=qa.plan("acceptance",set(qa.SCOPES),out,
                          backend_image="heypet:local",linux_image="flutter:local",
                          s3_module=out/"s3",minio_binary=out/"minio",minio_sha256="a"*64,
                          prepare_runtime=True)
            ids={s.id:s for s in steps}
            self.assertIn("backend-all-linux",ids)
            self.assertIn("--network",ids["backend-all-linux"].command)
            self.assertIn("none",ids["backend-all-linux"].command)
            self.assertIn("qa-runtime",ids)
            self.assertIn("minio-real-auth",ids)
            missing=qa.plan("acceptance",{"integration"},out)
            self.assertTrue(next(s for s in missing if s.id=="minio-real-auth").blocked)
    def test_physical_upgrade_requires_explicit_device_apks_and_fixture(self):
        with tempfile.TemporaryDirectory() as temp:
            out=pathlib.Path(temp)
            self.assertEqual(qa.plan("acceptance",{"physical"},out),[])
            blocked=qa.plan("acceptance",{"physical"},out,physical_serial="authorized-phone")
            self.assertTrue(blocked[0].blocked)
            ready=qa.plan("acceptance",{"physical"},out,physical_serial="authorized-phone",
                          apk=out/"new.apk",physical_previous_apk=out/"old.apk",
                          physical_fixture_name="QATEST",physical_fixture_weight="45.2")
            self.assertEqual([s.id for s in ready],["arm64-upgrade"])
            self.assertIn("--previous-apk",ready[0].command)
            self.assertNotIn("clear",ready[0].command)
    def test_dev_navigation_is_explicit_and_non_installing(self):
        with tempfile.TemporaryDirectory() as temp:
            out=pathlib.Path(temp)
            self.assertNotIn("dev",qa.DEFAULT_SCOPES)
            self.assertFalse(any(s.scope=="dev" for s in qa.plan("quick",set(qa.DEFAULT_SCOPES),out)))
            for opts in ({},{"dev_serial":"fixture-device"},{"dev_serial":"fixture-device","dev_empty":True,"dev_fixture_name":"QATEST"}):
                blocked=qa.plan("quick",{"dev"},out,**opts)
                self.assertEqual(len(blocked),1)
                self.assertTrue(blocked[0].blocked)
            ready=qa.plan("quick",{"dev"},out,dev_serial="fixture-device",dev_empty=True)
            self.assertEqual([s.id for s in ready],["dev-navigation"])
            self.assertIn("--empty",ready[0].command)
            self.assertNotIn("--apk",ready[0].command)
            self.assertNotIn("install",ready[0].command)
            populated=qa.plan("quick",{"dev"},out,dev_serial="fixture-device",dev_fixture_name="QATEST")
            self.assertIn("QATEST",populated[0].command)
            self.assertIn("--fixture-name",populated[0].command)
    def test_dev_flags_require_explicit_scope(self):
        import subprocess
        with tempfile.TemporaryDirectory() as temp:
            out=pathlib.Path(temp)/"not-created"
            result=subprocess.run([sys.executable,str(ROOT/"scripts/test-full.py"),"--profile","quick","--dev-serial","fixture-device","--dev-empty","--output",str(out),"--plan"],capture_output=True)
            self.assertNotEqual(result.returncode,0)
            self.assertFalse(out.exists())

    def test_failure_taxonomy_is_exact(self):
        log="\n".join(f"{file}: {name} [E]" for file,name in qa.LINK_TESTS)+"\nerrno = 1314"
        self.assertTrue(qa.windows_link_only(log))
        self.assertFalse(qa.windows_link_only(log.replace("1314","13")))
        self.assertFalse(qa.windows_link_only(log+"\nother test [E]"))
        self.assertFalse(qa.windows_link_only(log.replace(qa.LINK_TESTS[0][1],"unrelated failure")))
    def test_no_false_green(self):
        self.assertFalse(qa.is_gate_pass([],"full"))
        for status in ("platform-limited","failed","blocked"):
            self.assertFalse(qa.is_gate_pass([{"status":status}],"full"))
        self.assertTrue(qa.is_gate_pass([{"status":"passed"},{"status":"platform-limited-covered"}],"full"))
    def test_missing_tool_is_blocked(self):
        with patch.object(qa,"resolve_tool",return_value=None):
            s=qa.step("missing","repo","test","does-not-exist",[])
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(qa.run_step(s,pathlib.Path(d))["status"],"blocked")
    def test_process_result_and_log(self):
        with tempfile.TemporaryDirectory() as d:
            p=pathlib.Path(d)
            s=qa.step("test-exit","repo","test",sys.executable,["-c","print('qa failure');raise SystemExit(7)"])
            result=qa.run_step(s,p)
            self.assertEqual(result["status"],"failed");self.assertEqual(result["exit_code"],7)
            self.assertIn("qa failure",(p/result["log"]).read_text())
    def test_plan_no_output_directory(self):
        import subprocess
        with tempfile.TemporaryDirectory() as d:
            p=pathlib.Path(d)/"not-created"
            result=subprocess.run([sys.executable,str(ROOT/"scripts/test-full.py"),"--profile","quick","--scope","repo","--output",str(p),"--plan"],capture_output=True)
            self.assertEqual(result.returncode,0,result.stderr)
            self.assertFalse(p.exists())

if __name__=="__main__":unittest.main()
