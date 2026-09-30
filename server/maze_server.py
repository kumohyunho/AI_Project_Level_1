"""Loopback-only Gemini Interactions API bridge. Python 3.10+, standard library.

Production mode never substitutes a procedural generator for an AI response.
Invalid model mazes are rejected; at most two calls are made per button press.
"""
from __future__ import annotations
import argparse
from collections import deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import socket
import threading
import urllib.error
import urllib.request

SIZE = 21
MAX_ATTEMPTS = 2
MODEL_DEFAULT = "gemini-3.5-flash-lite"
ENDPOINT = "https://generativelanguage.googleapis.com/v1beta/interactions"


class GenerationError(Exception):
    pass


def inspect_maze(rows):
    """Return (errors, metrics). Do not trust schema or model self-evaluation."""
    errors = []
    if not isinstance(rows, list) or len(rows) != SIZE:
        return ["미로는 정확히 21행이어야 합니다."], {}
    if any(not isinstance(row, str) or len(row) != SIZE for row in rows):
        return ["모든 행은 정확히 21글자여야 합니다."], {}
    if set("".join(rows)) - set("#.SEKDTR"):
        errors.append("허용하지 않은 미로 문자가 있습니다.")
    for symbol, count in {"S":1, "E":1, "K":1, "D":1, "T":3, "R":2}.items():
        if sum(row.count(symbol) for row in rows) != count:
            errors.append(f"{symbol}는 정확히 {count}개 필요합니다.")
    if any(c != "#" for c in rows[0] + rows[-1]) or any(r[0] != "#" or r[-1] != "#" for r in rows):
        errors.append("미로 바깥 경계는 모두 벽이어야 합니다.")
    if errors:
        return errors, {}
    positions = {c:(x,y) for y,r in enumerate(rows) for x,c in enumerate(r) if c in "SEKD"}
    start, end = positions["S"], positions["E"]
    def route(allow_key=True, safe=False, blocked=None, ignore_rules=False):
        initial = (*start, False)
        q = deque([initial]); parent = {initial: None}
        while q:
            state = q.popleft(); x, y, key = state
            if (x,y) == end:
                path = []
                while state is not None:
                    path.append(state[:2]); state = parent[state]
                return path[::-1]
            for dx,dy in [(0,-1),(0,1),(-1,0),(1,0)]:
                nx,ny = x+dx,y+dy
                if not (0 <= nx < SIZE and 0 <= ny < SIZE): continue
                if blocked == frozenset([(x,y),(nx,ny)]): continue
                cell = rows[ny][nx]
                if cell == "#" or (safe and cell in "TR"): continue
                nk = key or (allow_key and cell == "K")
                if not ignore_rules and cell == "D" and not nk: continue
                destination = start if cell == "R" and not ignore_rules else (nx,ny)
                nxt = (*destination, nk)
                if nxt in parent: continue
                parent[nxt] = state; q.append(nxt)
        return []
    if route(allow_key=False):
        errors.append("열쇠 없이도 탈출할 수 있습니다. 문 우회를 막아야 합니다.")
    safe_path = route(safe=True)
    if not safe_path:
        errors.append("열쇠 획득 후 함정을 피하며 탈출하는 경로가 없습니다.")
        return errors, {}
    if len(safe_path)-1 > 300:
        errors.append("기본 안전 경로가 너무 길어 자동 탐색 시간 여유가 부족합니다.")
    alternate = []
    for a,b in zip(safe_path, safe_path[1:]):
        alternative = route(safe=True, blocked=frozenset([a,b]))
        if alternative:
            alternate = alternative
            break
    if not alternate:
        errors.append("열쇠 규칙을 지키는 안전 탈출 경로가 하나뿐입니다.")
    # Also require alternatives in the physical S->E layout, not only a key detour.
    geometry = route(safe=True, ignore_rules=True)
    geometry_multiple = any(route(safe=True, ignore_rules=True, blocked=frozenset([a,b]))
                            for a,b in zip(geometry,geometry[1:]))
    if not geometry_multiple:
        errors.append("S에서 E까지의 미로 통로에 실제 우회 경로가 없습니다.")
    metrics = {"safe_route_steps":len(safe_path)-1,
               "alternate_route_steps":len(alternate)-1 if alternate else None,
               "multiple_routes":bool(alternate and geometry_multiple),
               "key_required":True}
    return errors, metrics


def request_payload(model, feedback=None):
    instructions = """You design playable ASCII maze layouts for a Godot game.
Return exactly 21 rows, each exactly 21 ASCII characters. Allowed # . S E K D T R.
The outer border must be all #. Exactly one S, E, K, D; exactly three T and two R.
Walls block movement. K gives a persistent key, D requires that key.
T adds five to the move score; R immediately teleports the player to S and keeps the key.
There must be at least two genuinely distinct S-to-E routes that can be played
after collecting K and that avoid all T and R. Add loops on the main escape routes,
not only isolated side-branch loops. Avoid a perfect-tree maze.
All escape routes must pass D: E can be in an exit chamber with D as its only entrance.
K must be reachable without crossing D. Put traps on optional branches.
Keep a safe solution under 300 movement steps. Generate a new layout, not code.
Use only the requested JSON object, with a rows array. Do not claim you checked it."""
    prompt = "Generate a new maze now."
    if feedback:
        prompt += " The previous maze was rejected. Fix these constraints:\n" + "\n".join(feedback)
    return {
        "model":model, "system_instruction":instructions, "input":prompt,
        "store":False,
        "generation_config":{"max_output_tokens":3000},
        "response_format":{"type":"text", "mime_type":"application/json",
          "schema":{"type":"object", "properties":{"rows":{"type":"array",
             "items":{"type":"string", "description":"Exactly 21 ASCII maze characters"},
             "minItems":21,"maxItems":21}}, "required":["rows"],"additionalProperties":False}},
    }


def parse_response(data):
    if not isinstance(data,dict) or data.get("status") != "completed":
        raise GenerationError("AI 응답이 완성되지 않았습니다. 다시 요청해 주세요.")
    texts = []
    steps = data.get("steps", [])
    if not isinstance(steps, list):
        raise GenerationError("Gemini 응답의 steps 형식이 올바르지 않습니다.")
    for item in steps:
        if not isinstance(item, dict) or item.get("type") != "model_output":
            continue
        content = item.get("content", [])
        if not isinstance(content, list):
            raise GenerationError("Gemini 응답의 content 형식이 올바르지 않습니다.")
        for part in content:
            if not isinstance(part, dict):
                continue
            if part.get("type") == "text":
                text = part.get("text", "")
                if not isinstance(text, str):
                    raise GenerationError("Gemini 응답 텍스트가 올바르지 않습니다.")
                texts.append(text)
    try:
        obj = json.loads("".join(texts))
    except (ValueError,TypeError):
        raise GenerationError("AI가 올바른 JSON 미로를 반환하지 않았습니다.") from None
    if not isinstance(obj,dict) or set(obj) != {"rows"}:
        raise GenerationError("AI 응답의 rows 항목이 올바르지 않습니다.")
    return obj["rows"]


def gemini_rows(model, feedback=None):
    key = os.environ.get("GEMINI_API_KEY","").strip()
    if not key:
        raise GenerationError("서버에서 GEMINI_API_KEY 환경변수를 설정해야 합니다.")
    request = urllib.request.Request(ENDPOINT,
        data=json.dumps(request_payload(model,feedback)).encode(), method="POST",
        headers={"x-goog-api-key":key,"Content-Type":"application/json"})
    try:
        with urllib.request.urlopen(request,timeout=45) as response:
            raw = response.read(1024*1024+1)
            if len(raw)>1024*1024:
                raise GenerationError("AI 응답 크기가 제한을 초과했습니다.")
            data = json.loads(raw)
    except urllib.error.HTTPError as exc:
        messages = {401:"Gemini API 키 인증에 실패했습니다.",
                    403:"Gemini API 키 또는 프로젝트의 모델 사용 권한을 확인하세요.",
                    429:"Gemini 요청 한도 초과입니다. 분당 또는 하루 한도를 확인하고 기다린 뒤 다시 요청하세요.",
                    400:"Gemini API 키, 모델 이름 또는 API 요청 형식을 확인하세요.",
                    404:"Gemini 모델을 찾을 수 없습니다. GEMINI_MAZE_MODEL 이름과 사용 가능 여부를 확인하세요."}
        raise GenerationError(messages.get(exc.code,f"Gemini API 오류: HTTP {exc.code}")) from None
    except (urllib.error.URLError,TimeoutError,socket.timeout):
        raise GenerationError("Gemini API 연결에 실패했거나 시간이 초과됐습니다.") from None
    except (ValueError,UnicodeError):
        raise GenerationError("Gemini API 응답을 해석할 수 없습니다.") from None
    return parse_response(data)


class Service:
    def __init__(self, model=MODEL_DEFAULT, provider=None, source="gemini"):
        self.model,self.provider,self.source = model,provider or gemini_rows,source
        self.lock = threading.Lock()
    def generate(self):
        feedback = None
        for attempt in range(1,MAX_ATTEMPTS+1):
            rows = self.provider(self.model,feedback)
            feedback,metrics = inspect_maze(rows)
            if not feedback:
                return {"success":True,"rows":rows,"metrics":metrics,
                        "source":self.source,"model":self.model,"attempts":attempt}
        return {"success":False,"errors":feedback,"attempts":MAX_ATTEMPTS}


def handler_for(service):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass  # Never log keys, prompts or provider responses.
        def send_json(self,status,obj):
            body = json.dumps(obj,ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type","application/json; charset=utf-8")
            self.send_header("Content-Length",str(len(body)))
            self.end_headers()
            try:self.wfile.write(body)
            except (BrokenPipeError,ConnectionResetError):pass
        def do_GET(self):
            if self.path != "/health":
                self.send_json(404,{"success":False,"errors":["잘못된 경로입니다."]});return
            self.send_json(200,{"success":True,"source":service.source,"model":service.model,
                "key_configured":bool(os.environ.get("GEMINI_API_KEY")) or service.source=="test_fixture"})
        def do_POST(self):
            if self.path != "/generate":
                self.send_json(404,{"success":False,"errors":["잘못된 경로입니다."]});return
            if self.headers.get("Origin"):
                self.send_json(403,{"success":False,"errors":["브라우저 요청은 지원하지 않습니다."]});return
            try:
                size = int(self.headers.get("Content-Length","0"))
                if not 0 < size <= 4096:raise ValueError
                body = json.loads(self.rfile.read(size))
                if not isinstance(body,dict) or body.get("width")!=21 or body.get("height")!=21:raise ValueError
            except (ValueError,UnicodeError):
                self.send_json(400,{"success":False,"errors":["21 x 21 생성 요청이 필요합니다."]});return
            if not service.lock.acquire(blocking=False):
                self.send_json(409,{"success":False,"errors":["이미 미로를 생성하고 있습니다."]});return
            try:
                result = service.generate()
                self.send_json(200 if result["success"] else 422,result)
            except GenerationError as exc:
                self.send_json(502,{"success":False,"errors":[str(exc)]})
            except Exception:
                self.send_json(500,{"success":False,"errors":["서버 내부 오류로 생성에 실패했습니다."]})
            finally:
                service.lock.release()
    return Handler


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port",type=int,default=8765)
    parser.add_argument("--mock",action="store_true",help="Explicit fixture mode; never calls Gemini")
    args = parser.parse_args()
    model = os.environ.get("GEMINI_MAZE_MODEL",MODEL_DEFAULT)
    if args.mock:
        fixture = Path(__file__).resolve().parent.parent/"tests/valid_maze.txt"
        rows = fixture.read_text(encoding="utf-8").splitlines()
        service = Service(model="fixture-no-api",provider=lambda *_:rows,source="test_fixture")
    else:
        service = Service(model)
    server = ThreadingHTTPServer(("127.0.0.1",args.port),handler_for(service))
    print(f"Maze server http://127.0.0.1:{args.port} | source={service.source} | model={service.model}",flush=True)
    if not args.mock and not os.environ.get("GEMINI_API_KEY"):
        print("GEMINI_API_KEY is not set. Generation will fail until configured; restart after setting it.",flush=True)
    try:server.serve_forever()
    except KeyboardInterrupt:pass
    finally:server.server_close()


if __name__=="__main__":
    main()
