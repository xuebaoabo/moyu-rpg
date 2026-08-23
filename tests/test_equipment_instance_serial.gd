extends "res://tests/support/test_suite.gd"

const EquipmentInstanceSerialScript = preload(
	"res://scripts/equipment/equipment_instance_serial.gd"
)


func run() -> void:
	var serial = EquipmentInstanceSerialScript.new()
	assert_equal(serial.next_serial_snapshot(), 1, "new Equipment serial starts at one")
	assert_equal(
		serial.next_id(1, 1, 1, 0),
		"equipment-1",
		"first production Equipment ID uses the long-term serial",
	)
	assert_equal(
		serial.next_id(1, 1, 1, 0),
		"equipment-2",
		"repeated Session metadata still allocates a unique ID",
	)
	assert_equal(serial.next_serial_snapshot(), 3, "next serial advances monotonically")
	assert_true(serial.restore_snapshot(50), "valid saved serial restores")
	assert_equal(serial.next_id(999, 999, 999, 999), "equipment-50", "restored serial owns identity")
	assert_false(serial.restore_snapshot(0), "zero serial is rejected")
	assert_equal(serial.next_serial_snapshot(), 51, "rejected restore leaves serial unchanged")
	var exhausted = EquipmentInstanceSerialScript.new(
		EquipmentInstanceSerialScript.MAX_SERIAL
	)
	assert_equal(exhausted.next_id(), "", "JSON-safe serial exhaustion fails explicitly")
	assert_equal(
		exhausted.get_last_error(),
		EquipmentInstanceSerialScript.ERROR_SERIAL_EXHAUSTED,
		"serial exhaustion exposes a stable error",
	)
