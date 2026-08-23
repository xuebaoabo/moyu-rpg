extends "res://tests/support/test_suite.gd"

const FailingSettingsScript = preload(
	"res://tests/support/failing_save_auto_salvage_settings.gd"
)
const MismatchingSessionStateScript = preload(
	"res://tests/support/mismatching_save_session_state.gd"
)
const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)
const SaveServiceScript = preload("res://scripts/save/save_service.gd")

var _factory
var _document: Dictionary = {}


func run() -> void:
	_factory = SaveRuntimeFactoryScript.new()
	var source: Dictionary = _factory.create(true)
	assert_equal(source.get("error", "missing"), "", "restore transaction source initializes")
	if not String(source.get("error", "")).is_empty():
		return
	var build: Dictionary = source["service"].build_save_data(
		source["runtime"], 1700000000
	)
	assert_true(build.get("success", false), "restore transaction source builds v2")
	if not bool(build.get("success", false)):
		return
	_document = (build["data"] as Dictionary).duplicate(true)
	_test_apply_failure_rolls_back_every_domain_and_session()
	_test_commit_mismatch_uses_normalized_v2_and_rolls_back()


func _test_apply_failure_rolls_back_every_domain_and_session() -> void:
	var target: Dictionary = _factory.create(false)
	assert_equal(target.get("error", "missing"), "", "apply failure target initializes")
	if not String(target.get("error", "")).is_empty():
		return
	var session = target["runtime"]["session_state"]
	session.phase = "battle"
	session.is_paused = false
	session.session_time = 12.5
	session.battle_serial = 3
	session.pending_breakthrough = {"requested": true}
	session.append_event("before_restore")
	target["runtime"]["auto_salvage_settings"] = FailingSettingsScript.new()
	var before_build: Dictionary = target["service"].build_save_data(
		target["runtime"], 1700000000
	)
	var before_session: Dictionary = session.save_restore_snapshot()
	var result: Dictionary = target["service"].restore_data(
		_document, target["runtime"]
	)
	assert_false(result.get("success", true), "injected apply failure is reported")
	assert_equal(result.get("error"), SaveServiceScript.ERROR_RESTORE_FAILED, "apply failure has restore_failed error")
	assert_true(result.get("rollback_succeeded", false), "apply failure rollback succeeds")
	var after_build: Dictionary = target["service"].build_save_data(
		target["runtime"], 1700000000
	)
	assert_equal(after_build.get("data"), before_build.get("data"), "all long-term domains roll back")
	assert_equal(
		JSON.stringify(session.save_restore_snapshot()),
		JSON.stringify(before_session),
		"Session reconstructed and transient state rolls back exactly",
	)


func _test_commit_mismatch_uses_normalized_v2_and_rolls_back() -> void:
	var target: Dictionary = _factory.create(false)
	assert_equal(target.get("error", "missing"), "", "commit mismatch target initializes")
	if not String(target.get("error", "")).is_empty():
		return
	var mismatching_session = MismatchingSessionStateScript.new()
	target["runtime"]["session_state"] = mismatching_session
	var before_build: Dictionary = target["service"].build_save_data(
		target["runtime"], 1700000000
	)
	var before_session: Dictionary = mismatching_session.save_restore_snapshot()
	var result: Dictionary = target["service"].restore_data(
		_document, target["runtime"]
	)
	assert_false(result.get("success", true), "post-apply snapshot mismatch is reported")
	assert_equal(result.get("error"), SaveServiceScript.ERROR_COMMIT_MISMATCH, "commit mismatch protection stays explicit")
	assert_true(result.get("rollback_succeeded", false), "commit mismatch rollback succeeds")
	var after_build: Dictionary = target["service"].build_save_data(
		target["runtime"], 1700000000
	)
	assert_equal(after_build.get("data"), before_build.get("data"), "commit mismatch restores all long-term state")
	assert_equal(
		JSON.stringify(mismatching_session.save_restore_snapshot()),
		JSON.stringify(before_session),
		"commit mismatch restores Session state and validation behavior",
	)
