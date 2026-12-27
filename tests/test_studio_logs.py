"""SavedVariables extraction is data-only and filters out unrelated item logs."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('studio_logs', ROOT / 'tools/collect-studio-logs.py')
collector = importlib.util.module_from_spec(spec)
spec.loader.exec_module(collector)


class CollectorTests(unittest.TestCase):
    def test_only_studio_logs_are_extracted_without_executing_lua(self):
        def log(game):
            return json.dumps({'type': 'run.start', 'data': {'gameId': game}}, ensure_ascii=False) + '\n' + json.dumps({'type': 'error', 'data': {'message': '中文 "quote" \\path'}}, ensure_ascii=False) + '\n'
        expected = log('blender_studio')
        source = 'error("MUST NEVER EXECUTE")\n' + '\n'.join('["IG_PERF_LOG_V1"] = ' + json.dumps(log(game), ensure_ascii=False) for game in ['other_game', 'blender_studio'])
        self.assertEqual(list(collector.extract_logs(source)), [expected])
        self.assertEqual(collector.decode_lua_string('"a\\010b\\\nc"'), 'a\nb\nc')
        self.assertEqual(collector.decode_lua_string('"\\228\\184\\173"'), '中')

    def test_unchanged_or_repeated_logs_do_not_duplicate_artifacts(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory); path = base / 'saved.lua'; output = base / 'logs'
            log = json.dumps({'type': 'run.start', 'data': {'gameId': 'blender_studio'}}) + '\n'
            path.write_text('["IG_PERF_LOG_V1"] = ' + json.dumps(log), encoding='utf-8')
            stamps = {}
            self.assertEqual(collector.collect([path], output, stamps), 1)
            self.assertEqual(collector.collect([path], output, stamps), 0)
            self.assertEqual(collector.collect([path], output, {}), 0)
            self.assertEqual(len(list(output.glob('*.ndjson'))), 1)


if __name__ == '__main__':
    unittest.main(verbosity=2)
