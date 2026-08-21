extends "res://tests/support/test_suite.gd"

const BalanceRepositoryScript = preload("res://scripts/core/balance_repository.gd")
const CombatLogFormatterScript = preload(
	"res://scripts/ui/combat_log_formatter.gd"
)

var _formatter


func run() -> void:
	var balance = BalanceRepositoryScript.new()
	assert_true(balance.load_from_directory(), balance.get_error_report())
	if not balance.errors.is_empty():
		return
	_formatter = CombatLogFormatterScript.new(balance.get_config("skills"))
	_test_known_combat_events_use_stable_chinese_text()
	_test_envelope_keeps_battle_identity()
	_test_unknown_and_malformed_events_are_safe()
	_test_formatter_does_not_modify_input()


func _test_known_combat_events_use_stable_chinese_text() -> void:
	_assert_format_contains(
		_event("battle_started", "", "", {"stage_number": 1}),
		"战斗开始",
		"battle_started uses Chinese text",
	)
	_assert_format_contains(
		_event("attack", "player", "enemy", {"attack_kind": "basic_attack"}),
		"玩家发动普通攻击",
		"player basic attack uses Chinese unit name",
	)
	_assert_format_contains(
		_event("attack", "enemy", "player", {"attack_kind": "basic_attack"}),
		"敌人发动普通攻击",
		"enemy basic attack uses Chinese unit name",
	)
	_assert_format_contains(
		_event("skill_cast", "player", "enemy", {"skill_id": "warrior_heavy_slash"}),
		"重斩",
		"skill display name comes from skills config",
	)
	_assert_format_contains(
		_event(
			"attack",
			"player",
			"enemy",
			{
				"attack_kind": "skill",
				"skill_id": "ranger_rapid_shot",
				"hit_number": 2,
				"hit_count": 3,
			},
		),
		"连射命中（2/3）",
		"multi-hit attack keeps hit identity",
	)
	_assert_format_contains(
		_event(
			"damage_dealt",
			"player",
			"enemy",
			{"effective_damage": 12.5, "target_hp_after": 87.5},
		),
		"12.5 点伤害",
		"damage event formats effective damage without recalculation",
	)
	_assert_format_contains(
		_event("critical_hit", "player", "enemy", {}),
		"玩家触发暴击",
		"critical event is explicit",
	)
	_assert_format_contains(
		_event(
			"status_applied",
			"player",
			"enemy",
			{"status_id": "burn", "refreshed": true},
		),
		"灼烧（刷新）",
		"status refresh uses configured Chinese name",
	)
	_assert_format_contains(
		_event(
			"status_tick",
			"player",
			"enemy",
			{"status_id": "burn", "tick_number": 4},
		),
		"灼烧第 4 次结算",
		"status tick keeps tick number",
	)
	_assert_format_contains(
		_event("unit_died", "player", "enemy", {}),
		"敌人倒下",
		"unit death identifies the target",
	)
	_assert_format_contains(
		_event(
			"battle_ended",
			"",
			"",
			{"outcome": "victory", "duration_seconds": 3.0},
		),
		"战斗结束：胜利（3.00 秒）",
		"battle end uses outcome display text",
	)


func _test_envelope_keeps_battle_identity() -> void:
	var line: String = _formatter.format_envelope(
		{
			"battle_serial": 7,
			"stage_number": 3,
			"battle_seed": 99,
			"combat_sequence": 1,
			"event": _event("battle_started", "", "", {"stage_number": 3}),
		}
	)
	assert_true(line.begins_with("第 7 场"), "envelope prefix keeps battle serial")
	assert_contains(line, "第 3 关", "envelope preserves the original event payload")


func _test_unknown_and_malformed_events_are_safe() -> void:
	var unknown: String = _formatter.format_event(
		_event("future_event", "player", "enemy", {"nested": {"value": 1}})
	)
	assert_contains(unknown, "未识别事件（future_event）", "unknown event has stable fallback")
	var malformed: String = _formatter.format_event({})
	assert_contains(malformed, "未识别事件（unknown）", "malformed event has safe fallback")
	var malformed_envelope: String = _formatter.format_envelope({"battle_serial": 2})
	assert_contains(malformed_envelope, "第 2 场", "malformed envelope remains printable")


func _test_formatter_does_not_modify_input() -> void:
	var event := _event(
		"damage_dealt",
		"player",
		"enemy",
		{
			"effective_damage": 5.0,
			"target_hp_after": 10.0,
			"nested": {"values": [1, 2, 3]},
		},
	)
	var envelope := {
		"battle_serial": 1,
		"stage_number": 1,
		"event": event,
	}
	var original := envelope.duplicate(true)
	_formatter.format_envelope(envelope)
	assert_equal(envelope, original, "formatter leaves nested envelope input unchanged")


func _assert_format_contains(
	event: Dictionary, expected_text: String, message: String
) -> void:
	assert_contains(_formatter.format_event(event), expected_text, message)


func _event(
	event_type: String,
	source_id: String,
	target_id: String,
	payload: Dictionary
) -> Dictionary:
	return {
		"sequence": 1,
		"sim_time": 1.25,
		"type": event_type,
		"source_id": source_id,
		"target_id": target_id,
		"payload": payload.duplicate(true),
	}
