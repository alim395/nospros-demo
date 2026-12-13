extends Node

signal progress_changed(ratio: float, downloaded: int, total: int)

const MANIFEST_FILE := "packs.json"
const VERSIONS_FILE := "user://pack_versions.json"

var _manifest: Dictionary = {}
var _manifest_loaded := false
var _mounted: Dictionary = {}

signal pack_started(pack_name: String, index: int, count: int)
signal pack_saving(pack_name: String)
signal pack_failed(pack_name: String)

var _grand_total := 0
var _base_bytes := 0

func load_packs(pack_names: Array[String]) -> bool:
	await _ensure_manifest()
	_grand_total = 0
	_base_bytes = 0

	var needed: Array[String] = []
	for n in pack_names:
		var entry: Dictionary = _manifest.get(n, {})
		if not entry.is_empty() and not _is_cache_current(n, "user://%s" % n, entry):
			needed.append(n)
			_grand_total += int(entry["size"])

	var all_ok := true
	for n in pack_names:
		var idx := needed.find(n)
		if idx >= 0:
			pack_started.emit(n, idx + 1, needed.size())
		if not await load_pack(n):
			all_ok = false
			pack_failed.emit(n)
		if idx >= 0:
			_base_bytes += int(_manifest[n]["size"])

	_grand_total = 0
	_base_bytes = 0
	progress_changed.emit(1.0, 0, 0)
	return all_ok

func load_pack(pack_name: String) -> bool:
	if _mounted.get(pack_name, false):
		return true

	var local_path := "user://%s" % pack_name
	await _ensure_manifest()
	var entry: Dictionary = _manifest.get(pack_name, {})

	# No manifest (offline, or not uploaded): fall back to whatever is cached
	if entry.is_empty():
		if FileAccess.file_exists(local_path):
			push_warning("No manifest entry for %s, using cached copy" % pack_name)
			return _mount(pack_name, local_path)
		push_error("No manifest entry and no cached copy for " + pack_name)
		return false

	if not _is_cache_current(pack_name, local_path, entry):
		if not await _download(pack_name, local_path, entry):
			# Old cached copy is still intact (we write to a temp file first)
			if FileAccess.file_exists(local_path):
				push_warning("Download failed, using older cached copy of " + pack_name)
				return _mount(pack_name, local_path)
			return false
		_save_version(pack_name, str(entry["version"]))

	# in load_pack(): only emit the per-pack "done" signal when not aggregating
	if _grand_total == 0:
		progress_changed.emit(1.0, 0, 0)
	return _mount(pack_name, local_path)


func _resolve_url(relative: String) -> String:
	return JavaScriptBridge.eval("new URL('%s', document.baseURI).href" % relative)


func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	# Timestamp keeps the manifest itself from ever being served stale
	var url := _resolve_url("%s?t=%d" % [MANIFEST_FILE, int(Time.get_unix_time_from_system())])
	var http := HTTPRequest.new()
	# On web the browser already decompresses gzip responses; letting Godot try again fails
	http.accept_gzip = false
	add_child(http)
	if http.request(url) == OK:
		var r = await http.request_completed  # [result, code, headers, body]
		if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
			var parsed = JSON.parse_string(r[3].get_string_from_utf8())
			if parsed is Dictionary:
				_manifest = parsed
				_manifest_loaded = true
			else:
				push_error("Manifest %s is not valid JSON" % MANIFEST_FILE)
		else:
			push_error("Manifest request failed (result %d, HTTP %d)" % [r[0], r[1]])
	http.queue_free()


func _is_cache_current(pack_name: String, local_path: String, entry: Dictionary) -> bool:
	if not FileAccess.file_exists(local_path):
		return false
	if str(_load_versions().get(pack_name, "")) != str(entry["version"]):
		return false
	var f := FileAccess.open(local_path, FileAccess.READ)
	if f == null:
		return false
	var size := f.get_length()
	f.close()
	return size == int(entry["size"])


func _download(pack_name: String, local_path: String, entry: Dictionary) -> bool:
	var total := int(entry["size"])
	# ?v= makes the browser treat a new version as a new URL
	var url := _resolve_url("%s?v=%s" % [pack_name, entry["version"]])
	var http := HTTPRequest.new()
	http.accept_gzip = false
	add_child(http)

	var state := {"done": false, "ok": false, "body": PackedByteArray()}
	http.request_completed.connect(func(result, code, _headers, body):
		state.ok = (result == HTTPRequest.RESULT_SUCCESS and code == 200)
		state.body = body
		state.done = true)

	if http.request(url) != OK:
		http.queue_free()
		return false

	# in _download(): replace the progress lines in the while loop
	while not state.done:
		var downloaded := http.get_downloaded_bytes()
		var shown_done := downloaded
		var shown_total := total
		if _grand_total > 0:
			shown_done += _base_bytes
			shown_total = _grand_total
		progress_changed.emit(clampf(float(shown_done) / shown_total, 0.0, 1.0), shown_done, shown_total)
		await get_tree().process_frame

	if not state.ok or state.body.size() != total:
		push_error("Download of %s failed or size mismatch (got %d, expected %d). Re-run make_manifest.py?" % [pack_name, state.body.size(), total])
		return false
	
	pack_saving.emit(pack_name)
	await get_tree().process_frame  # let the label repaint before the blocking write
	
	# Write to a temp file first so a failed write can't destroy a working cached copy
	var tmp_path := local_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_error("Could not open %s for writing: %s" % [tmp_path, FileAccess.get_open_error()])
		return false
	f.store_buffer(state.body)
	f.close()
	state.body = PackedByteArray()  # free the memory

	if FileAccess.file_exists(local_path):
		DirAccess.remove_absolute(local_path)
	if DirAccess.rename_absolute(tmp_path, local_path) != OK:
		push_error("Could not move %s into place" % tmp_path)
		return false
	return true


func _mount(pack_name: String, local_path: String) -> bool:
	var ok := ProjectSettings.load_resource_pack(local_path)
	if ok:
		_mounted[pack_name] = true
	else:
		DirAccess.remove_absolute(local_path)  # don't keep a bad file around
	return ok


func _load_versions() -> Dictionary:
	if not FileAccess.file_exists(VERSIONS_FILE):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(VERSIONS_FILE))
	return parsed if parsed is Dictionary else {}


func _save_version(pack_name: String, version: String) -> void:
	var versions := _load_versions()
	versions[pack_name] = version
	var f := FileAccess.open(VERSIONS_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(versions))
		f.close()
