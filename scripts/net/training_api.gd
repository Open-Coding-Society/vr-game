extends Node
## Talks to two servers. OCS itself (ocs_url) for signing in, and for the results of
## the levels that belong to an OCS lesson:
##
##   POST /api/authenticate     {uid, password}  -> the login token (cookie jwt_python_flask)
##   POST /api/activities/sessions  {provider, lesson_id, activity_id, client_id, device} -> {session_id, ...}
##   POST /api/activities/sessions/<session_id>/complete {score, duration_s, mistakes, hints, played_at}
##
## and the team's Flask backend (base_url, Open-Coding-Society/vr-backend) for the rest:
##
##   GET  /api/id               -> {uid, name, role, uid_taken}: who that login is there
##   POST /api/sessions/start   {module, device} -> {session_id, ...}
##   POST /api/sessions/complete {session_id?, module, attempts, duration_s, score, device}
##   GET  /api/learners/<uid>/progress -> totals, one line per mission, recent sessions
##   GET  /api/vr/assignments   -> {server_time, assignments: [...]}, the signed-in learner's own
##
## The password goes to OCS and nowhere else. Godot's HTTPRequest doesn't keep
## cookies, so the token is read out of the login response's Set-Cookie header. It
## goes back to OCS as `Authorization: Bearer <token>`, and to vr-backend as
## `Authorization: OCS <token>`; vr-backend asks OCS whose it is. A login from before that (kind VR) still goes as `Bearer`, until the server
## no longer takes it.
##
## Every request goes through `transport`, a Callable that tests can replace
## with a fake server. It takes (method, url, headers, body) and returns
## {code, headers, body}; code 0 means the server couldn't be reached, and then
## `offline` is true when this device has no internet at all.

## Whose login a token is: a normal OCS account's, or one that was made for OCS VR
## (the only kind before Dec 2026).
const OCS := "ocs"
const VR := "vr"
## The only places a password and a login may go to over the internet.
const OCS_SERVER := "https://flask.opencodingsociety.com"
const VR_SERVER := "https://vr-backend.opencodingsociety.com"

## The server no longer takes this login (401 on a signed request).
signal refused(token: String)
## The server knows this login by another uid than `person`.
signal changed_person(token: String)

## e.g. "http://127.0.0.1:8587" on the laptop. The Quest reaches the laptop's
## backend at the same address after `adb reverse tcp:8587 tcp:8587`.
var base_url := ""
## Where OCS accounts sign in (OCS's own Flask server).
var ocs_url := ""
## The signed-in account's token, empty when signed out, and its kind.
var token := ""
var kind := OCS
## The uid all of this belongs to, said with every request: the server does nothing
## when the login is somebody else's by now (staff can link it to another account).
var person := ""
var transport: Callable = _http_transport


## Signs in to OCS and keeps the token. Returns "" on success, or why it failed.
func sign_in(uid: String, password: String) -> String:
	var headers := PackedStringArray(["Accept: application/json", "Content-Type: application/json"])
	var reply: Dictionary = await _ask(HTTPClient.METHOD_POST, ocs_url, OCS_SERVER, "/api/authenticate", headers, JSON.stringify({"uid": uid, "password": password}))
	if reply.code == 401 and not _is_web_page(reply):
		return "Wrong user ID or password. Use the ones you use on the OCS website."
	if reply.code == 403 and not _is_web_page(reply):
		return not_allowed(_why(reply, "OCS"))
	if reply.code != 200 or _is_web_page(reply):
		return _why(reply, "OCS")
	token = _jwt_from(reply.headers)
	kind = OCS
	return "" if token != "" else "OCS sent something the game can't read. Try again in a few minutes."


## A server's reason why an account can't sign in, and what they can do about it.
static func not_allowed(why: String) -> String:
	return why + ("" if why.to_lower().contains("teacher") else " Ask your teacher.") + " You can still play locally."


## Starts a session for the signed-in learner. Returns the server's session
## ({session_id, ...}), or {"error": why}.
func start_session(module: String, device: String) -> Dictionary:
	return _result(await _send(HTTPClient.METHOD_POST, "/api/sessions/start", {"module": module, "device": device}))


## Saves a result. With a session_id from start_session() a repeat is safe: the
## server returns the saved result. Returns the session, or {"error": why}.
func complete_session(result: Dictionary) -> Dictionary:
	return _result(await _send(HTTPClient.METHOD_POST, "/api/sessions/complete", result))


## Starts a try at a level of an OCS lesson, on OCS. The same client_id again gives
## the same session, so a repeat is safe. Returns {session_id, ...}, or {"error", "code"}.
func start_activity(result: Dictionary) -> Dictionary:
	var body := {"provider": "vr"}
	for field in ["lesson_id", "activity_id", "client_id", "device"]:
		body[field] = result[field]
	var session := await _send_to_ocs("/api/activities/sessions", body)
	var id = session.get("session_id")
	if not session.has("error") and not ((id is int or id is float) and id >= 1):
		return {"error": "OCS sent something the game can't read.", "code": 0}
	return session


## Saves how that try went. A repeat is safe: OCS returns the saved result.
func complete_activity(result: Dictionary) -> Dictionary:
	var body := {}
	for field in ["score", "duration_s", "mistakes", "hints", "played_at"]:
		body[field] = result[field]
	return await _send_to_ocs("/api/activities/sessions/%d/complete" % result.session_id, body)


## A signed request to OCS. Its 401 doesn't sign the player out: vr-backend asks OCS
## about the same login, so it says so too when the login is really over.
func _send_to_ocs(path: String, body: Dictionary) -> Dictionary:
	if kind != OCS or token == "":
		return {"error": "This login isn't an OCS account's.", "code": 401}  # it never leaves for OCS
	var headers := PackedStringArray(["Accept: application/json", "Content-Type: application/json", "Authorization: Bearer " + token])
	var reply := await _ask(HTTPClient.METHOD_POST, ocs_url, OCS_SERVER, path, headers, JSON.stringify(body))
	var out := _result(reply, "OCS")
	if reply.code == 404:
		out.code = 404  # also as a web page: that's how OCS says it doesn't have this address
	return out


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
## The uid is the learner's own on vr-backend, which can differ from the OCS one.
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


## A signed request to vr-backend.
func _send(method: int, path: String, body: Dictionary) -> Dictionary:
	var headers := PackedStringArray(["Accept: application/json"])
	var payload := ""
	if method != HTTPClient.METHOD_GET:
		headers.append("Content-Type: application/json")
		payload = JSON.stringify(body)
	var with := token
	if with != "":
		headers.append("Authorization: %s %s" % ["Bearer" if kind == VR else "OCS", with])
	if with != "" and kind == OCS and person != "" and path != "/api/id":
		headers.append("X-VR-Person: " + person.uri_encode())
	var reply: Dictionary = await _ask(method, base_url, VR_SERVER, path, headers, payload)
	if reply.code == 409 and typeof(reply.body) == TYPE_DICTIONARY and reply.body.get("changed_person") is bool:
		changed_person.emit(with)
		# Nothing was read or saved, so it's the server not being ready yet.
		return {"code": 503, "headers": PackedStringArray(), "body": {"message": "OCS VR is looking up your account. Try again in a minute."}}
	if reply.code == 401 and with != "" and not _is_web_page(reply):
		refused.emit(with)
	return reply


## A password goes to OCS and a login to vr-backend, whatever the settings say, or
## to a server on this computer (for testing). `home` is that one address.
func _ask(method: int, server: String, home: String, path: String, headers: PackedStringArray, payload: String) -> Dictionary:
	if not is_trusted(server, home):
		print("%s isn't %s or this computer, so nothing is sent there" % [server, home])
		return {"code": 0, "headers": PackedStringArray(), "body": null}
	return await transport.call(method, server.trim_suffix("/") + path, headers, payload)


static func is_trusted(server: String, home: String) -> bool:
	return server.trim_suffix("/") == home or RegEx.create_from_string("\\Ahttp://(127\\.0\\.0\\.1|localhost)(:[0-9]+)?/?\\z").search(server) != null


## True when something other than the API answered: a web page, such as school
## Wi-Fi's sign-in page. The API always answers in JSON, whatever it says, so
## this says nothing about the login, the score or the saved game. (A failing
## server's 5xx page is a failing server either way.)
static func _is_web_page(reply: Dictionary) -> bool:
	return reply.code > 0 and reply.code < 500 and typeof(reply.body) != TYPE_DICTIONARY


## The API's answer, or {"error": why, "code"}. Code 0 is no answer from it.
func _result(reply: Dictionary, who := "The OCS VR server") -> Dictionary:
	if reply.code in [200, 201] and typeof(reply.body) == TYPE_DICTIONARY:
		return reply.body
	return {"error": _why(reply, who), "code": 0 if _is_web_page(reply) else reply.code}


## Why a request failed, for the player. `who` is the server they were waiting for.
func _why(reply: Dictionary, who := "The OCS VR server") -> String:
	if reply.code == 0:
		print("No answer from %s" % (ocs_url if who == "OCS" else base_url))  # for whoever set it up
		if reply.get("offline", false):
			return "There's no internet connection. Check the Wi-Fi."
		return who + " isn't answering. Check the Wi-Fi, or try again in a few minutes."
	if _is_web_page(reply):
		return "This Wi-Fi may need you to sign in to it first. A web page answered, not the server."
	var message = reply.body.get("message") if typeof(reply.body) == TYPE_DICTIONARY else null
	# What a student reads never has a code in it. This line is for us.
	print("%s: HTTP %d" % [who, reply.code])
	# 503 in vr-backend's own words: it can't ask OCS whose login this is.
	if message and (reply.code < 500 or reply.code == 503) and reply.code != 429:
		return str(message).rstrip(".! ") + "."
	if reply.code >= 500:
		return who + " had a problem. Try again in a few minutes."
	if reply.code == 429:
		return who + " is busy. Try again in a minute."
	return who + " said no. Try again later."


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
		return {"code": 0, "headers": PackedStringArray(), "body": null, "offline": result == HTTPRequest.RESULT_CANT_RESOLVE}
	return {"code": done[1], "headers": done[2], "body": JSON.parse_string(done[3].get_string_from_utf8())}
