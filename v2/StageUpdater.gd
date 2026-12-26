extends Node

# Remote OTA/DLC Stage + Audio Catalog (hosted on GitHub Raw HTTPS; URL hidden from players)
const CATALOG_URLS = [
	"https://raw.githubusercontent.com/msimoo/superzol-dlc/main/stages_catalog.json"
]
const DLC_DIR := "user://dlc_stages"
const DLC_AUDIO_DIR := "user://dlc_audio"

signal catalog_updated(news: String, remote_stages: Array)
signal stage_downloaded(stage_id: String, ok: bool, message: String)
signal global_audio_ready()

var news_text := ""
var remote_stages: Array = []
var global_audio_meta: Dictionary = {}
var downloaded_ids: Dictionary = {}
var catalog_req: HTTPRequest
var dl_req: HTTPRequest
var catalog_try := 0
var dl_queue: Array = []
var pending_stage_id := ""

func _ready():
	DirAccess.make_dir_recursive_absolute(DLC_DIR)
	DirAccess.make_dir_recursive_absolute(DLC_AUDIO_DIR)
	_scan_local_dlc()

	catalog_req = HTTPRequest.new()
	catalog_req.timeout = 8.0
	add_child(catalog_req)
	catalog_req.request_completed.connect(_on_catalog_completed)

	dl_req = HTTPRequest.new()
	dl_req.timeout = 18.0
	add_child(dl_req)
	dl_req.request_completed.connect(_on_file_dl_completed)

func _scan_local_dlc():
	downloaded_ids.clear()
	var d := DirAccess.open(DLC_DIR)
	if not d:
		return
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if fn.ends_with(".json"):
			downloaded_ids[fn.get_basename()] = true
		fn = d.get_next()
	d.list_dir_end()

func load_downloaded_stages() -> Array:
	var out: Array = []
	var d := DirAccess.open(DLC_DIR)
	if not d:
		return out
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if fn.ends_with(".json"):
			var raw := FileAccess.get_file_as_string(DLC_DIR + "/" + fn)
			var parsed = JSON.parse_string(raw)
			if parsed is Dictionary and parsed.has("name") and parsed.has("end"):
				parsed["is_dlc"] = true
				out.append(parsed)
		fn = d.get_next()
	d.list_dir_end()
	out.sort_custom(func(a, b): return int(a.get("id", 99)) < int(b.get("id", 99)))
	return out

func check_for_updates():
	if catalog_req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	catalog_try = 0
	_request_catalog()

func _request_catalog():
	if catalog_try >= CATALOG_URLS.size():
		catalog_updated.emit(news_text, remote_stages)
		return
	var err := catalog_req.request(CATALOG_URLS[catalog_try])
	if err != OK:
		catalog_try += 1
		_request_catalog()

func _on_catalog_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var text := body.get_string_from_utf8().strip_edges()
		if text.begins_with("{"):
			var parsed = JSON.parse_string(text)
			if parsed is Dictionary:
				news_text = str(parsed.get("news", ""))
				var list = parsed.get("stages", [])
				if list is Array:
					remote_stages = list
				var ga = parsed.get("global_audio", {})
				if ga is Dictionary and not ga.is_empty():
					global_audio_meta = ga
					_sync_global_audio()
				catalog_updated.emit(news_text, remote_stages)
				return
	catalog_try += 1
	_request_catalog()

func get_available_new_stages() -> Array:
	var out: Array = []
	for s in remote_stages:
		if s is Dictionary and s.has("id") and s.has("url"):
			var sid := str(s.id)
			if not downloaded_ids.has(sid):
				out.append(s)
	return out

func download_stage(meta: Dictionary):
	if dl_req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	pending_stage_id = str(meta.get("id", "dlc"))
	dl_queue.clear()

	# 1. Stage JSON
	dl_queue.append({"kind": "json", "url": str(meta.url), "dest": "%s/%s.json" % [DLC_DIR, pending_stage_id]})

	# 2. Optional Stage Music (.wav / .mp3 / .ogg)
	var m_url := str(meta.get("music_url", ""))
	if m_url != "":
		var ext := m_url.get_extension().to_lower()
		if ext == "": ext = "wav"
		var m_file := "music_%s.%s" % [pending_stage_id, ext]
		dl_queue.append({"kind": "audio", "url": m_url, "dest": "%s/%s" % [DLC_AUDIO_DIR, m_file]})

	# 3. Optional Kill SFX list usable across ALL stages!
	var kills = meta.get("kill_sfx_urls", [])
	if kills is Array:
		for i in kills.size():
			var ku := str(kills[i])
			if ku != "":
				var ext := ku.get_extension().to_lower()
				if ext == "": ext = "wav"
				dl_queue.append({"kind": "audio", "url": ku, "dest": "%s/kill_%s_%d.%s" % [DLC_AUDIO_DIR, pending_stage_id, i, ext]})

	_next_download()

func _sync_global_audio():
	# Automatically download global win / finish / kill DLC audio if not cached locally!
	if dl_req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	var ga_queue: Array = []
	var w_url := str(global_audio_meta.get("win_sfx_url", ""))
	if w_url != "" and not FileAccess.file_exists(DLC_AUDIO_DIR + "/win_global.wav"):
		ga_queue.append({"kind": "global_audio", "url": w_url, "dest": DLC_AUDIO_DIR + "/win_global.wav"})
	var f_url := str(global_audio_meta.get("finish_sfx_url", ""))
	if f_url != "" and not FileAccess.file_exists(DLC_AUDIO_DIR + "/finish_global.wav"):
		ga_queue.append({"kind": "global_audio", "url": f_url, "dest": DLC_AUDIO_DIR + "/finish_global.wav"})
	var ks = global_audio_meta.get("kill_sfx_urls", [])
	if ks is Array:
		for i in ks.size():
			var dest := "%s/kill_global_%d.wav" % [DLC_AUDIO_DIR, i]
			if str(ks[i]) != "" and not FileAccess.file_exists(dest):
				ga_queue.append({"kind": "global_audio", "url": str(ks[i]), "dest": dest})
	if ga_queue.is_empty():
		return
	pending_stage_id = "__global__"
	dl_queue = ga_queue
	_next_download()

func _next_download():
	if dl_queue.is_empty():
		if pending_stage_id == "__global__":
			global_audio_ready.emit()
		else:
			downloaded_ids[pending_stage_id] = true
			stage_downloaded.emit(pending_stage_id, true, "تم تحميل المرحلة والصوتيات بنجاح!")
		return
	var item: Dictionary = dl_queue[0]
	var err := dl_req.request(item.url)
	if err != OK:
		dl_queue.clear()
		stage_downloaded.emit(pending_stage_id, false, "تعذّر الاتصال بالخادم")

func _on_file_dl_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
	if dl_queue.is_empty():
		return
	var item: Dictionary = dl_queue.pop_front()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.size() < 32:
		if item.kind == "json":
			dl_queue.clear()
			stage_downloaded.emit(pending_stage_id, false, "تعذّر تحميل المرحلة، تحقق من الإنترنت")
			return
		# Optional audio failure shouldn't block the stage itself
		_next_download()
		return

	if item.kind == "json":
		var text := body.get_string_from_utf8()
		var parsed = JSON.parse_string(text)
		if not (parsed is Dictionary) or not parsed.has("name"):
			dl_queue.clear()
			stage_downloaded.emit(pending_stage_id, false, "ملف المرحلة غير صالح")
			return
		var f := FileAccess.open(item.dest, FileAccess.WRITE)
		if f:
			f.store_string(text)
			f.close()
	else:
		var f := FileAccess.open(item.dest, FileAccess.WRITE)
		if f:
			f.store_buffer(body)
			f.close()
	_next_download()
