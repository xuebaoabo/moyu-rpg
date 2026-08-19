extends RefCounted

var assertion_count: int = 0
var failures: Array[String] = []


func run() -> void:
	pass


func suite_name() -> String:
	return get_script().resource_path.get_file().get_basename()


func assert_true(value: bool, message: String) -> void:
	assertion_count += 1
	if not value:
		failures.append(message)


func assert_false(value: bool, message: String) -> void:
	assertion_count += 1
	if value:
		failures.append(message)


func assert_equal(actual: Variant, expected: Variant, message: String) -> void:
	assertion_count += 1
	if actual != expected:
		failures.append("%s (expected=%s, actual=%s)" % [message, expected, actual])


func assert_approx(
	actual: float, expected: float, message: String, tolerance: float = 0.000001
) -> void:
	assertion_count += 1
	if absf(actual - expected) > tolerance:
		failures.append("%s (expected=%s, actual=%s)" % [message, expected, actual])


func assert_contains(haystack: String, needle: String, message: String) -> void:
	assertion_count += 1
	if not haystack.contains(needle):
		failures.append("%s (missing='%s')" % [message, needle])
