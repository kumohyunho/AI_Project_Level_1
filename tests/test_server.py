import json
import io
import os
from pathlib import Path
import sys
import threading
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
