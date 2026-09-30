extends Node

const API_ENDPOINT := "http://127.0.0.1:8765/generate"
var _http: HTTPRequest
var _busy: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.timeout = 110.0
	_http.body_size_limit = 1048576


func generate_maze() -> Dictionary:
	if _busy:
		return {"success": false, "errors": ["이미 AI 미로를 생성하고 있습니다."]}
	_busy = true
	var headers := PackedStringArray(["Content-Type: application/json"])
	var error: Error = _http.request(
		API_ENDPOINT, headers, HTTPClient.METHOD_POST,
		JSON.stringify({"width": 21, "height": 21})
	)
	if error != OK:
		_busy = false
		return {"success": false, "errors": ["AI 서버 요청을 시작할 수 없습니다."]}
	var response: Array = await _http.request_completed
	_busy = false
	var result: int = int(response[0])
	var status: int = int(response[1])
	if result != HTTPRequest.RESULT_SUCCESS:
		return {"success": false, "errors": ["AI 서버 연결 실패 또는 시간 초과입니다. Python 서버 실행을 확인하세요."]}
	var body: PackedByteArray = response[3]
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		return {"success": false, "errors": ["AI 서버가 올바른 JSON 응답을 반환하지 않았습니다."]}
	var data: Dictionary = parsed
	if status != 200 or not data.get("success", false):
		return {"success": false, "errors": data.get("errors", ["AI 미로 생성에 실패했습니다."])}
	if not data.get("rows") is Array or not data.get("metrics") is Dictionary:
		return {"success": false, "errors": ["AI 서버 응답에 미로 또는 검증 정보가 없습니다."]}
	var rows: Array = data["rows"]
	if rows.size() != 21:
		return {"success": false, "errors": ["AI 미로는 21행이어야 합니다."]}
	for row in rows:
		if not row is String or row.length() != 21:
			return {"success": false, "errors": ["AI 미로 행의 길이가 올바르지 않습니다."]}
	var metrics: Dictionary = data["metrics"]
	if not metrics.get("multiple_routes", false) or not metrics.get("key_required", false):
		return {"success": false, "errors": ["복수 경로 또는 열쇠 조건을 충족하지 못했습니다."]}
	return data
