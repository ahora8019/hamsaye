extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var updater_script := load("res://scripts/update/update_manager.gd")
	_expect(updater_script != null, "Update manager script must exist.")
	if updater_script == null:
		quit(1)
		return

	var updater = updater_script.new()
	_expect(updater.is_newer_version("0.3.0", "0.2.0"), "A higher version must be detected.")
	_expect(updater.is_newer_version("0.2.10", "0.2.9"), "Patch versions must be compared numerically.")
	_expect(not updater.is_newer_version("0.2.0", "0.2.0"), "The same version must not be offered as an update.")
	_expect(not updater.is_newer_version("not-a-version", "0.2.0"), "Malformed versions must be rejected.")

	var digest := "a".repeat(64)
	var release := {
		"tag_name": "v0.3.0",
		"draft": false,
		"prerelease": false,
		"html_url": "https://github.com/ahora8019/hamsaye/releases/tag/v0.3.0",
		"body": "Updater test release",
		"assets": [{
			"name": "Hamsaye-Android.apk",
			"browser_download_url": "https://github.com/ahora8019/hamsaye/releases/download/v0.3.0/Hamsaye-Android.apk",
			"digest": "sha256:" + digest
		}]
	}
	var parsed: Dictionary = updater.parse_release_payload(release, "0.2.0")
	_expect(parsed.get("valid", false), "A well-formed official release must validate.")
	_expect(parsed.get("update_available", false), "A newer release with a SHA-256 APK must be offered.")
	_expect(parsed.get("sha256", "") == digest, "The release SHA-256 digest must be retained.")
	_expect(not updater.parse_release_payload(release, "0.3.0").get("update_available", true), "The current release must not be offered again.")

	var unsafe_release: Dictionary = release.duplicate(true)
	unsafe_release["html_url"] = "https://example.com/fake"
	_expect(not updater.parse_release_payload(unsafe_release, "0.2.0").get("valid", true), "Non-GitHub release URLs must be rejected.")

	var release_without_digest: Dictionary = release.duplicate(true)
	release_without_digest["assets"][0].erase("digest")
	_expect(not updater.parse_release_payload(release_without_digest, "0.2.0").get("valid", true), "An APK without a SHA-256 digest must be rejected.")

	updater.free()
	if failures > 0:
		quit(1)
	else:
		print("Hamsaye update manager tests passed.")
		quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error(message)
