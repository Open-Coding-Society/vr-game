extends Node
## Talks to the team's Flask backend (Open-Coding-Society/vr-backend, api/training_api.py):
##
##   POST /api/authenticate     {uid, password}  -> JWT (cookie jwt_python_flask)
##   POST /api/sessions/start   {module, device} -> {session_id, ...}
##   POST /api/sessions/complete {session_id?, module, attempts, duration_s, score, device}
##   GET  /api/learners/<uid>/progress -> totals, one line per mission, recent sessions
##   GET  /api/vr/assignments   -> {server_time, assignments: [...]}, the signed-in learner's own
##
## Godot's HTTPRequest doesn't keep cookies, so the JWT is read out of the
## login response's Set-Cookie header and sent back as `Authorization: Bearer`,
## which the backend also accepts.
##
## Every request goes through `transport`, a Callable that tests can replace
## with a fake server. It takes (method, url, headers, body) and returns
## {code, headers, body}; code 0 means the server couldn't be reached.

## The server no longer takes this login (401 on a signed request).
signal refused(token: String)

## e.g. "http://127.0.0.1:8587" on the laptop. The Quest reaches the laptop's
## backend at the same address after `adb reverse tcp:8587 tcp:8587`.
var base_url := ""
## The signed-in account's JWT, empty when signed out.
var token := ""
var transport: Callable = _http_transport


## Signs in and keeps the token. Returns "" on success, or why it failed.
func sign_in(uid: String, password: String) -> String:
	var reply: Dictionary = await _send(HTTPClient.METHOD_POST, "/api/authenticate", {"uid": uid, "password": password}, false)
	if reply.code == 401 and not _is_web_page(reply):
		return "Wrong user ID or password. Try again."
	if reply.code != 200:
		return _why(reply, "Sign-in failed")
	token = _jwt_from(reply.headers)
	if token != "":
		return ""
	return _why(reply, "Sign-in failed") if _is_web_page(reply) else "Sign-in worked but the server sent no login cookie"


## Starts a session for the signed-in learner. Returns the server's session
## ({session_id, ...}), or {"error": why}.
func start_session(module: String, device: String) -> Dictionary:
	return _result(await _send(HTTPClient.METHOD_POST, "/api/sessions/start", {"module": module, "device": device}))


## Saves a result. With a session_id from start_session() a repeat is safe: the
## server returns the saved result. Returns the session, or {"error": why}.
func complete_session(result: Dictionary) -> Dictionary:
	return _result(await _send(HTTPClient.METHOD_POST, "/api/sessions/complete", result))


## A learner's progress report. Learners get their own; Teachers and Admins anyone's.
func get_progress(uid: String) -> Dictionary:
	return _result(await _send(HTTPClient.METHOD_GET, "/api/learners/%s/progress" % uid.uri_encode(), {}))


## What teachers assigned to the signed-in learner (GET /api/vr/assignments):
## {server_time, assignments: [...]}, or {"error": why, "code"} (404 from a server
## that doesn't have this yet).
##
## The server's own 404 for a route it doesn't have is a web page, as a school
## Wi-Fi's answer is. Over https nobody else can answer in the server's name, so
## there the page is the server's. Over http (a laptop's own backend) there's no
## telling, and it counts as no answer.
func get_assignments() -> Dictionary:
	var reply: Dictionary = await _send(HTTPClient.METHOD_GET, "/api/vr/assignments", {})
	var out := _result(reply)
	if reply.code == 404 and base_url.to_lower().begins_with("https://"):
		out.code = 404
	return out


## Who is signed in (GET /api/id): {uid, name, role, ...}, or {"error": why, "code"}.
func who_am_i() -> Dictionary:
	return _result(await _send(HTTPClient.METHOD_GET, "/api/id", {}))


## The signed-in learner's saved game (GET /api/vr/profile, Phase 16):
## {learner_id, schema_version, data, updated_at}, or {"error", "code"} (404
## when there's none yet).
func get_profile() -> Dictionary:
	return _result(await _send(HTTPClient.METHOD_GET, "/api/vr/profile", {}))


## Saves the game (PUT /api/vr/profile). `seen` is the updated_at of the copy
## the game last had ("" for none): a newer save from another device then comes
## back as {"error", "code": 409, "newer": <that save>} instead of being overwritten.
func put_profile(schema_version: int, data: Dictionary, seen := "") -> Dictionary:
	var body := {"schema_version": schema_version, "data": data}
	if seen != "":
		body.updated_at = seen
	var reply: Dictionary = await _send(HTTPClient.METHOD_PUT, "/api/vr/profile", body)
	var out := _result(reply)
	if reply.code == 409 and typeof(reply.body) == TYPE_DICTIONARY:
		out.newer = reply.body
	return out


func _send(method: int, path: String, body: Dictionary, signed := true) -> Dictionary:
	var headers := PackedStringArray(["Accept: application/json"])
	var payload := ""
	if method != HTTPClient.METHOD_GET:
		headers.append("Content-Type: application/json")
		payload = JSON.stringify(body)
	var with := token if signed else ""
	if with != "":
		headers.append("Authorization: Bearer " + with)
	var reply: Dictionary = await transport.call(method, base_url.trim_suffix("/") + path, headers, payload)
	if reply.code == 401 and with != "" and not _is_web_page(reply):
		refused.emit(with)
	return reply


## True when something other than the API answered: a web page, such as school
## Wi-Fi's sign-in page. The API always answers in JSON, whatever it says, so
## this says nothing about the login, the score or the saved game. (A failing
## server's 5xx page is a failing server either way.)
static func _is_web_page(reply: Dictionary) -> bool:
	return reply.code > 0 and reply.code < 500 and typeof(reply.body) != TYPE_DICTIONARY


## The API's answer, or {"error": why, "code"}. Code 0 is no answer from it.
func _result(reply: Dictionary) -> Dictionary:
	if reply.code in [200, 201] and typeof(reply.body) == TYPE_DICTIONARY:
		return reply.body
	return {"error": _why(reply, "Request failed"), "code": 0 if _is_web_page(reply) else reply.code}


func _why(reply: Dictionary, what: String) -> String:
	if reply.code == 0:
		print("No answer from %s" % base_url)  # for whoever set it up
		return "Can't reach the OCS VR server. Check your internet connection."
	if _is_web_page(reply):
		return "A web page answered, not the server. This Wi-Fi may need you to sign in to it first"
	var message = reply.body.get("message") if typeof(reply.body) == TYPE_DICTIONARY else null
	# What a student reads never has a code in it. This line is for us.
	print("%s: HTTP %d %s" % [what, reply.code, str(message) if message else ""])
	if reply.code >= 500:
		return "The OCS VR server had a problem. Try again in a few minutes."
	if reply.code == 429:
		return "The OCS VR server is busy. Try again in a minute."
	if message:
		return str(message).rstrip(".! ") + "."
	return "The OCS VR server said no. Try again later."


## The JWT from a Set-Cookie header (any cookie whose name starts with "jwt").
static func _jwt_from(headers: PackedStringArray) -> String:
	for header in headers:
		if not header.to_lower().begins_with("set-cookie:"):
			continue
		var cookie := header.substr(header.find(":") + 1).strip_edges().get_slice(";", 0)
		var name := cookie.get_slice("=", 0)
		if name.begins_with("jwt"):
			return cookie.substr(name.length() + 1)
	return ""


## The real transport: one HTTPRequest per call, freed afterwards.
func _http_transport(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 10.0
	# The server never redirects these, and the login must not follow one elsewhere.
	http.max_redirects = 0
	add_child(http)
	var error := http.request(url, headers, method, body)
	if error != OK:
		http.queue_free()
		return {"code": 0, "headers": PackedStringArray(), "body": null}
	var done: Array = await http.request_completed
	http.queue_free()
	var result: int = done[0]
	if result != HTTPRequest.RESULT_SUCCESS:
		return {"code": 0, "headers": PackedStringArray(), "body": null}
	return {"code": done[1], "headers": done[2], "body": JSON.parse_string(done[3].get_string_from_utf8())}
