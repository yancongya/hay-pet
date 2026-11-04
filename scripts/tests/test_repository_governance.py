"""Detect broken canonical entries without invoking deployment or user data."""
import json
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class RepositoryGovernanceTest(unittest.TestCase):
    def test_every_root_script_is_catalogued(self):
        catalog = (ROOT / 'scripts/README.md').read_text()
        for path in (ROOT / 'scripts').iterdir():
            if path.is_file() and path.suffix in {'.sh', '.ps1', '.bat', '.mjs', '.py'}:
                with self.subTest(script=path.name):
                    self.assertIn(path.name, catalog)

    def test_current_doc_index_links_exist(self):
        entries = ['README.md', 'AGENTS.md', 'CLAUDE.md',
                   'docs/README.md', 'docs/PLAN.md', 'frontend/README.md',
                   'flutter/README.md', 'scripts/README.md', 'skills/README.md',
                   'skills/haypet-dev/SKILL.md', 'skills/haypet-check/SKILL.md',
                   'docs/development-standards.md', 'docs/deployment.md',
                   'docs/repository-governance.md', '.planning/PROJECT.md', '.planning/ROADMAP.md',
                   '.planning/REQUIREMENTS.md', '.planning/STATE.md',
                   '.planning/FLUTTER_CONSTRAINTS.md', '.planning/research/README.md',
                   'docs/flutter/features/settings.md', 'docs/flutter/features/insights.md']
        entries.extend(str(path.relative_to(ROOT))
                       for path in (ROOT / '.planning/archive').rglob('README.md'))
        for relative in entries:
            document = ROOT / relative
            for target in re.findall(r'\]\(([^)]+)\)', document.read_text()):
                if '://' in target or target.startswith('#'):
                    continue
                with self.subTest(document=relative, target=target):
                    self.assertTrue((document.parent / target.split('#')[0]).exists())

    def test_archived_plans_are_indexed_without_parallel_active_copies(self):
        for batch in ['2026-11-02-legacy-plans', '2026-11-03-planning-baseline',
                      '2026-11-04-gsd-retirement']:
            archive = ROOT / '.planning/archive' / batch
            index = (archive / 'README.md').read_text()
            linked = {(archive / target.split('#')[0]).resolve()
                      for target in re.findall(r'\]\(([^)]+)\)', index)
                      if '://' not in target}
            for document in archive.rglob('*'):
                if document.is_file() and document.name != 'README.md':
                    with self.subTest(document=document):
                        self.assertIn(document.resolve(), linked)
            for original in re.findall(r'^\| `([^`]+)` \|', index, re.MULTILINE):
                # These documents retain current contracts or ownership entries.
                if original not in {'.planning/PROJECT.md', '.planning/REQUIREMENTS.md',
                                    'docs/flutter/features/settings.md',
                                    '.planning/STATE.md', '.planning/ROADMAP.md'}:
                    with self.subTest(original=original):
                        self.assertFalse((ROOT / original).exists())

    def test_retired_planning_entries_redirect_to_one_plan(self):
        plan = (ROOT / 'docs/PLAN.md').resolve()
        self.assertTrue(plan.is_file())
        for name in ['STATE.md', 'ROADMAP.md']:
            document = ROOT / '.planning' / name
            source = document.read_text()
            linked = {(document.parent / target.split('#')[0]).resolve()
                      for target in re.findall(r'\]\(([^)]+)\)', source)
                      if '://' not in target}
            with self.subTest(document=name):
                self.assertEqual(linked, {
                    plan,
                    (ROOT / '.planning/archive/2026-11-04-gsd-retirement' / name).resolve(),
                })
                self.assertNotRegex(source, r'(?m)^\s*- \[[ xX]\]')

    def test_gsd_automatic_execution_config_is_archived_only(self):
        self.assertFalse((ROOT / '.planning/config.json').exists())
        archived = ROOT / '.planning/archive/2026-11-04-gsd-retirement/config.json'
        self.assertIsInstance(json.loads(archived.read_text()), dict)

    def test_original_requirement_ids_remain_traceable(self):
        archive = ROOT / '.planning/archive/2026-11-03-planning-baseline/REQUIREMENTS.md'
        ids = set(re.findall(r'REQ-\d{3}', archive.read_text()))
        self.assertEqual(ids, {f'REQ-{number:03}' for number in range(1, 64)})
        current = (ROOT / '.planning/REQUIREMENTS.md').read_text()
        self.assertIn(str(archive.relative_to(ROOT / '.planning')), current)

    def test_docker_local_copy_sources_and_entry_exist(self):
        source = (ROOT / 'Dockerfile').read_text()
        for line in source.splitlines():
            if line.startswith('COPY ') and not line.startswith('COPY --from='):
                for path in line.split()[1:-1]:
                    self.assertTrue((ROOT / path).exists(), f'Docker COPY source missing: {path}')
        command = next(line[4:] for line in source.splitlines() if line.startswith('CMD '))
        self.assertEqual(json.loads(command)[1], 'src.main:app')
        self.assertNotIn('alembic upgrade', source)

    def test_smoke_owns_ports_and_does_not_reuse_stale_services(self):
        source = (ROOT / 'scripts/smoke-sync-e2e.sh').read_text()
        self.assertNotIn('Reusing existing server', source)
        self.assertIn('--strictPort', source)
        self.assertIn('listener.bind', source)

    def test_bash_entrypoints_parse(self):
        for path in (ROOT / 'scripts').glob('*.sh'):
            with self.subTest(script=path.name):
                result = subprocess.run(['bash', '-n', str(path)],
                                        capture_output=True, text=True, timeout=10)
                self.assertEqual(result.returncode, 0, result.stderr)

    def test_web_plugin_cache_refresh_preserves_source_and_other_cache_files(self):
        source = (ROOT / 'scripts/smoke-sync-e2e.sh').read_text()
        function = re.search(r'^invalidate_flutter_web_entrypoints\(\) \{.*?^\}',
                             source, re.MULTILINE | re.DOTALL).group(0)
        with tempfile.TemporaryDirectory(prefix='haypet-entrypoint-') as temporary:
            root = Path(temporary) / 'workspace with spaces'
            cache = root / 'flutter/.dart_tool/flutter_build/build-hash'
            cache.mkdir(parents=True)
            stamp = cache / 'web_entrypoint.stamp'
            stamp.write_text('stale plugin metadata')
            keep = cache / 'main.dart'
            keep.write_text('generated source remains')
            result = subprocess.run(['bash', '-eu', '-c',
                                     function + '\ninvalidate_flutter_web_entrypoints'],
                                    env={'ROOT_DIR': str(root), 'PATH': '/usr/bin:/bin'},
                                    capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse(stamp.exists())
            self.assertEqual(keep.read_text(), 'generated source remains')


if __name__ == '__main__':
    unittest.main()
