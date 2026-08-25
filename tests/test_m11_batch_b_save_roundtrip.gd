extends "res://tests/support/test_suite.gd"

const SaveRuntimeFactoryScript = preload(
	"res://tests/support/save_runtime_factory.gd"
)


func run() -> void:
	var factory = SaveRuntimeFactoryScript.new()
	var source := factory.create(false)
	assert_equal(source.get("error", "missing"), "", "Batch B Save source fixture loads")
	if not String(source.get("error", "")).is_empty():
		return
	var runtime: Dictionary = source["runtime"]
	var cultivation: Dictionary = runtime["cultivation_state"].to_dictionary()
	cultivation["selected_path_id"] = "dao_comprehension"
	cultivation["selected_study_technique_id"] = "dao_comprehension_art"
	cultivation["spirit_gathering_array_level"] = 1
	cultivation["techniques"]["dao_comprehension_art"]["insight"] = 123
	cultivation["garden_plots"][0]["progress_seconds"] = 456.5
	cultivation["pill_consumed_counts"]["body_tempering_pill"] = 1
	assert_true(runtime["cultivation_state"].restore_snapshot(cultivation), "Batch B gameplay facts commit before Save")
	assert_true(runtime["wallet"].add_material("insight_fruit", 7), "Batch B herb Wallet fact commits before Save")
	assert_true(runtime["wallet"].add_material("cultivation_pill", 2), "Batch B pill Wallet fact commits before Save")
	var built: Dictionary = source["service"].build_save_data(runtime, 1700000100)
	assert_true(built.get("success", false), built.get("message", "Batch B v3 build failed"))
	if not bool(built.get("success", false)):
		return

	var target := factory.create(false)
	assert_equal(target.get("error", "missing"), "", "Batch B Save target fixture loads")
	var restored: Dictionary = target["service"].restore_data(built["data"], target["runtime"])
	assert_true(restored.get("success", false), restored.get("message", "Batch B v3 restore failed"))
	var rebuilt: Dictionary = target["service"].build_save_data(target["runtime"], 1700000100)
	assert_true(rebuilt.get("success", false), rebuilt.get("message", "restored Batch B v3 rebuild failed"))
	assert_equal(rebuilt.get("data", {}), built.get("data", {}), "Batch B gameplay mutation round-trips canonically through Save v3")
