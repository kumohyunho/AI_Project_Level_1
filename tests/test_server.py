import json
import io
import os
from pathlib import Path
import sys
import threading
import tempfile
import unittest
import urllib.request
import urllib.error
from http.server import ThreadingHTTPServer
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'server'))
import maze_server as m

ROWS = Path(__file__).with_name('valid_maze.txt').read_text().splitlines()


def corridor(loop=False):
    grid = [['#'] * 21 for _ in range(21)]
    for x in range(1, 20):
        grid[1][x] = '.'
    for x, cell in {1:'S', 4:'K', 17:'D', 19:'E'}.items():
        grid[1][x] = cell
    for x, cell in {5:'T', 7:'T', 9:'T', 11:'R', 13:'R'}.items():
        grid[2][x] = cell
    if loop:
        for x in range(6, 9):
            grid[3][x] = '.'
        grid[2][6] = grid[2][8] = '.'
    return [''.join(row) for row in grid]


class ValidationTests(unittest.TestCase):
    def test_valid_fixture(self):
        errors, metrics = m.inspect_maze(ROWS)
        self.assertEqual(errors, [])
        self.assertTrue(metrics['multiple_routes'])
        self.assertTrue(metrics['key_required'])

    def test_single_path_rejected(self):
        errors, _ = m.inspect_maze(corridor())
        self.assertTrue(any('하나뿐' in e for e in errors))

    def test_loop_accepted(self):
        self.assertEqual(m.inspect_maze(corridor(True))[0], [])

    def test_door_bypass_rejected(self):
        rows = corridor(True)
        grid = [list(r) for r in rows]
        for x in range(16, 19):
            grid[2][x] = '.'
        errors, _ = m.inspect_maze([''.join(r) for r in grid])
        self.assertTrue(any('열쇠 없이' in e for e in errors))

    def test_unreachable_key_rejected(self):
        rows = [r.replace('K', '.') for r in corridor(True)]
        rows[19] = '#K' + '#' * 19
        errors, _ = m.inspect_maze(rows)
        self.assertTrue(any('경로가 없습니다' in e for e in errors))

    def test_shape_symbols_counts_border(self):
        for rows in [ROWS[:-1], [ROWS[0][:-1]] + ROWS[1:],
                     [ROWS[0].replace('#', 'X', 1)] + ROWS[1:],
                     [r.replace('K', '.') for r in ROWS],
                     ['.' + ROWS[0][1:]] + ROWS[1:]]:
            with self.subTest(rows=rows[0]):
                self.assertTrue(m.inspect_maze(rows)[0])

    def test_retry_then_success(self):
        feedbacks = []
        def provider(model, feedback):
            feedbacks.append(feedback)
            return corridor() if len(feedbacks) == 1 else ROWS
        result = m.Service(provider=provider).generate()
        self.assertTrue(result['success'])
        self.assertEqual(result['attempts'], 2)
        self.assertIsNone(feedbacks[0])
        self.assertTrue(feedbacks[1])

    def test_invalid_never_returned_as_success(self):
        calls = []
        def provider(*args):
            calls.append(args)
            return corridor()
        result = m.Service(provider=provider).generate()
        self.assertFalse(result['success'])
        self.assertNotIn('rows', result)
        self.assertEqual(len(calls), 2)

    def test_provider_failure_does_not_retry(self):
        calls = []
        def provider(*args):
            calls.append(args)
            raise m.GenerationError('quota')
        with self.assertRaises(m.GenerationError):
            m.Service(provider=provider).generate()
        self.assertEqual(len(calls), 1)

    def test_response_parsing(self):
        result = {'status':'completed', 'steps':[{'type':'model_output', 'content':[
            {'type':'text', 'text':json.dumps({'rows':ROWS})}]}]}
        self.assertEqual(m.parse_response(result), ROWS)
        for bad in [{'status':'incomplete'},
                    {'status':'completed', 'steps':[]},
                    {'status':'completed', 'steps':[{'type':'model_output', 'content':[{'type':'refusal'}]}]}]:
            with self.assertRaises(m.GenerationError):
                m.parse_response(bad)

    def test_missing_api_key(self):
        with patch.dict(os.environ, {'GEMINI_API_KEY':''}):
            with self.assertRaises(m.GenerationError):
                m.gemini_rows('model')

    def test_gemini_http_request_and_response(self):
        response = {'status':'completed', 'steps':[
            {'type':'thought', 'signature':'ignored'},
            {'type':'model_output', 'content':[
                {'type':'text', 'text':json.dumps({'rows':ROWS})}]}]}
        with patch.dict(os.environ, {'GEMINI_API_KEY':'test-only-key'}):
            with patch.object(m.urllib.request, 'urlopen', return_value=io.BytesIO(json.dumps(response).encode())) as call:
                self.assertEqual(m.gemini_rows(m.MODEL_DEFAULT), ROWS)
        request = call.call_args.args[0]
        self.assertEqual(request.full_url, 'https://generativelanguage.googleapis.com/v1beta/interactions')
        self.assertEqual(request.get_header('X-goog-api-key'), 'test-only-key')
        payload = json.loads(request.data)
        self.assertEqual(payload['model'], 'gemini-3.5-flash-lite')
        self.assertEqual(payload['response_format']['mime_type'], 'application/json')
        self.assertFalse(payload['store'])
        self.assertNotIn('test-only-key', request.full_url)
        self.assertNotIn('test-only-key', request.data.decode())

    def test_quota_error_is_sanitized(self):
        error = urllib.error.HTTPError('test', 429, 'secret provider details', {}, None)
        with patch.dict(os.environ, {'GEMINI_API_KEY':'test-only-key'}):
            with patch.object(m.urllib.request, 'urlopen', side_effect=error):
                with self.assertRaises(m.GenerationError) as context:
                    m.gemini_rows(m.MODEL_DEFAULT)
        self.assertIn('한도', str(context.exception))
        self.assertNotIn('secret', str(context.exception))

    def test_malformed_step_content(self):
        for content in [None, 'bad', [{'type':'text', 'text':9}]]:
            with self.assertRaises(m.GenerationError):
                m.parse_response({'status':'completed', 'steps':[{'type':'model_output', 'content':content}]})


class DiagnosticsTests(unittest.TestCase):
    def test_exit_surrounded_by_walls_has_specific_error_and_feedback(self):
        rows = corridor(True)
        grid = [list(row) for row in rows]
        grid[1][18] = '#'
        rows = [''.join(row) for row in grid]
        errors, metrics = m.inspect_maze(rows)
        self.assertTrue(any('상하좌우가 모두 벽' in e for e in errors))
        report = m.diagnostic_report(rows, errors, metrics, 1)
        self.assertEqual(report['connectivity']['exit_open_neighbors'], [])
        self.assertEqual(report['connectivity']['exit_component_size'], 1)
        self.assertIn('PHYSICAL DISCONNECTION', '\n'.join(m.retry_feedback(report)))

    def test_disconnected_exit_corridor_is_distinct_from_isolation(self):
        grid = [list(row) for row in corridor(True)]
        grid[1][16] = '#'
        rows = [''.join(row) for row in grid]
        errors, metrics = m.inspect_maze(rows)
        self.assertTrue(any('분리된 통로' in e for e in errors))
        report = m.diagnostic_report(rows, errors, metrics, 1)
        self.assertFalse(report['connectivity']['exit_reachable_doors_open'])
        self.assertEqual(report['connectivity']['exit_component_size'], 3)
        self.assertEqual(report['connectivity']['nearest_component_cells']['manhattan_distance'], 2)

    def test_key_rule_failure_is_not_reported_as_trap_failure(self):
        rows = [row.replace('K', '.') for row in corridor(True)]
        rows[19] = '#K' + '#' * 19
        errors, _ = m.inspect_maze(rows)
        self.assertTrue(any('열쇠·잠긴 문·복귀' in e for e in errors))
        self.assertFalse(any('T와 R' in e for e in errors))

    def test_required_trap_route_is_reported_separately(self):
        grid = [list(row) for row in corridor(True)]
        grid[1][15] = 'T'
        errors, _ = m.inspect_maze([''.join(row) for row in grid])
        self.assertTrue(any('T와 R을 모두 피하는' in e for e in errors))

    def test_key_door_equal_positive_counts_and_unrestricted_traps(self):
        for n in (1, 2, 5):
            for t, r in ((0, 0), (1, 1), (7, 4)):
                with self.subTest(n=n, t=t, r=r):
                    self.assertEqual(m.count_errors(dict(S=1,E=1,K=n,D=n,T=t,R=r)), [])
        for k,d in ((0,0),(1,0),(0,1),(1,2),(3,1)):
            self.assertTrue(m.count_errors(dict(S=1,E=1,K=k,D=d,T=0,R=0)))

    def test_no_traps_still_passes_full_path_validation(self):
        rows = [row.replace('T', '.').replace('R', '.') for row in ROWS]
        self.assertEqual(m.inspect_maze(rows)[0], [])
        report = m.diagnostic_report(rows, [], m.inspect_maze(rows)[1], 1)
        self.assertEqual(report['failed_checks'], [])
        self.assertEqual(report['count_rules']['key_door'], 'K = D >= 1')

    def test_two_keys_and_two_doors_can_pass_full_validation(self):
        grid = [list(row) for row in corridor(True)]
        grid[1][3] = 'K'
        grid[1][18] = 'D'
        self.assertEqual(m.inspect_maze([''.join(row) for row in grid])[0], [])

    def test_one_trap_of_each_type_is_allowed(self):
        grid = [list(row) for row in corridor(True)]
        grid[2][7] = grid[2][9] = grid[2][13] = '.'
        self.assertEqual(m.inspect_maze([''.join(row) for row in grid])[0], [])

    def test_prompt_matches_flexible_count_rules(self):
        prompt = m.request_payload(m.MODEL_DEFAULT)['system_instruction']
        self.assertIn('SAME number', prompt)
        self.assertIn('including zero', prompt)
        self.assertNotIn('exactly three T', prompt)
        self.assertNotIn('K=1 D=1', prompt)

    def test_missing_and_duplicate_door_have_correct_counts(self):
        for count in (0, 2):
            rows = [row.replace('D', '.') for row in ROWS]
            grid = [list(row) for row in rows]
            dots = [(x,y) for y,row in enumerate(grid) for x,c in enumerate(row) if c == '.']
            for x,y in dots[:count]:
                grid[y][x] = 'D'
            rows = [''.join(row) for row in grid]
            errors, metrics = m.inspect_maze(rows)
            report = m.diagnostic_report(rows, errors, metrics, 1)
            self.assertIn('cell_counts', report['failed_checks'])
            self.assertEqual(report['actual_counts']['D'], count)
            feedback = '\n'.join(m.retry_feedback(report))
            self.assertIn(f'Key/door count error: K=1, D={count}', feedback)
            self.assertIn('\n'.join(rows), feedback)
            self.assertTrue(any(f'D {count}개' in e for e in errors))

    def test_shape_and_border_are_separate(self):
        for rows, stage in [(ROWS[:-1], 'shape'),
                            (['.' + ROWS[0][1:]] + ROWS[1:], 'border')]:
            errors, metrics = m.inspect_maze(rows)
            report = m.diagnostic_report(rows, errors, metrics, 1)
            self.assertIn(stage, report['failed_checks'])

    def test_path_feedback_preserves_door_rule(self):
        errors, metrics = m.inspect_maze(corridor())
        report = m.diagnostic_report(corridor(), errors, metrics, 1)
        self.assertEqual(report['failed_checks'], ['path_rules'])
        self.assertIn('Do not bypass D', '\n'.join(m.retry_feedback(report)))

    def test_records_both_attempts_then_resets_next_request(self):
        with tempfile.TemporaryDirectory() as directory:
            recorder = m.DiagnosticRecorder(directory)
            feedbacks = []
            missing = [row.replace('D', '.') for row in ROWS]
            def provider(model, feedback):
                feedbacks.append(feedback)
                return missing if len(feedbacks) == 1 else ROWS
            service = m.Service(provider=provider, diagnostics=recorder)
            with patch.dict(os.environ, {'GEMINI_API_KEY':'never-save-this-key'}):
                self.assertTrue(service.generate()['success'])
            path = Path(directory) / 'last_generation.json'
            raw = path.read_text(encoding='utf-8')
            data = json.loads(raw)
            self.assertEqual(data['outcome'], 'success')
            self.assertEqual(len(data['attempts']), 2)
            self.assertEqual(data['attempts'][0]['actual_counts']['D'], 0)
            self.assertEqual(data['attempts'][0]['rows'], missing)
            self.assertTrue(data['attempts'][1]['valid'])
            self.assertNotIn('never-save-this-key', raw)
            self.assertFalse((Path(directory) / 'last_generation.json.tmp').exists())
            service.provider = lambda *_: ROWS
            self.assertTrue(service.generate()['success'])
            self.assertEqual(len(json.loads(path.read_text())['attempts']), 1)

    def test_failed_response_includes_counts_without_playable_rows(self):
        rows = [r.replace('D', '.') for r in ROWS]
        with tempfile.TemporaryDirectory() as directory:
            service = m.Service(provider=lambda *_: rows, diagnostics=m.DiagnosticRecorder(directory))
            result = service.generate()
            self.assertFalse(result['success'])
            self.assertNotIn('rows', result)
            self.assertEqual(result['diagnostics']['actual_counts']['D'], 0)
            data = json.loads((Path(directory) / 'last_generation.json').read_text())
            self.assertEqual(data['outcome'], 'validation_failed')
            self.assertEqual(len(data['attempts']), 2)

    def test_write_failure_does_not_block_valid_generation(self):
        recorder = m.DiagnosticRecorder('unused')
        with patch.object(Path, 'mkdir', side_effect=OSError('read-only')):
            self.assertTrue(m.Service(provider=lambda *_: ROWS, diagnostics=recorder).generate()['success'])

    def test_provider_error_recorded_without_retry_or_response_details(self):
        with tempfile.TemporaryDirectory() as directory:
            def provider(*_):
                raise m.GenerationError('secret provider response')
            with self.assertRaises(m.GenerationError):
                m.Service(provider=provider, diagnostics=m.DiagnosticRecorder(directory)).generate()
            raw = (Path(directory) / 'last_generation.json').read_text()
            data = json.loads(raw)
            self.assertEqual(data['outcome'], 'provider_error')
            self.assertEqual(data['attempts'], [])
            self.assertNotIn('secret', raw)

    def test_unexpected_row_types_are_classified_without_crash(self):
        for rows in [None, [None] * 21, ['#' * 21] * 20 + [9]]:
            errors, metrics = m.inspect_maze(rows)
            report = m.diagnostic_report(rows, errors, metrics, 1)
            self.assertIn('shape', report['failed_checks'])
            self.assertTrue(m.retry_feedback(report))


class HTTPTests(unittest.TestCase):
    def setUp(self):
        self.service = m.Service(provider=lambda *_: ROWS, source='test_fixture')
        self.server = ThreadingHTTPServer(('127.0.0.1', 0), m.handler_for(self.service))
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.url = 'http://127.0.0.1:%s' % self.server.server_port

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()

    def request(self, body=None, path='/generate', headers=None):
        req = urllib.request.Request(self.url + path,
            data=json.dumps(body).encode() if body is not None else None,
            headers=headers or {})
        try:
            response = urllib.request.urlopen(req, timeout=3)
        except urllib.error.HTTPError as exc:
            response = exc
        with response:
            return response.code, json.load(response)

    def test_success_and_health(self):
        status, obj = self.request({'width':21, 'height':21})
        self.assertEqual(status, 200)
        self.assertTrue(obj['success'])
        self.assertEqual(obj['source'], 'test_fixture')
        self.assertEqual(self.request(path='/health')[0], 200)

    def test_bad_input_origin_and_busy(self):
        self.assertEqual(self.request({'width':10, 'height':10})[0], 400)
        self.assertEqual(self.request({'width':21, 'height':21}, headers={'Origin':'https://example.com'})[0], 403)
        self.service.lock.acquire()
        try:
            self.assertEqual(self.request({'width':21, 'height':21})[0], 409)
        finally:
            self.service.lock.release()

    def test_invalid_and_provider_errors_unlock(self):
        self.service.provider = lambda *_: corridor()
        self.assertEqual(self.request({'width':21, 'height':21})[0], 422)
        def fail(*_):
            raise m.GenerationError('API failure')
        self.service.provider = fail
        self.assertEqual(self.request({'width':21, 'height':21})[0], 502)
        self.assertFalse(self.service.lock.locked())
        self.service.provider = lambda *_: ROWS
        self.assertEqual(self.request({'width':21, 'height':21})[0], 200)


if __name__ == '__main__':
    unittest.main()
