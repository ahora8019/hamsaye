extends Node

signal update_check_failed(reason: String)
signal update_detected(version: String)

const RELEASES_API_URL := "https://api.github.com/repos/ahora8019/hamsaye/releases/latest"
const RELEASE_PAGE_PREFIX := "https://github.com/ahora8019/hamsaye/releases/tag/"
const RELEASE_ASSET_PREFIX := "https://github.com/ahora8019/hamsaye/releases/download/"

var _request: HTTPRequest
var _dialog: AcceptDialog
var _active_release: Dictionary = {}
var _checking := false


func _ready() -> void:
	if OS.has_feature("android"):
		call_deferred("check_for_updates")


func check_for_updates() -> Error:
	if _checking:
		return ERR_BUSY
	if _request == null:
		_request = HTTPRequest.new()
		_request.timeout = 12.0
		add_child(_request)
		_request.request_completed.connect(_on_release_request_completed)

	var headers := [
		"Accept: application/vnd.github+json",
		"User-Agent: Hamsaye-Updater"
	]
	var request_error := _request.request(RELEASES_API_URL, headers, HTTPClient.METHOD_GET)
	if request_error != OK:
		update_check_failed.emit("Could not start the release check.")
		return request_error
	_checking = true
	return OK


func is_newer_version(candidate: String, current: String) -> bool:
	var candidate_parts := _parse_version(candidate)
	var current_parts := _parse_version(current)
	if candidate_parts.is_empty() or current_parts.is_empty():
		return false

	for index in range(3):
		if candidate_parts[index] > current_parts[index]:
			return true
		if candidate_parts[index] < current_parts[index]:
			return false
	return false


func parse_release_payload(payload: Variant, current_version: String) -> Dictionary:
	var result := {
		"valid": false,
		"update_available": false,
		"error": "Invalid release metadata."
	}
	if not payload is Dictionary:
		return result
	if bool(payload.get("draft", true)) or bool(payload.get("prerelease", true)):
		result["error"] = "Only published stable releases are accepted."
		return result

	var tag_name := str(payload.get("tag_name", "")).strip_edges()
	var release_url := str(payload.get("html_url", "")).strip_edges()
	if not release_url.begins_with(RELEASE_PAGE_PREFIX):
		result["error"] = "Release URL is not an official Hamsaye GitHub release."
		return result
	if _parse_version(tag_name).is_empty():
		result["error"] = "Release tag is not a supported semantic version."
		return result

	result["valid"] = true
	result["error"] = ""
	if not is_newer_version(tag_name, current_version):
		return result

	var assets: Variant = payload.get("assets", [])
	if not assets is Array:
		result["valid"] = false
		result["error"] = "Release assets are malformed."
		return result

	var expected_asset_prefix := RELEASE_ASSET_PREFIX + tag_name + "/"
	for asset in assets:
		if not asset is Dictionary:
			continue
		var asset_name := str(asset.get("name", "")).strip_edges()
		if not asset_name.to_lower().ends_with(".apk"):
			continue
		var download_url := str(asset.get("browser_download_url", "")).strip_edges()
		if not download_url.begins_with(expected_asset_prefix):
			continue
		var digest := str(asset.get("digest", "")).strip_edges()
		if not digest.begins_with("sha256:"):
			continue
		var digest_hex := digest.trim_prefix("sha256:").to_lower()
		if not _is_sha256_hex(digest_hex):
			continue

		result["update_available"] = true
		result["version"] = tag_name.trim_prefix("v")
		result["release_url"] = release_url
		result["download_url"] = download_url
		result["asset_name"] = asset_name
		result["sha256"] = digest_hex
		result["changelog"] = str(payload.get("body", "")).strip_edges()
		result["error"] = ""
		return result

	result["valid"] = false
	result["error"] = "No Android APK with a valid SHA-256 digest exists in this release."
	return result


func _parse_version(version: String) -> Array[int]:
	var normalized := version.strip_edges()
	if normalized.begins_with("v"):
		normalized = normalized.substr(1)
	var components := normalized.split(".")
	if components.size() != 3:
		return []

	var parsed: Array[int] = []
	for component in components:
		if component.is_empty() or not component.is_valid_int():
			return []
		if component.length() > 1 and component.begins_with("0"):
			return []
		var value := component.to_int()
		if value < 0:
			return []
		parsed.append(value)
	return parsed


func _is_sha256_hex(value: String) -> bool:
	if value.length() != 64:
		return false
	const HEX_DIGITS := "0123456789abcdef"
	for character in value:
		if HEX_DIGITS.find(character) == -1:
			return false
	return true


func _on_release_request_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	_checking = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		update_check_failed.emit("GitHub release check failed (HTTP %d)." % response_code)
		return

	var payload: Variant = JSON.parse_string(body.get_string_from_utf8())
	var current_version := str(ProjectSettings.get_setting("application/config/version", "0.2.0"))
	var parsed := parse_release_payload(payload, current_version)
	if not parsed.get("valid", false):
		update_check_failed.emit(str(parsed.get("error", "Release metadata is invalid.")))
		return
	if not parsed.get("update_available", false):
		return

	_active_release = parsed
	update_detected.emit(str(parsed["version"]))
	_show_update_dialog()


func _show_update_dialog() -> void:
	if _dialog != null and is_instance_valid(_dialog):
		_dialog.queue_free()

	_dialog = AcceptDialog.new()
	_dialog.title = "Hamsaye update available"
	var changelog := str(_active_release.get("changelog", ""))
	if changelog.is_empty():
		changelog = "A new stable version is available."
	if changelog.length() > 900:
		changelog = changelog.substr(0, 900) + "…"

	_dialog.dialog_text = (
		"Version %s is available.\n\n%s\n\nAPK SHA-256:\n%s\n\n"
		+ "The official release page will open so Android can handle the download and installation."
	) % [
		str(_active_release.get("version", "")),
		changelog,
		str(_active_release.get("sha256", ""))
	]
	_dialog.get_ok_button().text = "Open official release"
	_dialog.confirmed.connect(_open_release_page)
	add_child(_dialog)
	_dialog.popup_centered(Vector2i(440, 340))


func _open_release_page() -> void:
	var release_url := str(_active_release.get("release_url", ""))
	if not release_url.begins_with(RELEASE_PAGE_PREFIX):
		push_warning("Refusing to open a non-official Hamsaye release URL.")
		return
	var open_error := OS.shell_open(release_url)
	if open_error != OK:
		push_warning("Could not open the official Hamsaye release page.")
