"""Loopback-only Gemini Interactions API bridge. Python 3.10+, standard library.

Production mode never substitutes a procedural generator for an AI response.
Invalid model mazes are rejected; at most two calls are made per button press.
"""
from __future__ import annotations
import argparse
from collections import deque
from datetime import datetime, timezone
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
CELL_SYMBOLS = "SEKDTR"
REQUIRED_COUNTS = {"S": 1, "E": 1}
COUNT_RULES = {"key_door": "K = D >= 1", "T": "unrestricted", "R": "unrestricted"}


def count_errors(counts):
    errors = []
    for symbol, expected in REQUIRED_COUNTS.items():
        if counts[symbol] != expected:
            errors.append(f"{symbol}는 정확히 {expected}개 필요합니다. (현재 {counts[symbol]}개)")
    if counts["K"] < 1 or counts["D"] < 1:
        errors.append(f"K와 D는 각각 최소 1개 필요합니다. (현재 K {counts['K']}개, D {counts['D']}개)")
    if counts["K"] != counts["D"]:
        errors.append(f"K와 D의 개수는 같아야 합니다. (현재 K {counts['K']}개, D {counts['D']}개)")
    return errors


class GenerationError(Exception):
    pass


def connectivity_report(rows):
    """Physical connectivity only: doors open, traps treated as floor."""
    positions = {c: (x, y) for y, row in enumerate(rows)
                 for x, c in enumerate(row) if c in "SE"}
    start, end = positions["S"], positions["E"]
    def neighbors(point):
        x, y = point
        for dx, dy in ((0,-1),(0,1),(-1,0),(1,0)):
            nx, ny = x+dx, y+dy
            if 0 <= nx < SIZE and 0 <= ny < SIZE and rows[ny][nx] != "#":
                yield nx, ny
    def flood(initial):
        reached = {initial}
        queue = deque([initial])
        while queue:
            for point in neighbors(queue.popleft()):
                if point not in reached:
                    reached.add(point)
                    queue.append(point)
        return reached
    start_area = flood(start)
    exit_area = flood(end)
    connected = end in start_area
    nearest = None
    if not connected:
        a,b = min(((a,b) for a in start_area for b in exit_area),
                  key=lambda pair: (abs(pair[0][0]-pair[1][0])+abs(pair[0][1]-pair[1][1]), pair))
        nearest = {"start_component_cell": list(a), "exit_component_cell": list(b),
                   "manhattan_distance": abs(a[0]-b[0])+abs(a[1]-b[1])}
    return {"coordinates": "zero-based [x,y]", "start": list(start), "exit": list(end),
            "exit_open_neighbors": [list(p) for p in neighbors(end)],
            "exit_reachable_doors_open": connected,
            "start_component_size": len(start_area), "exit_component_size": len(exit_area),
            "nearest_component_cells": nearest}


def inspect_maze(rows):
    """Return (errors, metrics). Do not trust schema or model self-evaluation."""
    errors = []
    if not isinstance(rows, list) or len(rows) != SIZE:
        return ["미로는 정확히 21행이어야 합니다."], {}
    if any(not isinstance(row, str) or len(row) != SIZE for row in rows):
        return ["모든 행은 정확히 21글자여야 합니다."], {}
    if set("".join(rows)) - set("#.SEKDTR"):
        errors.append("허용하지 않은 미로 문자가 있습니다.")
    counts = {symbol: sum(row.count(symbol) for row in rows) for symbol in CELL_SYMBOLS}
    errors.extend(count_errors(counts))
    if any(c != "#" for c in rows[0] + rows[-1]) or any(r[0] != "#" or r[-1] != "#" for r in rows):
        errors.append("미로 바깥 경계는 모두 벽이어야 합니다.")
    if errors:
        return errors, {}
    positions = {c:(x,y) for y,r in enumerate(rows) for x,c in enumerate(r) if c in "SEKD"}
    start, end = positions["S"], positions["E"]
    connectivity = connectivity_report(rows)
    if not connectivity["exit_reachable_doors_open"]:
        if not connectivity["exit_open_neighbors"]:
            return ["출구 E의 상하좌우가 모두 벽입니다. 출구로 이동 가능한 경로가 없습니다."], {}
        return ["출구 E가 시작점 S와 분리된 통로에 있습니다. 벽 연결을 수정해야 합니다."], {}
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
    key_required = not bool(route(allow_key=False))
    if not key_required:
        errors.append("열쇠 없이도 탈출할 수 있습니다. 문 우회를 막아야 합니다.")
    if not route():
        errors.append("통로는 연결되어 있지만 열쇠·잠긴 문·복귀 규칙을 지키며 탈출하는 경로가 없습니다.")
        return errors, {}
    safe_path = route(safe=True)
    if not safe_path:
        errors.append("탈출은 가능하지만 T와 R을 모두 피하는 안전 경로가 없습니다.")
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
               "key_required":key_required}
    return errors, metrics


def diagnostic_report(rows, errors, metrics, attempt):
    """Classify the failed stage without changing the acceptance rules."""
    strings = [row for row in rows if isinstance(row, str)] if isinstance(rows, list) else []
    counts = {symbol: sum(row.count(symbol) for row in strings) for symbol in CELL_SYMBOLS}
    shape_ok = (isinstance(rows, list) and len(rows) == SIZE
                and len(strings) == SIZE and all(len(row) == SIZE for row in strings))
    checks = []
    if not shape_ok:
        checks.append("shape")
    if set("".join(strings)) - set("#.SEKDTR"):
        checks.append("characters")
    if count_errors(counts):
        checks.append("cell_counts")
    if shape_ok and (any(c != "#" for c in strings[0] + strings[-1])
                     or any(row[0] != "#" or row[-1] != "#" for row in strings)):
        checks.append("border")
    if not checks and errors:
        checks.append("path_rules")
    connectivity = None
    if shape_ok and not (set("".join(strings)) - set("#.SEKDTR")) and counts["S"] == counts["E"] == 1:
        connectivity = connectivity_report(rows)
    return {"attempt": attempt, "valid": not bool(errors),
            "failed_checks": checks, "errors": list(errors),
            "actual_counts": counts, "required_counts": dict(REQUIRED_COUNTS),
            "count_rules": dict(COUNT_RULES),
            "row_count": len(rows) if isinstance(rows, list) else None,
            "row_lengths": [len(row) if isinstance(row, str) else None for row in rows]
                           if isinstance(rows, list) else [],
            "rows": rows, "metrics": metrics, "connectivity": connectivity}


def retry_feedback(report):
    feedback = list(report["errors"])
    feedback.append("Failed validation stages: " + ", ".join(report["failed_checks"]))
    if "shape" in report["failed_checks"]:
        feedback.append(f"Return exactly {SIZE} rows of {SIZE} characters each. "
                        f"Previous row count: {report['row_count']}; lengths: {report['row_lengths']}.")
    if "characters" in report["failed_checks"]:
        feedback.append("Use only the ASCII characters # . S E K D T R. No spaces or Unicode symbols.")
    if "cell_counts" in report["failed_checks"]:
        for symbol, expected in REQUIRED_COUNTS.items():
            actual = report["actual_counts"][symbol]
            if actual != expected:
                feedback.append(f"Count error for {symbol}: actual={actual}, required={expected}. "
                                "Count this symbol across ALL rows before returning the maze.")
        counts = report["actual_counts"]
        if counts["K"] != counts["D"] or min(counts["K"], counts["D"]) < 1:
            feedback.append(f"Key/door count error: K={counts['K']}, D={counts['D']}. "
                            "Choose any positive count N and place exactly N keys and N doors. "
                            "T and R have no count restriction, including zero.")
    if "border" in report["failed_checks"]:
        feedback.append("Replace every outer-border cell with #; place all special cells inside it.")
    if "path_rules" in report["failed_checks"]:
        connectivity = report.get("connectivity")
        if connectivity and not connectivity["exit_reachable_doors_open"]:
            feedback.append("PHYSICAL DISCONNECTION: Even with every door open, S cannot reach E. "
                            f"Coordinates are zero-based [x,y]. S={connectivity['start']}; E={connectivity['exit']}. "
                            f"E has walkable neighbors {connectivity['exit_open_neighbors']}. "
                            f"Nearest cells in the two disconnected components: {connectivity['nearest_component_cells']}. "
                            "Join the start and exit components with an orthogonal corridor. "
                            "E must have a walkable entrance; place a locked door on the final entrance "
                            "so the new corridor does not allow escape without a key. "
                            "Correct the actual disconnected layout, not just symbol counts.")
        feedback.append("Check walkability with the persistent key and R teleport rules. "
                        "K must be reachable before D; D must block every exit route. "
                        "Add a connected loop before D to give two safe escape routes, "
                        "and keep T/R on optional branches. Do not bypass D to add the loop.")
    # Include the previous layout so the stateless call can correct the actual failure.
    # Only a bounded ASCII maze is sent back, never arbitrary provider text.
    rows = report["rows"]
    if (isinstance(rows, list) and len(rows) <= 30
            and all(isinstance(row, str) and len(row) <= 60
                    and not set(row) - set("#.SEKDTR") for row in rows)):
        feedback.append("Previous rejected layout (correct it or redesign it):\n" + "\n".join(rows))
    return feedback


class DiagnosticRecorder:
    """Keep the latest generation only; no API keys, headers, or full API response."""
    def __init__(self, directory):
        self.directory = Path(directory)
        self.document = {}

    def begin(self, model):
        self.document = {"started_at_utc": datetime.now(timezone.utc).isoformat(),
                         "model": model, "outcome": "generating", "attempts": []}
        self._save()

    def record(self, report):
        self.document["attempts"].append(report)
        stage = ",".join(report["failed_checks"]) or "passed"
        counts = " ".join(f"{s}={n}" for s, n in report["actual_counts"].items())
        print(f"[maze] attempt={report['attempt']}/{MAX_ATTEMPTS} stage={stage} {counts}", flush=True)
        self._save()

    def finish(self, outcome):
        self.document["outcome"] = outcome
        self._save()

    def _save(self):
        try:
            self.directory.mkdir(parents=True, exist_ok=True)
            temporary = self.directory / "last_generation.json.tmp"
            temporary.write_text(json.dumps(self.document, ensure_ascii=False, indent=2), encoding="utf-8")
            temporary.replace(self.directory / "last_generation.json")
        except (OSError, TypeError, ValueError):
            # A write permission problem must not prevent playing a valid maze.
            print("[maze] Could not save diagnostics; check the diagnostics directory.", flush=True)


def request_payload(model, feedback=None):
    instructions = """You design playable ASCII maze layouts for a Godot game.
Return exactly 21 rows, each exactly 21 ASCII characters. Allowed # . S E K D T R.
The outer border must be all #. Exactly one S and one E.
Choose any positive number N of keys K and use the SAME number N of doors D.
T and R may occur any number of times, including zero. They have no required count.
Walls block movement. K gives a persistent key, D requires that key.
T adds five to the move score; R immediately teleports the player to S and keeps the key.
There must be at least two genuinely distinct S-to-E routes that can be played
after collecting K and that avoid all T and R. Add loops on the main escape routes,
not only isolated side-branch loops. Avoid a perfect-tree maze.
Every escape route must cross at least one D: put E behind a locked entrance.
At least one K must be reachable without crossing D. Put traps on optional branches.
Keep a safe solution under 300 movement steps. Generate a new layout, not code.
Before returning, recount S=1 E=1 and K=D>=1 over the entire grid.
One collected key opens every door permanently; keys are not consumed and doors are not paired.
Create alternative routes before the exit's locked entrance. Count row widths after every placement.
Design and trace a continuous orthogonal S-to-K-to-D-to-E route FIRST, then add branches and loops.
Never put E in a wall pocket. With doors treated as floor, S and E must share a connected component.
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
    def __init__(self, model=MODEL_DEFAULT, provider=None, source="gemini", diagnostics=None):
        self.model,self.provider,self.source = model,provider or gemini_rows,source
        self.diagnostics = diagnostics
        self.lock = threading.Lock()
    def generate(self):
        feedback = None
        if self.diagnostics:
            self.diagnostics.begin(self.model)
        for attempt in range(1,MAX_ATTEMPTS+1):
            try:
                rows = self.provider(self.model,feedback)
            except Exception:
                if self.diagnostics:
                    self.diagnostics.finish("provider_error")
                raise
            errors,metrics = inspect_maze(rows)
            report = diagnostic_report(rows,errors,metrics,attempt)
            if self.diagnostics:
                self.diagnostics.record(report)
            if not errors:
                if self.diagnostics:
                    self.diagnostics.finish("success")
                return {"success":True,"rows":rows,"metrics":metrics,
                        "source":self.source,"model":self.model,"attempts":attempt}
            feedback = retry_feedback(report)
        if self.diagnostics:
            self.diagnostics.finish("validation_failed")
        return {"success":False,"errors":errors,"attempts":MAX_ATTEMPTS,
                "diagnostics":{"failed_checks":report["failed_checks"],
                               "actual_counts":report["actual_counts"],
                               "required_counts":report["required_counts"],
                               "count_rules":report["count_rules"]}}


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
    parser.add_argument("--diagnostics-dir", type=Path,
                        default=Path(__file__).resolve().parent / "diagnostics",
                        help="Directory for last_generation.json (latest request only)")
    args = parser.parse_args()
    model = os.environ.get("GEMINI_MAZE_MODEL",MODEL_DEFAULT)
    diagnostics = DiagnosticRecorder(args.diagnostics_dir)
    if args.mock:
        fixture = Path(__file__).resolve().parent.parent/"tests/valid_maze.txt"
        rows = fixture.read_text(encoding="utf-8").splitlines()
        service = Service(model="fixture-no-api",provider=lambda *_:rows,source="test_fixture",diagnostics=diagnostics)
    else:
        service = Service(model,diagnostics=diagnostics)
    server = ThreadingHTTPServer(("127.0.0.1",args.port),handler_for(service))
    print(f"Maze server http://127.0.0.1:{args.port} | source={service.source} | model={service.model}",flush=True)
    print(f"Maze diagnostics: {args.diagnostics_dir / 'last_generation.json'}", flush=True)
    if not args.mock and not os.environ.get("GEMINI_API_KEY"):
        print("GEMINI_API_KEY is not set. Generation will fail until configured; restart after setting it.",flush=True)
    try:server.serve_forever()
    except KeyboardInterrupt:pass
    finally:server.server_close()


if __name__=="__main__":
    main()
