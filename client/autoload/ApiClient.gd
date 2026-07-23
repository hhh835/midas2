extends Node

## 从现有 Midas ApiClient 裁剪出的本地中期接口。

const DEFAULT_BASE_URL := "http://127.0.0.1:3000"
const REQUEST_TIMEOUT_SECONDS := 120.0
const CLIENT_ID := "midas2-godot"

var base_url := DEFAULT_BASE_URL


func _ready() -> void:
	var configured := OS.get_environment("MIDAS_API_BASE_URL").strip_edges()
	if not configured.is_empty():
		base_url = configured.trim_suffix("/")


func get_health() -> Dictionary:
	return await _request_json(HTTPClient.METHOD_GET, "/health")


func open_chat_session() -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/chat/session/open",
		{"clientId": CLIENT_ID}
	)


func reset_chat_session() -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/chat/session/reset",
		{"clientId": CLIENT_ID}
	)


func send_chat_message(session_id: String, message: String) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/chat/send",
		{"sessionId": session_id, "message": message}
	)


func get_current_weather(location: String) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/skills/weather.current/invoke",
		{
			"source": {"type": "text", "value": location},
			"lang": "zh",
			"unit": "m",
		}
	)


func _request_json(method: HTTPClient.Method, path: String, body: Dictionary = {}) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = REQUEST_TIMEOUT_SECONDS
	add_child(request)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var start_error := request.request(base_url + path, headers, method, payload)
	if start_error != OK:
		request.queue_free()
		return _error("REQUEST_START_FAILED", "无法连接本地服务。")

	var result: Array = await request.request_completed
	request.queue_free()
	if result.size() < 4:
		return _error("INVALID_RESPONSE", "本地服务返回异常。")

	var request_result := int(result[0])
	var status_code := int(result[1])
	var response_body: PackedByteArray = result[3]
	if request_result != HTTPRequest.RESULT_SUCCESS:
		return _error("NETWORK_ERROR", "本地服务连接失败或响应超时。")

	var parsed = JSON.parse_string(response_body.get_string_from_utf8())
	if status_code < 200 or status_code >= 300:
		if parsed is Dictionary:
			var error_value = parsed.get("error", {})
			if error_value is Dictionary:
				return _error(
					str(error_value.get("code", "REQUEST_FAILED")),
					str(error_value.get("message", "请求失败。"))
				)
		return _error("REQUEST_FAILED", "请求失败，HTTP %d。" % status_code)
	if not (parsed is Dictionary):
		return _error("INVALID_RESPONSE", "本地服务返回了无法识别的内容。")
	return {"ok": true, "data": parsed}


func _error(code: String, message: String) -> Dictionary:
	return {"ok": false, "error": {"code": code, "message": message}}
