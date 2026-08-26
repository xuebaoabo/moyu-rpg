class_name BattleSessionController
extends RefCounted

const BalanceValidatorScript = preload("res://scripts/core/balance_validator.gd")
const CombatEngineScript = preload("res://scripts/combat/combat_engine.gd")
const GameRNGScript = preload("res://scripts/core/game_rng.gd")
const StatCalculatorScript = preload("res://scripts/character/stat_calculator.gd")
const BattleSessionStateScript = preload("res://scripts/session/battle_session_state.gd")
const FarmingStageResolverScript = preload(
	"res://scripts/session/farming_stage_resolver.gd"
)
const BattleRewardSettlementServiceScript = preload(
	"res://scripts/reward/battle_reward_settlement_service.gd"
)
const VictoryRewardContextScript = preload(
	"res://scripts/reward/victory_reward_context.gd"
)

const REASON_MISSING_DEPENDENCIES := "missing_dependencies"
const REASON_INVALID_RUNTIME_CONFIG := "invalid_runtime_config"
const REASON_INVALID_STAGE := "invalid_stage"
const REASON_INVALID_CHARACTER_STATE := "invalid_character_state"
const REASON_INVALID_PROFESSION := "invalid_profession"
const REASON_INVALID_EQUIPMENT := "invalid_equipment"
const REASON_INVALID_PLAYER_STATS := "invalid_player_stats"
const REASON_INVALID_ENEMY := "invalid_enemy"
const REASON_INVALID_BOSS_MECHANIC := "invalid_boss_mechanic"
const REASON_INVALID_SKILL := "invalid_skill"
const REASON_INVALID_LEGENDARY_RULE_SET := "invalid_legendary_rule_set"
const REASON_COMBAT_RNG_CREATION_FAILED := "combat_rng_creation_failed"
const REASON_COMBAT_ENGINE_CREATION_FAILED := "combat_engine_creation_failed"
const REASON_COMBAT_START_REJECTED := "combat_start_rejected"
const REASON_COMBAT_RESULT_MISSING := "combat_result_missing"
const REASON_UNSUPPORTED_COMBAT_OUTCOME := "unsupported_combat_outcome"
const REASON_MAX_SESSION_TRANSITIONS := "max_session_transitions_per_advance"
const REASON_INVALID_REWARD_SETTLEMENT_DEPENDENCY := (
	"invalid_reward_settlement_dependency"
)
const REASON_REWARD_SETTLEMENT_FAILED := "reward_settlement_failed"
const REASON_INVALID_BREAKTHROUGH_DEPENDENCY := (
	"invalid_breakthrough_dependency"
)
const REASON_BREAKTHROUGH_FAILED := "breakthrough_transaction_failed"
const REASON_INVALID_ROUTING_STATE := "invalid_routing_state"

const ROUTE_KIND_FARMING := "farming"
const ROUTE_KIND_PROGRESSION := "progression"

const REQUEST_STATUS_ACCEPTED := "accepted"
const REQUEST_STATUS_NO_OP := "no_op"
const REQUEST_STATUS_GAMEPLAY_REJECTION := "gameplay_rejection"
const REQUEST_STATUS_TECHNICAL_FAILURE := "technical_failure"

const REQUEST_ERROR_INVALID_FARMING_SELECTION := "invalid_farming_selection"
const REQUEST_ERROR_NO_FARMING_STAGE := "no_farming_stage"
const REQUEST_ERROR_PROGRESSION_COMPLETE := "progression_complete"
const REQUEST_ERROR_PROGRESSION_TARGET_UNAVAILABLE := (
	"progression_target_unavailable"
)
const REQUEST_ERROR_INVALID_PROGRESSION_STATE := "invalid_progression_state"

const ENEMY_TYPE_NORMAL := "normal"
const ENEMY_TYPE_ELITE := "elite"
const ENEMY_TYPE_BOSS := "boss"

var _state = BattleSessionStateScript.new()
var _character_state
var _stage_repository
var _enemy_factory
var _boss_mechanic_repository
var _skill_repository
var _active_skill_resolver
var _legendary_rule_active_set_resolver
var _session_rng
var _equipment_loadout
var _equipment_stat_aggregator
var _slot_enhancement_state
var _cultivation_state
var _cultivation_contribution_calculator
var _reward_settlement_service
var _breakthrough_service
var _resource_wallet
var _core_stats_config: Dictionary = {}
var _professions_config: Dictionary = {}
var _combat_runtime_config: Dictionary = {}
var _session_runtime_config: Dictionary = {}
var _combat_rng_factory: Callable
var _combat_engine_factory: Callable

var _current_combat_engine
var _current_combat_event_cursor: int = 0
var _active_encounter_metadata: Dictionary = {}
var _combat_stream_sequence: int = 0
var _pending_combat_events: Array[Dictionary] = []
var _next_encounter_stage_number: int = 0
var _boss_fallback_pending: bool = false

var _time_epsilon: float = 0.0
var _max_transitions_per_advance: int = 0
var _is_advancing: bool = false
var _advance_transition_count: int = 0


func _init(dependencies: Dictionary = {}) -> void:
	_character_state = dependencies.get("character_state")
	_stage_repository = dependencies.get("stage_repository")
	_enemy_factory = dependencies.get("enemy_factory")
	_boss_mechanic_repository = dependencies.get("boss_mechanic_repository")
	_skill_repository = dependencies.get("skill_repository")
	_active_skill_resolver = dependencies.get("active_skill_resolver")
	_legendary_rule_active_set_resolver = dependencies.get(
		"legendary_rule_active_set_resolver"
	)
	_session_rng = dependencies.get("session_rng")
	_equipment_loadout = dependencies.get("equipment_loadout")
	_equipment_stat_aggregator = dependencies.get("equipment_stat_aggregator")
	_slot_enhancement_state = dependencies.get("slot_enhancement_state")
	_cultivation_state = dependencies.get("cultivation_state")
	_cultivation_contribution_calculator = dependencies.get(
		"cultivation_contribution_calculator"
	)
	_reward_settlement_service = dependencies.get("reward_settlement_service")
	_breakthrough_service = dependencies.get("breakthrough_service")
	_resource_wallet = dependencies.get("resource_wallet")
	_core_stats_config = _dictionary_copy(dependencies.get("core_stats"))
	_professions_config = _dictionary_copy(dependencies.get("professions"))
	_combat_runtime_config = _dictionary_copy(dependencies.get("combat_runtime"))
	_session_runtime_config = _dictionary_copy(dependencies.get("session_runtime"))
	_time_epsilon = float(_combat_runtime_config.get("time_epsilon", 0.0))
	_max_transitions_per_advance = int(
		_session_runtime_config.get("max_session_transitions_per_advance", 0)
	)

	var combat_rng_factory_value: Variant = dependencies.get("combat_rng_factory")
	if typeof(combat_rng_factory_value) == TYPE_CALLABLE:
		_combat_rng_factory = combat_rng_factory_value
	else:
		_combat_rng_factory = Callable(self, "_create_default_combat_rng")
	var combat_engine_factory_value: Variant = dependencies.get("combat_engine_factory")
	if typeof(combat_engine_factory_value) == TYPE_CALLABLE:
		_combat_engine_factory = combat_engine_factory_value
	else:
		_combat_engine_factory = Callable(self, "_create_default_combat_engine")


func start_auto_battle() -> bool:
	if _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP:
		return false
	if _state.phase != BattleSessionStateScript.PHASE_IDLE:
		return resume_auto_battle() if _state.is_paused else false
	_state.is_paused = false
	_state.technical_stop_reason = ""
	_state.append_event("auto_battle_started")
	if not _apply_next_encounter_boundary():
		return false
	return _start_encounter(false)


func pause_auto_battle() -> bool:
	if _state.is_paused or _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP:
		return false
	_state.is_paused = true
	_state.append_event("auto_battle_paused")
	return true


func resume_auto_battle() -> bool:
	if (
		not _state.is_paused
		or _state.phase == BattleSessionStateScript.PHASE_IDLE
		or _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP
	):
		return false
	_state.is_paused = false
	_state.append_event("auto_battle_resumed")
	return true


func advance(delta_seconds: float) -> void:
	if (
		delta_seconds < 0.0
		or _state.is_paused
		or _state.phase == BattleSessionStateScript.PHASE_IDLE
		or _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP
	):
		return
	var remaining_delta := delta_seconds
	_is_advancing = true
	_advance_transition_count = 0
	while true:
		if _state.phase == BattleSessionStateScript.PHASE_BATTLE:
			var consumed := _advance_current_battle(maxf(0.0, remaining_delta))
			remaining_delta = maxf(0.0, remaining_delta - consumed)
			if _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP:
				break
			if _state.phase == BattleSessionStateScript.PHASE_BATTLE:
				break
			continue
		if (
			_state.phase == BattleSessionStateScript.PHASE_INTERMISSION
			or _state.phase == BattleSessionStateScript.PHASE_REVIVE
		):
			if _state.phase_time_remaining > _time_epsilon:
				if remaining_delta <= _time_epsilon:
					break
				var timer_consumed := minf(
					remaining_delta, _state.phase_time_remaining
				)
				_state.phase_time_remaining = maxf(
					0.0, _state.phase_time_remaining - timer_consumed
				)
				_state.session_time += timer_consumed
				remaining_delta = maxf(0.0, remaining_delta - timer_consumed)
			if _state.phase_time_remaining <= _time_epsilon:
				_state.phase_time_remaining = 0.0
				if not _start_next_encounter():
					break
				continue
			break
		break
	_is_advancing = false
	_advance_transition_count = 0


func get_state() -> Dictionary:
	return _state.to_dictionary()


func progression_snapshot() -> Dictionary:
	return _state.progression_snapshot()


func restore_progression_snapshot(
	snapshot: Dictionary,
	stage_repository = null,
	expected_runtime_stage_number: int = 0
) -> bool:
	var effective_stage_repository = (
		_stage_repository if stage_repository == null else stage_repository
	)
	if not _state.restore_progression_snapshot(
		snapshot, effective_stage_repository, expected_runtime_stage_number
	):
		return false
	_current_combat_engine = null
	_current_combat_event_cursor = 0
	_active_encounter_metadata.clear()
	_combat_stream_sequence = 0
	_pending_combat_events.clear()
	_next_encounter_stage_number = 0
	_boss_fallback_pending = false
	_is_advancing = false
	_advance_transition_count = 0
	_state.progression_blocked_by_boss = _is_restored_boss_fallback_progression()
	return true


func save_restore_snapshot() -> Dictionary:
	return {
		"state": _state.save_restore_snapshot(),
		"current_combat_engine": _current_combat_engine,
		"current_combat_event_cursor": _current_combat_event_cursor,
		"active_encounter_metadata": _active_encounter_metadata.duplicate(true),
		"combat_stream_sequence": _combat_stream_sequence,
		"pending_combat_events": _pending_combat_events.duplicate(true),
		"next_encounter_stage_number": _next_encounter_stage_number,
		"boss_fallback_pending": _boss_fallback_pending,
		"is_advancing": _is_advancing,
		"advance_transition_count": _advance_transition_count,
	}


func restore_save_rollback_snapshot(snapshot: Dictionary) -> bool:
	if (
		typeof(snapshot.get("state")) != TYPE_DICTIONARY
		or typeof(snapshot.get("active_encounter_metadata")) != TYPE_DICTIONARY
		or typeof(snapshot.get("pending_combat_events")) != TYPE_ARRAY
	):
		return false
	if not _state.restore_save_rollback_snapshot(snapshot["state"]):
		return false
	_current_combat_engine = snapshot.get("current_combat_engine")
	_current_combat_event_cursor = int(snapshot.get("current_combat_event_cursor", 0))
	_active_encounter_metadata = (
		snapshot["active_encounter_metadata"] as Dictionary
	).duplicate(true)
	_combat_stream_sequence = int(snapshot.get("combat_stream_sequence", 0))
	_pending_combat_events.clear()
	for event_value in snapshot["pending_combat_events"] as Array:
		if typeof(event_value) != TYPE_DICTIONARY:
			return false
		_pending_combat_events.append((event_value as Dictionary).duplicate(true))
	_next_encounter_stage_number = int(
		snapshot.get("next_encounter_stage_number", 0)
	)
	_boss_fallback_pending = bool(snapshot.get("boss_fallback_pending", false))
	_is_advancing = bool(snapshot.get("is_advancing", false))
	_advance_transition_count = int(snapshot.get("advance_transition_count", 0))
	return true


func get_session_events() -> Array[Dictionary]:
	return _state.get_events()


func get_session_events_since(sequence_exclusive: int) -> Array[Dictionary]:
	return _state.get_events_since(sequence_exclusive)


func get_current_combat_state() -> Dictionary:
	if not _object_has_method(_current_combat_engine, "get_state"):
		return {}
	var state_value: Variant = _current_combat_engine.call("get_state")
	return _dictionary_copy(state_value)


func get_active_encounter_metadata() -> Dictionary:
	return _active_encounter_metadata.duplicate(true)


func has_active_battle() -> bool:
	return (
		_state.phase == BattleSessionStateScript.PHASE_BATTLE
		and _current_combat_engine != null
	)


func evaluate_breakthrough() -> Dictionary:
	if not _valid_breakthrough_dependencies():
		return {}
	var evaluation = _breakthrough_service.call(
		"evaluate_breakthrough", _character_state, _resource_wallet
	)
	if not _object_has_method(evaluation, "to_dictionary"):
		return {}
	return _dictionary_copy(evaluation.call("to_dictionary"))


func request_breakthrough() -> Dictionary:
	if _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP:
		return _breakthrough_request_response(
			false,
			not _state.pending_breakthrough.is_empty(),
			false,
			false,
			{},
			{
				"status": "technical_failure",
				"error": _state.technical_stop_reason,
			},
		)
	if not _state.pending_breakthrough.is_empty():
		return _breakthrough_request_response(
			true,
			true,
			false,
			true,
			{},
			{},
		)
	if not _valid_breakthrough_dependencies():
		var dependency_failure := {
			"status": "technical_failure",
			"error": REASON_INVALID_BREAKTHROUGH_DEPENDENCY,
			"evaluation": {},
		}
		_state.last_breakthrough_result = dependency_failure.duplicate(true)
		_append_breakthrough_rejected_event(dependency_failure, false)
		_enter_technical_stop(REASON_INVALID_BREAKTHROUGH_DEPENDENCY)
		return _breakthrough_request_response(
			false, false, false, false, {}, dependency_failure
		)

	var evaluation := evaluate_breakthrough()
	if evaluation.is_empty():
		var evaluation_failure := {
			"status": "technical_failure",
			"error": REASON_INVALID_BREAKTHROUGH_DEPENDENCY,
			"evaluation": {},
		}
		_state.last_breakthrough_result = evaluation_failure.duplicate(true)
		_append_breakthrough_rejected_event(evaluation_failure, false)
		_enter_technical_stop(REASON_INVALID_BREAKTHROUGH_DEPENDENCY)
		return _breakthrough_request_response(
			false, false, false, false, {}, evaluation_failure
		)

	var defer_to_boundary := has_active_battle() or _is_advancing
	_state.append_event(
		"breakthrough_requested",
		{
			"pending": defer_to_boundary and bool(evaluation.get("is_eligible", false)),
			"immediate": not defer_to_boundary,
			"eligible_at_request": bool(evaluation.get("is_eligible", false)),
			"readiness_at_request": int(evaluation.get("readiness_percent", 0)),
			"evaluation": evaluation.duplicate(true),
		},
	)
	if defer_to_boundary and bool(evaluation.get("is_eligible", false)):
		_state.pending_breakthrough = {
			"requested": true,
			"requested_phase": _state.phase,
			"requested_session_time": _state.session_time,
			"request_event_sequence": _state.session_event_sequence,
		}
		return _breakthrough_request_response(
			true, true, false, false, evaluation, {}
		)

	var result_snapshot := _attempt_breakthrough_snapshot()
	if result_snapshot.is_empty():
		result_snapshot = {
			"status": "technical_failure",
			"error": REASON_INVALID_BREAKTHROUGH_DEPENDENCY,
			"evaluation": evaluation.duplicate(true),
		}
	var outcome := _apply_breakthrough_result(result_snapshot, false)
	return _breakthrough_request_response(
		bool(outcome.get("success", false)),
		false,
		not defer_to_boundary,
		false,
		evaluation,
		result_snapshot,
	)


func debug_set_stage(stage_number: int) -> bool:
	if (
		_is_advancing
		or has_active_battle()
		or _current_combat_engine != null
		or _state.phase == BattleSessionStateScript.PHASE_BATTLE
		or _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP
		or _state.phase not in [
			BattleSessionStateScript.PHASE_IDLE,
			BattleSessionStateScript.PHASE_INTERMISSION,
			BattleSessionStateScript.PHASE_REVIVE,
		]
	):
		return false
	var stage := _get_stage(stage_number)
	if (
		not _valid_stage(stage, stage_number)
		or not _is_debug_stage_progression_consistent(stage_number, stage)
	):
		return false

	var previous_pending_challenge := int(_state.pending_challenge_stage)
	_state.pending_challenge_stage = 0
	_state.pending_route.clear()
	_state.active_progression_challenge_return.clear()
	_boss_fallback_pending = false
	if _state.phase in [
		BattleSessionStateScript.PHASE_INTERMISSION,
		BattleSessionStateScript.PHASE_REVIVE,
	]:
		_next_encounter_stage_number = stage_number
	else:
		_next_encounter_stage_number = 0
	_change_current_stage(stage_number, "debug_override")
	_state.append_event(
		"debug_stage_overridden",
		{
			"stage_number": stage_number,
			"phase": _state.phase,
			"cleared_pending_challenge": previous_pending_challenge > 0,
		},
	)
	return true


func can_debug_mutate_progression() -> bool:
	return (
		not _is_advancing
		and not has_active_battle()
		and _current_combat_engine == null
		and _state.phase in [
			BattleSessionStateScript.PHASE_IDLE,
			BattleSessionStateScript.PHASE_INTERMISSION,
			BattleSessionStateScript.PHASE_REVIVE,
		]
	)


func debug_set_session_seed(seed_value: int) -> bool:
	if _is_advancing:
		return false
	_session_rng = GameRNGScript.new(seed_value)
	return true


func drain_pending_combat_events() -> Array[Dictionary]:
	var drained: Array[Dictionary] = []
	for envelope in _pending_combat_events:
		drained.append(envelope.duplicate(true))
	_pending_combat_events.clear()
	return drained


func can_request_profession_change() -> bool:
	if _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP:
		return false
	if _state.phase == BattleSessionStateScript.PHASE_BATTLE:
		if not has_active_battle() or _active_encounter_metadata.is_empty():
			return false
		return String(
			_active_encounter_metadata.get("enemy_type_id", "")
		) in [ENEMY_TYPE_NORMAL, ENEMY_TYPE_ELITE]
	return _state.phase in [
		BattleSessionStateScript.PHASE_IDLE,
		BattleSessionStateScript.PHASE_INTERMISSION,
		BattleSessionStateScript.PHASE_REVIVE,
	]


func request_profession_change(profession_id: String) -> bool:
	if (
		not can_request_profession_change()
		or not _profession_exists(profession_id)
		or not _object_has_method(_character_state, "switch_profession")
	):
		return false
	var previous_profession_id := String(_character_state.get("profession_id"))
	if profession_id == previous_profession_id:
		return false
	var current_battle_unchanged: bool = (
		_state.phase == BattleSessionStateScript.PHASE_BATTLE
	)
	if not bool(_character_state.call("switch_profession", profession_id)):
		return false
	_state.append_event(
		"profession_changed",
		{
			"previous_profession_id": previous_profession_id,
			"new_profession_id": profession_id,
			"applies_next_encounter": true,
			"current_battle_unchanged": current_battle_unchanged,
		},
	)
	return true


func request_farming_selection(stage_number: int) -> Dictionary:
	if _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP:
		return _routing_request_response(
			REQUEST_STATUS_TECHNICAL_FAILURE,
			_state.technical_stop_reason,
		)
	if stage_number < 0:
		return _routing_request_response(
			REQUEST_STATUS_GAMEPLAY_REJECTION,
			REQUEST_ERROR_INVALID_FARMING_SELECTION,
		)

	var candidate_progression := _state.progression_snapshot()
	candidate_progression["selected_farming_stage_number"] = stage_number
	var resolver = FarmingStageResolverScript.new()
	var resolved: Dictionary = resolver.resolve(
		candidate_progression, _stage_repository
	)
	if not bool(resolved.get("success", false)):
		var status := REQUEST_STATUS_TECHNICAL_FAILURE
		if String(resolved.get("error", "")) == FarmingStageResolverScript.ERROR_INVALID_STAGE:
			status = REQUEST_STATUS_GAMEPLAY_REJECTION
		return _routing_request_response(
			status,
			REQUEST_ERROR_INVALID_FARMING_SELECTION,
		)
	if int(_state.selected_farming_stage_number) == stage_number:
		return _routing_request_response(REQUEST_STATUS_NO_OP)
	if (
		_state.online_activity_mode == FarmingStageResolverScript.MODE_FARMING
		and not bool(resolved.get("has_stage", false))
	):
		return _routing_request_response(
			REQUEST_STATUS_TECHNICAL_FAILURE,
			REQUEST_ERROR_INVALID_PROGRESSION_STATE,
		)

	var previous_stage_number := int(_state.selected_farming_stage_number)
	_state.selected_farming_stage_number = stage_number
	_state.append_event(
		"farming_selection_changed",
		{
			"previous_stage_number": previous_stage_number,
			"selected_stage_number": stage_number,
			"resolved_stage_number": int(resolved.get("stage_number", 0)),
			"source": String(resolved.get("source", "")),
			"applies_next_encounter": true,
			"current_battle_unchanged": has_active_battle(),
		},
	)
	var pending_route_changed := false
	if _state.online_activity_mode == FarmingStageResolverScript.MODE_FARMING:
		pending_route_changed = _replace_pending_route(
			ROUTE_KIND_FARMING,
			int(resolved["stage_number"]),
			"farming_selection",
		)
	return _routing_request_response(
		REQUEST_STATUS_ACCEPTED,
		"",
		true,
		pending_route_changed,
	)


func request_go_farming() -> Dictionary:
	if _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP:
		return _routing_request_response(
			REQUEST_STATUS_TECHNICAL_FAILURE,
			_state.technical_stop_reason,
		)
	var resolver = FarmingStageResolverScript.new()
	var resolved: Dictionary = resolver.resolve(
		_state.progression_snapshot(), _stage_repository
	)
	if not bool(resolved.get("success", false)):
		return _routing_request_response(
			REQUEST_STATUS_TECHNICAL_FAILURE,
			REQUEST_ERROR_INVALID_PROGRESSION_STATE,
		)
	if not bool(resolved.get("has_stage", false)):
		return _routing_request_response(
			REQUEST_STATUS_GAMEPLAY_REJECTION,
			REQUEST_ERROR_NO_FARMING_STAGE,
		)

	var target_stage_number := int(resolved["stage_number"])
	var desired_route := _pending_route_value(
		ROUTE_KIND_FARMING, target_stage_number
	)
	var mode_changed: bool = (
		_state.online_activity_mode != FarmingStageResolverScript.MODE_FARMING
	)
	if not mode_changed and _state.pending_route == desired_route:
		return _routing_request_response(REQUEST_STATUS_NO_OP)
	if mode_changed:
		_change_online_activity_mode(
			FarmingStageResolverScript.MODE_FARMING,
			"go_farming",
		)
	var pending_route_changed := _replace_pending_route(
		ROUTE_KIND_FARMING,
		target_stage_number,
		"go_farming",
	)
	return _routing_request_response(
		REQUEST_STATUS_ACCEPTED,
		"",
		mode_changed,
		pending_route_changed,
	)


func request_continue_progression() -> Dictionary:
	if _state.phase == BattleSessionStateScript.PHASE_TECHNICAL_STOP:
		return _routing_request_response(
			REQUEST_STATUS_TECHNICAL_FAILURE,
			_state.technical_stop_reason,
		)
	if _state.progression_complete:
		return _routing_request_response(
			REQUEST_STATUS_GAMEPLAY_REJECTION,
			REQUEST_ERROR_PROGRESSION_COMPLETE,
		)
	var target_stage_number := int(_state.highest_cleared_stage) + 1
	var target_stage := _get_stage(target_stage_number)
	if not _valid_stage(target_stage, target_stage_number):
		return _routing_request_response(
			REQUEST_STATUS_GAMEPLAY_REJECTION,
			REQUEST_ERROR_PROGRESSION_TARGET_UNAVAILABLE,
		)
	if (
		_state.online_activity_mode == FarmingStageResolverScript.MODE_PROGRESSION
		and String(_state.pending_route.get("kind", ""))
		== ROUTE_KIND_PROGRESSION
		and int(_state.pending_route.get("target_stage_number", 0))
		== target_stage_number
	):
		return _routing_request_response(REQUEST_STATUS_NO_OP)

	var return_farming_stage_number := 0
	if _state.online_activity_mode == FarmingStageResolverScript.MODE_FARMING:
		var resolver = FarmingStageResolverScript.new()
		var resolved_farming: Dictionary = resolver.resolve(
			_state.progression_snapshot(), _stage_repository
		)
		if (
			not bool(resolved_farming.get("success", false))
			or not bool(resolved_farming.get("has_stage", false))
		):
			return _routing_request_response(
				REQUEST_STATUS_TECHNICAL_FAILURE,
				REQUEST_ERROR_INVALID_PROGRESSION_STATE,
			)
		return_farming_stage_number = int(resolved_farming["stage_number"])

	var desired_route := _pending_route_value(
		ROUTE_KIND_PROGRESSION,
		target_stage_number,
		return_farming_stage_number,
	)
	var mode_changed: bool = (
		_state.online_activity_mode != FarmingStageResolverScript.MODE_PROGRESSION
	)
	if not mode_changed and _state.pending_route == desired_route:
		return _routing_request_response(REQUEST_STATUS_NO_OP)
	if mode_changed:
		_change_online_activity_mode(
			FarmingStageResolverScript.MODE_PROGRESSION,
			"continue_progression",
		)
	var pending_route_changed := _replace_pending_route(
		ROUTE_KIND_PROGRESSION,
		target_stage_number,
		"continue_progression",
		return_farming_stage_number,
	)
	return _routing_request_response(
		REQUEST_STATUS_ACCEPTED,
		"",
		mode_changed,
		pending_route_changed,
	)


func _change_online_activity_mode(next_mode: String, source: String) -> void:
	var previous_mode := String(_state.online_activity_mode)
	if previous_mode == next_mode:
		return
	_state.online_activity_mode = next_mode
	_state.append_event(
		"online_activity_mode_changed",
		{
			"previous_mode": previous_mode,
			"online_activity_mode": next_mode,
			"source": source,
			"applies_next_encounter": true,
			"current_battle_unchanged": has_active_battle(),
		},
	)


func _replace_pending_route(
	route_kind: String,
	target_stage_number: int,
	source: String,
	return_farming_stage_number: int = 0
) -> bool:
	var next_route := _pending_route_value(
		route_kind,
		target_stage_number,
		return_farming_stage_number,
	)
	if _state.pending_route == next_route:
		return false
	var previous_route: Dictionary = _state.pending_route.duplicate(true)
	_state.pending_challenge_stage = 0
	_state.pending_route = next_route
	_state.append_event(
		"route_requested",
		{
			"route_kind": route_kind,
			"target_stage_number": target_stage_number,
			"return_farming_stage_number": int(
				next_route["return_farming_stage_number"]
			),
			"source": source,
			"previous_route": previous_route,
			"applies_next_encounter": true,
			"current_battle_unchanged": has_active_battle(),
		},
	)
	return true


static func _pending_route_value(
	route_kind: String,
	target_stage_number: int,
	return_farming_stage_number: int = 0
) -> Dictionary:
	return {
		"kind": route_kind,
		"target_stage_number": target_stage_number,
		"return_farming_stage_number": return_farming_stage_number,
	}


func _routing_request_response(
	status: String,
	error: String = "",
	long_term_changed: bool = false,
	pending_route_changed: bool = false
) -> Dictionary:
	return {
		"status": status,
		"accepted": status in [REQUEST_STATUS_ACCEPTED, REQUEST_STATUS_NO_OP],
		"gameplay_rejection": status == REQUEST_STATUS_GAMEPLAY_REJECTION,
		"technical_failure": status == REQUEST_STATUS_TECHNICAL_FAILURE,
		"idempotent": status == REQUEST_STATUS_NO_OP,
		"error": error,
		"long_term_changed": long_term_changed,
		"pending_route_changed": pending_route_changed,
		"selected_farming_stage_number": int(
			_state.selected_farming_stage_number
		),
		"online_activity_mode": String(_state.online_activity_mode),
		"pending_route": _state.pending_route.duplicate(true),
	}


func continue_challenge() -> bool:
	if not _state.progression_blocked_by_boss:
		return false
	var target_stage_number: int = int(_state.highest_cleared_stage) + 1
	var target_stage := _get_stage(target_stage_number)
	if (
		not _valid_stage(target_stage, target_stage_number)
		or String(target_stage.get("enemy_type_id", "")) != ENEMY_TYPE_BOSS
	):
		return false
	if (
		_state.pending_challenge_stage == target_stage_number
		and String(_state.pending_route.get("kind", ""))
		== ROUTE_KIND_PROGRESSION
	):
		return true
	if _state.pending_challenge_stage != 0:
		_state.pending_challenge_stage = 0
	var response := request_continue_progression()
	if not bool(response.get("accepted", false)):
		return false
	_state.pending_challenge_stage = target_stage_number
	_state.append_event(
		"challenge_requested", {"stage_number": target_stage_number}
	)
	return true


func _process_pending_breakthrough_boundary() -> bool:
	if _state.pending_breakthrough.is_empty():
		return true
	if not _valid_breakthrough_dependencies():
		var dependency_failure := {
			"status": "technical_failure",
			"error": REASON_INVALID_BREAKTHROUGH_DEPENDENCY,
			"evaluation": {},
		}
		_apply_breakthrough_result(dependency_failure, true)
		return false

	var boundary_evaluation := evaluate_breakthrough()
	if boundary_evaluation.is_empty():
		var evaluation_failure := {
			"status": "technical_failure",
			"error": REASON_INVALID_BREAKTHROUGH_DEPENDENCY,
			"evaluation": {},
		}
		_apply_breakthrough_result(evaluation_failure, true)
		return false
	var result_snapshot := _attempt_breakthrough_snapshot()
	if result_snapshot.is_empty():
		result_snapshot = {
			"status": "technical_failure",
			"error": REASON_INVALID_BREAKTHROUGH_DEPENDENCY,
			"evaluation": boundary_evaluation.duplicate(true),
		}
	var outcome := _apply_breakthrough_result(result_snapshot, true)
	return not bool(outcome.get("technical_failure", true))


func _attempt_breakthrough_snapshot() -> Dictionary:
	if not _valid_breakthrough_dependencies():
		return {}
	var result = _breakthrough_service.call(
		"attempt_breakthrough", _character_state, _resource_wallet
	)
	if not _object_has_method(result, "to_dictionary"):
		return {}
	return _dictionary_copy(result.call("to_dictionary"))


func _apply_breakthrough_result(
	result_snapshot: Dictionary,
	from_pending_boundary: bool
) -> Dictionary:
	var status := String(result_snapshot.get("status", ""))
	if (
		status not in ["success", "gameplay_rejection", "technical_failure"]
		or typeof(result_snapshot.get("evaluation")) != TYPE_DICTIONARY
	):
		result_snapshot = {
			"status": "technical_failure",
			"error": REASON_INVALID_BREAKTHROUGH_DEPENDENCY,
			"evaluation": {},
		}
		status = "technical_failure"
	_state.last_breakthrough_result = result_snapshot.duplicate(true)
	if status == "success":
		if from_pending_boundary:
			_state.pending_breakthrough = {}
		_append_breakthrough_succeeded_event(result_snapshot)
		return {
			"success": true,
			"gameplay_rejection": false,
			"technical_failure": false,
		}
	if status == "gameplay_rejection":
		if from_pending_boundary:
			_state.pending_breakthrough = {}
		_append_breakthrough_rejected_event(result_snapshot, false)
		return {
			"success": false,
			"gameplay_rejection": true,
			"technical_failure": false,
		}
	_append_breakthrough_rejected_event(
		result_snapshot,
		from_pending_boundary and not _state.pending_breakthrough.is_empty(),
	)
	_enter_technical_stop(REASON_BREAKTHROUGH_FAILED)
	return {
		"success": false,
		"gameplay_rejection": false,
		"technical_failure": true,
	}


func _append_breakthrough_succeeded_event(result_snapshot: Dictionary) -> void:
	var evaluation := _dictionary_copy(result_snapshot.get("evaluation"))
	_state.append_event(
		"breakthrough_succeeded",
		{
			"kind": String(evaluation.get("breakthrough_kind", "")),
			"source_global_layer": int(evaluation.get("source_global_layer", 0)),
			"target_global_layer": int(evaluation.get("target_global_layer", 0)),
			"source_major_realm": String(evaluation.get("source_major_realm", "")),
			"source_minor_layer": int(evaluation.get("source_minor_layer", 0)),
			"target_major_realm": String(evaluation.get("target_major_realm", "")),
			"target_minor_layer": int(evaluation.get("target_minor_layer", 0)),
			"cultivation_spent": int(result_snapshot.get("cultivation_spent", 0)),
			"cultivation_after": int(result_snapshot.get("cultivation_after", 0)),
			"materials_spent": _dictionary_copy(result_snapshot.get("materials_spent")),
			"readiness_before": int(evaluation.get("readiness_percent", 0)),
			"result": result_snapshot.duplicate(true),
		},
	)


func _append_breakthrough_rejected_event(
	result_snapshot: Dictionary,
	pending_retained: bool
) -> void:
	var evaluation := _dictionary_copy(result_snapshot.get("evaluation"))
	var blockers_value: Variant = evaluation.get("blockers", [])
	var blockers: Array = (
		(blockers_value as Array).duplicate(true)
		if typeof(blockers_value) == TYPE_ARRAY
		else []
	)
	_state.append_event(
		"breakthrough_rejected",
		{
			"status": String(result_snapshot.get("status", "")),
			"error": String(result_snapshot.get("error", "")),
			"blockers": blockers,
			"evaluation": evaluation,
			"result": result_snapshot.duplicate(true),
			"pending_retained": pending_retained,
		},
	)


static func _breakthrough_request_response(
	accepted: bool,
	pending: bool,
	immediate: bool,
	idempotent: bool,
	evaluation: Dictionary,
	result: Dictionary
) -> Dictionary:
	return {
		"accepted": accepted,
		"pending": pending,
		"immediate": immediate,
		"idempotent": idempotent,
		"evaluation": evaluation.duplicate(true),
		"result": result.duplicate(true),
	}


func _start_next_encounter() -> bool:
	if not _reserve_advance_transition():
		return false
	if not _process_pending_breakthrough_boundary():
		return false
	if not _apply_next_encounter_boundary():
		return false
	return _start_encounter(false)


func _start_encounter(count_transition: bool) -> bool:
	var preflight := _build_preflight()
	var preflight_error := String(preflight.get("error", ""))
	if not preflight_error.is_empty():
		_enter_technical_stop(preflight_error)
		return false
	if count_transition and not _reserve_advance_transition():
		return false

	var battle_seed := int(_session_rng.call("next_seed"))
	_state.start_attempt_serial += 1
	_state.last_start_attempt_seed = battle_seed
	var combat_rng = _combat_rng_factory.call(battle_seed)
	if (
		typeof(combat_rng) != TYPE_OBJECT
		or combat_rng == null
		or combat_rng == _session_rng
		or not combat_rng.has_method("next_float")
	):
		_enter_technical_stop(REASON_COMBAT_RNG_CREATION_FAILED)
		return false
	var combat_engine = _combat_engine_factory.call(
		_core_stats_config.duplicate(true),
		_combat_runtime_config.duplicate(true),
		combat_rng
	)
	if not _is_usable_combat_engine(combat_engine):
		_enter_technical_stop(REASON_COMBAT_ENGINE_CREATION_FAILED)
		return false
	var accepted := bool(
		combat_engine.call(
			"start_battle",
			preflight["player_stats"],
			preflight["profession_id"],
			preflight["profession_level"],
			preflight["enemy"],
			preflight["skills"],
			preflight["active_legendary_rule_ids"],
			preflight["active_legendary_rules"]
		)
	)
	if not accepted:
		_enter_technical_stop(REASON_COMBAT_START_REJECTED)
		return false

	_current_combat_engine = combat_engine
	_current_combat_event_cursor = 0
	_state.battle_serial += 1
	_state.last_battle_seed = battle_seed
	_active_encounter_metadata = {
		"battle_serial": _state.battle_serial,
		"stage_number": int((preflight["stage"] as Dictionary)["number"]),
		"battle_seed": battle_seed,
		"enemy_type_id": String(
			(preflight["stage"] as Dictionary)["enemy_type_id"]
		),
		"profession_id_snapshot": String(preflight["profession_id"]),
		"profession_level_snapshot": int(preflight["profession_level"]),
		"profession_exp_multiplier_snapshot": float(
			preflight["profession_exp_multiplier"]
		),
		"stage_snapshot": (preflight["stage"] as Dictionary).duplicate(true),
		"skill_ids_snapshot": _skill_ids(preflight["skills"]),
		"active_legendary_rule_ids_snapshot": (
			preflight["active_legendary_rule_ids"] as Array
		).duplicate(),
	}
	_set_phase_raw(BattleSessionStateScript.PHASE_BATTLE, 0.0)
	_state.append_event(
		"encounter_started",
		{
			"stage_number": _active_encounter_metadata["stage_number"],
			"battle_serial": _active_encounter_metadata["battle_serial"],
			"battle_seed": battle_seed,
			"enemy_type_id": _active_encounter_metadata["enemy_type_id"],
			"profession_id_snapshot": _active_encounter_metadata[
				"profession_id_snapshot"
			],
			"profession_level_snapshot": _active_encounter_metadata[
				"profession_level_snapshot"
			],
			"profession_exp_multiplier_snapshot": _active_encounter_metadata[
				"profession_exp_multiplier_snapshot"
			],
		}
	)
	_drain_current_combat_events()
	return true


func _build_preflight() -> Dictionary:
	if not _valid_reward_settlement_dependency():
		return {"error": REASON_INVALID_REWARD_SETTLEMENT_DEPENDENCY}
	if (
		_character_state == null
		or _stage_repository == null
		or _enemy_factory == null
		or _skill_repository == null
		or _session_rng == null
		or not _object_has_method(_stage_repository, "get_stage")
		or not _object_has_method(_stage_repository, "get_stage_numbers")
		or not _object_has_method(_enemy_factory, "create_from_stage")
		or not _object_has_method(_skill_repository, "get_primary_skill")
		or not _object_has_method(_session_rng, "next_seed")
		or not _combat_rng_factory.is_valid()
		or not _combat_engine_factory.is_valid()
		or _core_stats_config.is_empty()
		or _professions_config.is_empty()
	):
		return {"error": REASON_MISSING_DEPENDENCIES}
	if not BalanceValidatorScript.validate_runtime_configs(
		_combat_runtime_config, _session_runtime_config
	).is_empty():
		return {"error": REASON_INVALID_RUNTIME_CONFIG}
	if not _valid_equipment_dependencies():
		return {"error": REASON_INVALID_EQUIPMENT}

	var stage := _get_stage(_state.current_stage_number)
	if not _valid_stage(stage, _state.current_stage_number):
		return {"error": REASON_INVALID_STAGE}
	var boss_mechanic_resolution := _resolve_boss_mechanic(stage)
	if not String(boss_mechanic_resolution.get("error", "")).is_empty():
		return {"error": REASON_INVALID_BOSS_MECHANIC}
	var resolved_boss_mechanic := _dictionary_copy(
		boss_mechanic_resolution.get("mechanic", {})
	)
	if (
		not _object_has_method(_character_state, "foundation_snapshot")
		or not _object_has_method(_character_state, "to_dictionary")
	):
		return {"error": REASON_INVALID_CHARACTER_STATE}
	var profession_id := String(_character_state.get("profession_id"))
	var profession_level := int(_character_state.get("profession_level"))
	var global_layer := int(_character_state.get("global_layer"))
	if (
		profession_id.is_empty()
		or profession_level <= 0
		or not _profession_exists(profession_id)
	):
		return {"error": REASON_INVALID_PROFESSION}
	var legendary_rule_resolution := _resolve_active_legendary_rules(global_layer)
	if not bool(legendary_rule_resolution.get("success", false)):
		return {"error": REASON_INVALID_LEGENDARY_RULE_SET}
	var equipment_contribution: Dictionary = {}
	if _equipment_loadout != null and _equipment_stat_aggregator != null:
		var contribution_value: Variant = _equipment_stat_aggregator.call(
			"aggregate", _equipment_loadout
		)
		if (
			typeof(contribution_value) != TYPE_DICTIONARY
			or (contribution_value as Dictionary).is_empty()
		):
			return {"error": REASON_INVALID_EQUIPMENT}
		equipment_contribution = (contribution_value as Dictionary).duplicate(true)
	var cultivation_snapshot := _cultivation_preflight_snapshot()
	if not bool(cultivation_snapshot.get("success", false)):
		return {"error": REASON_INVALID_PLAYER_STATS}
	var cultivation_contribution: Dictionary = cultivation_snapshot.get(
		"contribution", {}
	)
	var player_stats: Dictionary = StatCalculatorScript.calculate(
		_character_state,
		_core_stats_config,
		_professions_config,
		equipment_contribution,
		cultivation_contribution,
	)
	if not _valid_player_stats(player_stats):
		return {"error": REASON_INVALID_PLAYER_STATS}

	var enemy = _enemy_factory.call("create_from_stage", stage.duplicate(true))
	if not _object_has_method(enemy, "to_dictionary"):
		return {
			"error": (
				REASON_INVALID_BOSS_MECHANIC
				if String(stage.get("enemy_type_id", "")) == ENEMY_TYPE_BOSS
				else REASON_INVALID_ENEMY
			)
		}
	var enemy_snapshot := _dictionary_copy(enemy.call("to_dictionary"))
	if (
		enemy_snapshot.is_empty()
		or int(enemy_snapshot.get("stage_number", 0)) != int(stage["number"])
		or String(enemy_snapshot.get("enemy_type_id", ""))
		!= String(stage["enemy_type_id"])
		or float(enemy_snapshot.get("max_hp", 0.0)) <= 0.0
		or float(enemy_snapshot.get("current_hp", 0.0)) <= 0.0
	):
		return {"error": REASON_INVALID_ENEMY}
	var stage_enemy_type_id := String(stage.get("enemy_type_id", ""))
	if stage_enemy_type_id == ENEMY_TYPE_BOSS:
		if (
			String(enemy_snapshot.get("enemy_display_name_zh", ""))
			!= String(stage.get("enemy_display_name_zh", ""))
			or String(enemy_snapshot.get("boss_mechanic_id", ""))
			!= String(stage.get("boss_mechanic_id", ""))
			or _dictionary_copy(enemy_snapshot.get("boss_mechanic", {}))
			!= resolved_boss_mechanic
		):
			return {"error": REASON_INVALID_BOSS_MECHANIC}
	elif (
		not String(enemy_snapshot.get("boss_mechanic_id", "")).is_empty()
		or not _dictionary_copy(
			enemy_snapshot.get("boss_mechanic", {})
		).is_empty()
	):
		return {"error": REASON_INVALID_BOSS_MECHANIC}

	var skills := _resolve_active_skills(
		profession_id, global_layer
	)
	if skills.is_empty():
		return {"error": REASON_INVALID_SKILL}
	return {
		"stage": stage,
		"player_stats": player_stats,
		"profession_id": profession_id,
		"profession_level": profession_level,
		"profession_exp_multiplier": float(
			cultivation_snapshot.get("profession_exp_multiplier", 1.0)
		),
		"enemy": enemy,
		"skills": skills,
		"active_legendary_rule_ids": (
			legendary_rule_resolution["active_rule_ids"] as Array
		).duplicate(),
		"active_legendary_rules": (
			legendary_rule_resolution["active_rules"] as Array
		).duplicate(true),
	}


func _resolve_active_legendary_rules(global_layer: int) -> Dictionary:
	if _legendary_rule_active_set_resolver == null:
		return {"success": true, "active_rule_ids": [], "active_rules": []}
	if (
		not _object_has_method(_legendary_rule_active_set_resolver, "is_valid")
		or not bool(_legendary_rule_active_set_resolver.call("is_valid"))
		or not _object_has_method(_legendary_rule_active_set_resolver, "resolve")
	):
		return {"success": false, "active_rule_ids": [], "active_rules": []}
	var resolved_value: Variant = _legendary_rule_active_set_resolver.call(
		"resolve", global_layer
	)
	if typeof(resolved_value) != TYPE_DICTIONARY:
		return {"success": false, "active_rule_ids": [], "active_rules": []}
	var resolved: Dictionary = resolved_value
	if (
		not bool(resolved.get("success", false))
		or typeof(resolved.get("active_rule_ids")) != TYPE_ARRAY
		or typeof(resolved.get("active_rules")) != TYPE_ARRAY
	):
		return {"success": false, "active_rule_ids": [], "active_rules": []}
	var active_rule_ids: Array[String] = []
	var active_rules: Array[Dictionary] = []
	var seen: Dictionary = {}
	var resolved_ids: Array = resolved["active_rule_ids"]
	var resolved_rules: Array = resolved["active_rules"]
	if resolved_ids.size() != resolved_rules.size():
		return {"success": false, "active_rule_ids": [], "active_rules": []}
	for index in range(resolved_ids.size()):
		var id_value: Variant = resolved_ids[index]
		if typeof(id_value) != TYPE_STRING:
			return {"success": false, "active_rule_ids": [], "active_rules": []}
		var rule_id := String(id_value)
		var rule_value: Variant = resolved_rules[index]
		if (
			rule_id.is_empty()
			or seen.has(rule_id)
			or typeof(rule_value) != TYPE_DICTIONARY
			or String((rule_value as Dictionary).get("id", "")) != rule_id
		):
			return {"success": false, "active_rule_ids": [], "active_rules": []}
		seen[rule_id] = true
		active_rule_ids.append(rule_id)
		active_rules.append((rule_value as Dictionary).duplicate(true))
	return {
		"success": true,
		"active_rule_ids": active_rule_ids,
		"active_rules": active_rules,
	}


func _resolve_active_skills(
	profession_id: String, global_layer: int
) -> Array[Dictionary]:
	if _active_skill_resolver != null:
		if (
			not _object_has_method(_active_skill_resolver, "is_valid")
			or not bool(_active_skill_resolver.call("is_valid"))
			or not _object_has_method(_active_skill_resolver, "resolve")
		):
			return []
		var resolved_value: Variant = _active_skill_resolver.call(
			"resolve", profession_id, global_layer
		)
		if typeof(resolved_value) != TYPE_ARRAY:
			return []
		var resolved: Array[Dictionary] = []
		for skill_value in resolved_value as Array:
			if typeof(skill_value) != TYPE_DICTIONARY:
				return []
			var skill: Dictionary = (skill_value as Dictionary).duplicate(true)
			if (
				String(skill.get("id", "")).is_empty()
				or String(skill.get("profession_id", "")) != profession_id
			):
				return []
			resolved.append(skill)
		return resolved
	var primary := _dictionary_copy(
		_skill_repository.call("get_primary_skill", profession_id)
	)
	if (
		primary.is_empty()
		or String(primary.get("id", "")).is_empty()
		or String(primary.get("profession_id", "")) != profession_id
	):
		return []
	return [primary]


func _cultivation_preflight_snapshot() -> Dictionary:
	if _cultivation_state == null and _cultivation_contribution_calculator == null:
		return {
			"success": true,
			"contribution": {},
			"profession_exp_multiplier": 1.0,
		}
	if (
		not _object_has_method(_cultivation_state, "to_dictionary")
		or not _object_has_method(_cultivation_contribution_calculator, "calculate")
		or not _object_has_method(
			_cultivation_contribution_calculator, "profession_exp_multiplier"
		)
	):
		return {"success": false}
	var cultivation_value: Variant = _cultivation_state.call("to_dictionary")
	if typeof(cultivation_value) != TYPE_DICTIONARY:
		return {"success": false}
	var cultivation: Dictionary = (cultivation_value as Dictionary).duplicate(true)
	var contribution_value: Variant = _cultivation_contribution_calculator.call(
		"calculate", cultivation
	)
	var profession_multiplier := float(
		_cultivation_contribution_calculator.call(
			"profession_exp_multiplier", cultivation
		)
	)
	if (
		typeof(contribution_value) != TYPE_DICTIONARY
		or (contribution_value as Dictionary).is_empty()
		or not is_finite(profession_multiplier)
		or profession_multiplier <= 0.0
	):
		return {"success": false}
	return {
		"success": true,
		"contribution": (contribution_value as Dictionary).duplicate(true),
		"profession_exp_multiplier": profession_multiplier,
	}


func _advance_current_battle(delta_seconds: float) -> float:
	if _current_combat_engine == null:
		_enter_technical_stop(REASON_COMBAT_ENGINE_CREATION_FAILED)
		return 0.0
	var before_state := get_current_combat_state()
	var before_time := float(before_state.get("simulation_time", 0.0))
	_current_combat_engine.call("advance", delta_seconds)
	var after_state := get_current_combat_state()
	var after_time := float(after_state.get("simulation_time", before_time))
	var consumed := clampf(after_time - before_time, 0.0, delta_seconds)
	_state.session_time += consumed
	_drain_current_combat_events()
	if bool(_current_combat_engine.call("is_finished")):
		_finish_current_battle()
	return consumed


func _finish_current_battle() -> void:
	_drain_current_combat_events()
	var encounter_metadata := _active_encounter_metadata.duplicate(true)
	var result = _current_combat_engine.call("get_result")
	if not _object_has_method(result, "to_dictionary"):
		_enter_technical_stop(REASON_COMBAT_RESULT_MISSING)
		return
	var result_dictionary := _dictionary_copy(result.call("to_dictionary"))
	_state.last_combat_result = result_dictionary.duplicate(true)
	_state.append_event(
		"battle_finished",
		{
			"stage_number": encounter_metadata.get("stage_number", 0),
			"battle_serial": encounter_metadata.get("battle_serial", 0),
			"battle_seed": encounter_metadata.get("battle_seed", 0),
			"outcome": result_dictionary.get("outcome", ""),
			"termination_reason": result_dictionary.get("termination_reason", ""),
			"duration_seconds": result_dictionary.get("duration_seconds", 0.0),
		}
	)
	_clear_active_combat_engine()
	match String(result_dictionary.get("outcome", "")):
		"victory":
			_handle_victory(encounter_metadata)
		"defeat":
			_handle_defeat(encounter_metadata)
		"timeout":
			_enter_technical_stop(
				String(result_dictionary.get("termination_reason", ""))
			)
		_:
			_enter_technical_stop(REASON_UNSUPPORTED_COMBAT_OUTCOME)


func _handle_victory(encounter_metadata: Dictionary) -> void:
	var stage_number := int(encounter_metadata.get("stage_number", 0))
	var enemy_type_id := String(encounter_metadata.get("enemy_type_id", ""))
	var profession_id_snapshot := String(
		encounter_metadata.get("profession_id_snapshot", "")
	)
	var profession_level_snapshot := int(
		encounter_metadata.get("profession_level_snapshot", 0)
	)
	var profession_exp_multiplier_snapshot := float(
		encounter_metadata.get("profession_exp_multiplier_snapshot", 0.0)
	)
	var stage_snapshot := _dictionary_copy(
		encounter_metadata.get("stage_snapshot")
	)
	if (
		not _is_supported_enemy_type(enemy_type_id)
		or profession_id_snapshot.is_empty()
		or profession_level_snapshot <= 0
		or not is_finite(profession_exp_multiplier_snapshot)
		or profession_exp_multiplier_snapshot <= 0.0
		or not _valid_stage(stage_snapshot, stage_number)
		or String(stage_snapshot.get("enemy_type_id", "")) != enemy_type_id
	):
		_enter_technical_stop(REASON_INVALID_STAGE)
		return

	var first_progression_clear: bool = (
		stage_number == int(_state.highest_cleared_stage) + 1
	)
	var final_stage_number := _get_final_stage_number()
	if final_stage_number <= 0:
		_enter_technical_stop(REASON_INVALID_STAGE)
		return

	var reward_context = VictoryRewardContextScript.new(
		int(encounter_metadata.get("battle_serial", 0)),
		stage_number,
		enemy_type_id,
		first_progression_clear,
		profession_id_snapshot,
		profession_level_snapshot,
		stage_snapshot,
		profession_exp_multiplier_snapshot,
	)
	var settlement_result = _reward_settlement_service.call(
		"settle_victory", _character_state, reward_context
	)
	if (
		not _object_has_method(settlement_result, "is_success")
		or not _object_has_method(settlement_result, "to_dictionary")
		or not bool(settlement_result.call("is_success"))
	):
		_enter_technical_stop(REASON_REWARD_SETTLEMENT_FAILED)
		return
	var settlement_snapshot := _dictionary_copy(
		settlement_result.call("to_dictionary")
	)
	if not _valid_settlement_snapshot(
		settlement_snapshot,
		encounter_metadata,
		first_progression_clear,
	):
		_enter_technical_stop(REASON_REWARD_SETTLEMENT_FAILED)
		return
	_state.last_reward_settlement = settlement_snapshot.duplicate(true)
	_append_reward_events(settlement_snapshot)
	if _is_active_progression_challenge(stage_number):
		_state.active_progression_challenge_return.clear()
		_state.append_event(
			"progression_challenge_succeeded",
			{"stage_number": stage_number},
		)

	if enemy_type_id == ENEMY_TYPE_BOSS:
		_state.boss_failure_stage = 0
		_state.consecutive_boss_failures = 0

	if first_progression_clear:
		_state.highest_cleared_stage = stage_number
		if enemy_type_id == ENEMY_TYPE_NORMAL:
			_state.highest_stable_normal_stage = stage_number
		_state.append_event(
			"stage_cleared",
			{
				"stage_number": stage_number,
				"enemy_type_id": enemy_type_id,
			},
		)
		if stage_number == final_stage_number:
			_state.progression_complete = true
			_state.append_event(
				"progression_completed", {"stage_number": stage_number}
			)
			_schedule_next_encounter(stage_number)
		else:
			_schedule_next_encounter(stage_number + 1)
	else:
		_schedule_next_encounter(stage_number)

	_transition_to_timer_phase(
		BattleSessionStateScript.PHASE_INTERMISSION,
		float(
			_session_runtime_config.get("encounter_transition_seconds", 0.0)
		),
	)


func _append_reward_events(settlement_snapshot: Dictionary) -> void:
	_state.append_event("reward_settled", settlement_snapshot)
	var battle_serial := int(settlement_snapshot.get("battle_serial", 0))
	var stage_number := int(settlement_snapshot.get("stage_number", 0))
	var character_progression := _dictionary_copy(
		settlement_snapshot.get("character_progression")
	)
	var character_levels_gained := int(
		character_progression.get("character_levels_gained", 0)
	)
	if character_levels_gained > 0:
		_state.append_event(
			"character_level_changed",
			{
				"battle_serial": battle_serial,
				"stage_number": stage_number,
				"level_before": int(
					character_progression.get("character_level_before", 0)
				),
				"level_after": int(
					character_progression.get("character_level_after", 0)
				),
				"levels_gained": character_levels_gained,
			},
		)

	var profession_progression := _dictionary_copy(
		settlement_snapshot.get("profession_progression")
	)
	var profession_levels_gained := int(
		profession_progression.get("profession_levels_gained", 0)
	)
	var profession_id := String(
		profession_progression.get(
			"profession_id",
			settlement_snapshot.get("profession_id_snapshot", ""),
		)
	)
	if profession_levels_gained > 0:
		_state.append_event(
			"profession_level_changed",
			{
				"battle_serial": battle_serial,
				"stage_number": stage_number,
				"profession_id": profession_id,
				"level_before": int(
					profession_progression.get("profession_level_before", 0)
				),
				"level_after": int(
					profession_progression.get("profession_level_after", 0)
				),
				"levels_gained": profession_levels_gained,
			},
		)
	for milestone_level_value in profession_progression.get(
		"milestones_reached", []
	):
		_state.append_event(
			"profession_milestone_reached",
			{
				"battle_serial": battle_serial,
				"stage_number": stage_number,
				"profession_id": profession_id,
				"milestone_level": int(milestone_level_value),
			},
		)


func _valid_settlement_snapshot(
	settlement_snapshot: Dictionary,
	encounter_metadata: Dictionary,
	first_progression_clear: bool
) -> bool:
	return (
		not settlement_snapshot.is_empty()
		and bool(settlement_snapshot.get("success", false))
		and String(settlement_snapshot.get("error", "")).is_empty()
		and int(settlement_snapshot.get("battle_serial", 0))
		== int(encounter_metadata.get("battle_serial", 0))
		and int(settlement_snapshot.get("stage_number", 0))
		== int(encounter_metadata.get("stage_number", 0))
		and String(settlement_snapshot.get("enemy_type_id", ""))
		== String(encounter_metadata.get("enemy_type_id", ""))
		and bool(settlement_snapshot.get("first_progression_clear", false))
		== first_progression_clear
		and String(settlement_snapshot.get("profession_id_snapshot", ""))
		== String(encounter_metadata.get("profession_id_snapshot", ""))
		and int(settlement_snapshot.get("profession_level_snapshot", 0))
		== int(encounter_metadata.get("profession_level_snapshot", 0))
		and typeof(settlement_snapshot.get("grant")) == TYPE_DICTIONARY
		and typeof(settlement_snapshot.get("character_progression"))
		== TYPE_DICTIONARY
		and typeof(settlement_snapshot.get("profession_progression"))
		== TYPE_DICTIONARY
	)


func _handle_defeat(encounter_metadata: Dictionary) -> void:
	var stage_number := int(encounter_metadata.get("stage_number", 0))
	var enemy_type_id := String(encounter_metadata.get("enemy_type_id", ""))
	if not _is_supported_enemy_type(enemy_type_id):
		_enter_technical_stop(REASON_INVALID_STAGE)
		return

	if _is_active_progression_challenge(stage_number):
		_schedule_next_encounter(stage_number)
		_state.append_event(
			"progression_challenge_return_scheduled",
			{
				"challenge_stage_number": stage_number,
				"return_farming_stage_number": int(
					_state.active_progression_challenge_return.get(
						"return_farming_stage_number", 0
					)
				),
			},
		)
	elif enemy_type_id == ENEMY_TYPE_BOSS:
		if _state.boss_failure_stage != stage_number:
			_state.boss_failure_stage = stage_number
			_state.consecutive_boss_failures = 0
		_state.consecutive_boss_failures += 1
		_state.append_event(
			"boss_failure_recorded",
			{
				"stage_number": stage_number,
				"consecutive_failures": _state.consecutive_boss_failures,
			},
		)
		var fallback_threshold := int(
			_session_runtime_config.get("boss_failures_before_fallback", 0)
		)
		if _state.consecutive_boss_failures >= fallback_threshold:
			_schedule_next_encounter(stage_number, true)
			_state.append_event(
				"boss_fallback_scheduled",
				{
					"boss_stage_number": stage_number,
					"fallback_stage_number": 0,
					"resolved_at_boundary": true,
				},
			)
		else:
			_schedule_next_encounter(stage_number)
	else:
		_schedule_next_encounter(stage_number)

	_transition_to_timer_phase(
		BattleSessionStateScript.PHASE_REVIVE,
		float(_session_runtime_config.get("revive_delay_seconds", 0.0)),
	)


func _schedule_next_encounter(
	stage_number: int, boss_fallback: bool = false
) -> void:
	_next_encounter_stage_number = stage_number
	_boss_fallback_pending = boss_fallback


func _apply_next_encounter_boundary() -> bool:
	if not _state.pending_route.is_empty():
		return _apply_pending_explicit_route()
	if _is_failed_active_progression_challenge():
		return _apply_progression_challenge_return()

	if _next_encounter_stage_number <= 0:
		return true
	if _boss_fallback_pending:
		return _apply_boss_fallback()
	var next_stage_number := _next_encounter_stage_number
	var next_stage := _get_stage(next_stage_number)
	if not _valid_stage(next_stage, next_stage_number):
		_enter_technical_stop(REASON_INVALID_STAGE)
		return false

	_change_current_stage(next_stage_number, "scheduled")
	_clear_scheduled_route()
	return true


func _apply_pending_explicit_route() -> bool:
	var route: Dictionary = _state.pending_route.duplicate(true)
	if route.size() != 3:
		_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
		return false
	var route_kind := String(route.get("kind", ""))
	var request_target_stage_number := int(route.get("target_stage_number", 0))
	var return_farming_stage_number := int(
		route.get("return_farming_stage_number", 0)
	)
	var target_stage_number := 0
	var legacy_challenge: bool = (
		route_kind == ROUTE_KIND_PROGRESSION
		and int(_state.pending_challenge_stage)
		== request_target_stage_number
	)

	if route_kind == ROUTE_KIND_FARMING:
		var resolver = FarmingStageResolverScript.new()
		var resolved: Dictionary = resolver.resolve(
			_state.progression_snapshot(), _stage_repository
		)
		if (
			not bool(resolved.get("success", false))
			or not bool(resolved.get("has_stage", false))
		):
			_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
			return false
		target_stage_number = int(resolved["stage_number"])
		var farming_stage := _get_stage(target_stage_number)
		if (
			not _valid_stage(farming_stage, target_stage_number)
			or String(farming_stage.get("enemy_type_id", ""))
			!= ENEMY_TYPE_NORMAL
		):
			_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
			return false
		_change_online_activity_mode(
			FarmingStageResolverScript.MODE_FARMING,
			"explicit_farming_route",
		)
		_state.progression_blocked_by_boss = _is_progression_target_boss()
		_state.boss_failure_stage = 0
		_state.consecutive_boss_failures = 0
		_state.active_progression_challenge_return.clear()
		_change_current_stage(target_stage_number, "explicit_farming")
	elif route_kind == ROUTE_KIND_PROGRESSION:
		var completed_terminal_repeat := false
		if _state.progression_complete:
			completed_terminal_repeat = (
				_is_stale_completed_final_progression_route(route)
			)
		if _state.progression_complete and not completed_terminal_repeat:
			_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
			return false
		target_stage_number = (
			_get_final_stage_number()
			if completed_terminal_repeat
			else int(_state.highest_cleared_stage) + 1
		)
		var progression_stage := _get_stage(target_stage_number)
		if not _valid_stage(progression_stage, target_stage_number):
			_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
			return false
		if (
			return_farming_stage_number > 0
			and not _is_valid_captured_farming_stage(
				return_farming_stage_number
			)
		):
			_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
			return false
		_change_online_activity_mode(
			FarmingStageResolverScript.MODE_PROGRESSION,
			"explicit_progression_route",
		)
		_state.progression_blocked_by_boss = false
		_state.boss_failure_stage = 0
		_state.consecutive_boss_failures = 0
		if return_farming_stage_number > 0 and not completed_terminal_repeat:
			_state.active_progression_challenge_return = {
				"challenge_stage_number": target_stage_number,
				"return_farming_stage_number": return_farming_stage_number,
			}
		else:
			_state.active_progression_challenge_return.clear()
		_change_current_stage(target_stage_number, "explicit_progression")
	else:
		_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
		return false

	_state.pending_route.clear()
	_state.pending_challenge_stage = 0
	_clear_scheduled_route()
	_state.append_event(
		"route_applied",
		{
			"route_kind": route_kind,
			"request_target_stage_number": request_target_stage_number,
			"target_stage_number": target_stage_number,
			"return_farming_stage_number": return_farming_stage_number,
		},
	)
	if legacy_challenge:
		_state.append_event(
			"challenge_applied", {"stage_number": target_stage_number}
		)
	return true


func _is_stale_completed_final_progression_route(
	route: Dictionary
) -> bool:
	var final_stage_number := _get_final_stage_number()
	if (
		final_stage_number <= 0
		or int(route.get("target_stage_number", 0)) != final_stage_number
		or int(_state.highest_cleared_stage) != final_stage_number
		or int(_state.current_stage_number) != final_stage_number
		or _next_encounter_stage_number != final_stage_number
		or String(_state.last_combat_result.get("outcome", "")) != "victory"
	):
		return false
	var last_route_request_sequence := 0
	var matching_route_request_sequence := 0
	var completion_sequence := 0
	for event_value in _state.get_events():
		var event: Dictionary = event_value
		var payload: Dictionary = _dictionary_copy(event.get("payload"))
		if String(event.get("type", "")) == "route_requested":
			last_route_request_sequence = int(event.get("sequence", 0))
			if (
				String(payload.get("route_kind", ""))
				== ROUTE_KIND_PROGRESSION
				and int(payload.get("target_stage_number", 0))
				== final_stage_number
				and int(payload.get("return_farming_stage_number", 0))
				== int(route.get("return_farming_stage_number", 0))
			):
				matching_route_request_sequence = last_route_request_sequence
		elif (
			String(event.get("type", "")) == "progression_completed"
			and int(payload.get("stage_number", 0)) == final_stage_number
		):
			completion_sequence = int(event.get("sequence", 0))
	return (
		matching_route_request_sequence > 0
		and matching_route_request_sequence == last_route_request_sequence
		and completion_sequence > matching_route_request_sequence
	)


func _apply_progression_challenge_return() -> bool:
	var context: Dictionary = (
		_state.active_progression_challenge_return.duplicate(true)
	)
	var challenge_stage_number := int(
		context.get("challenge_stage_number", 0)
	)
	var return_stage_number := int(
		context.get("return_farming_stage_number", 0)
	)
	if (
		challenge_stage_number != int(_state.current_stage_number)
		or not _is_valid_captured_farming_stage(return_stage_number)
	):
		_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
		return false
	var challenge_stage := _get_stage(challenge_stage_number)
	_change_online_activity_mode(
		FarmingStageResolverScript.MODE_FARMING,
		"progression_challenge_defeat",
	)
	_state.progression_blocked_by_boss = (
		String(challenge_stage.get("enemy_type_id", "")) == ENEMY_TYPE_BOSS
	)
	_state.boss_failure_stage = (
		challenge_stage_number if _state.progression_blocked_by_boss else 0
	)
	_state.consecutive_boss_failures = (
		1 if _state.progression_blocked_by_boss else 0
	)
	_state.active_progression_challenge_return.clear()
	_change_current_stage(return_stage_number, "progression_challenge_return")
	_clear_scheduled_route()
	_state.append_event(
		"progression_challenge_return_applied",
		{
			"challenge_stage_number": challenge_stage_number,
			"return_farming_stage_number": return_stage_number,
		},
	)
	return true


func _apply_boss_fallback() -> bool:
	var resolver = FarmingStageResolverScript.new()
	var resolved: Dictionary = resolver.resolve(
		_state.progression_snapshot(), _stage_repository
	)
	if (
		not bool(resolved.get("success", false))
		or not bool(resolved.get("has_stage", false))
	):
		_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
		return false
	var fallback_stage_number := int(resolved["stage_number"])
	var fallback_stage := _get_stage(fallback_stage_number)
	if (
		not _valid_stage(fallback_stage, fallback_stage_number)
		or String(fallback_stage.get("enemy_type_id", ""))
		!= ENEMY_TYPE_NORMAL
	):
		_enter_technical_stop(REASON_INVALID_ROUTING_STATE)
		return false
	_change_online_activity_mode(
		FarmingStageResolverScript.MODE_FARMING,
		"boss_fallback",
	)
	_state.progression_blocked_by_boss = true
	_state.active_progression_challenge_return.clear()
	_change_current_stage(fallback_stage_number, "boss_fallback")
	_clear_scheduled_route()
	_state.append_event(
		"boss_fallback_applied",
		{
			"stage_number": fallback_stage_number,
			"source": String(resolved.get("source", "")),
		},
	)
	return true


func _is_active_progression_challenge(stage_number: int) -> bool:
	return (
		_state.active_progression_challenge_return.size() == 2
		and int(
			_state.active_progression_challenge_return.get(
				"challenge_stage_number", 0
			)
		) == stage_number
		and int(
			_state.active_progression_challenge_return.get(
				"return_farming_stage_number", 0
			)
		) > 0
	)


func _is_failed_active_progression_challenge() -> bool:
	return (
		_is_active_progression_challenge(int(_state.current_stage_number))
		and String(_state.last_combat_result.get("outcome", "")) == "defeat"
	)


func _is_valid_captured_farming_stage(stage_number: int) -> bool:
	if stage_number <= 0 or stage_number > int(_state.highest_cleared_stage):
		return false
	var stage := _get_stage(stage_number)
	return (
		_valid_stage(stage, stage_number)
		and String(stage.get("enemy_type_id", "")) == ENEMY_TYPE_NORMAL
	)


func _is_progression_target_boss() -> bool:
	if _state.progression_complete:
		return false
	var target_stage_number := int(_state.highest_cleared_stage) + 1
	var target_stage := _get_stage(target_stage_number)
	return (
		_valid_stage(target_stage, target_stage_number)
		and String(target_stage.get("enemy_type_id", "")) == ENEMY_TYPE_BOSS
	)


func _clear_scheduled_route() -> void:
	_next_encounter_stage_number = 0
	_boss_fallback_pending = false


func _change_current_stage(stage_number: int, reason: String) -> void:
	var previous_stage_number: int = int(_state.current_stage_number)
	_state.current_stage_number = stage_number
	if previous_stage_number != stage_number:
		_state.append_event(
			"stage_changed",
			{
				"from_stage_number": previous_stage_number,
				"to_stage_number": stage_number,
				"reason": reason,
			},
		)


func _transition_to_timer_phase(next_phase: String, duration_seconds: float) -> void:
	if not _reserve_advance_transition():
		return
	_set_phase_raw(next_phase, duration_seconds)


func _reserve_advance_transition() -> bool:
	if not _is_advancing:
		return true
	if _advance_transition_count >= _max_transitions_per_advance:
		_enter_technical_stop(REASON_MAX_SESSION_TRANSITIONS)
		return false
	_advance_transition_count += 1
	return true


func _set_phase_raw(next_phase: String, timer_seconds: float) -> void:
	var previous_phase: String = _state.phase
	_state.phase = next_phase
	_state.phase_time_remaining = maxf(0.0, timer_seconds)
	if previous_phase != next_phase:
		_state.append_event(
			"phase_changed",
			{
				"from_phase": previous_phase,
				"to_phase": next_phase,
				"phase_time_remaining": _state.phase_time_remaining,
			}
		)


func _enter_technical_stop(reason: String) -> void:
	_clear_active_combat_engine()
	_state.is_paused = true
	_state.technical_stop_reason = reason
	_set_phase_raw(BattleSessionStateScript.PHASE_TECHNICAL_STOP, 0.0)
	_state.append_event("technical_stop", {"reason": reason})


func _clear_active_combat_engine() -> void:
	_drain_current_combat_events()
	_current_combat_engine = null
	_current_combat_event_cursor = 0
	_active_encounter_metadata = {}
	_state.boss_bottleneck_hint_active = false


func _drain_current_combat_events() -> void:
	if (
		not _object_has_method(_current_combat_engine, "get_events_since")
		or _active_encounter_metadata.is_empty()
	):
		return
	var events_value: Variant = _current_combat_engine.call(
		"get_events_since", _current_combat_event_cursor
	)
	if typeof(events_value) != TYPE_ARRAY:
		return
	for event_value in events_value:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = (event_value as Dictionary).duplicate(true)
		var combat_sequence := int(event.get("sequence", 0))
		if combat_sequence <= _current_combat_event_cursor:
			continue
		_combat_stream_sequence += 1
		_pending_combat_events.append(
			{
				"stream_sequence": _combat_stream_sequence,
				"battle_serial": _active_encounter_metadata["battle_serial"],
				"stage_number": _active_encounter_metadata["stage_number"],
				"battle_seed": _active_encounter_metadata["battle_seed"],
				"combat_sequence": combat_sequence,
				"event": event,
			}
		)
		_current_combat_event_cursor = combat_sequence


func _profession_exists(profession_id: String) -> bool:
	for profession_value in _professions_config.get("professions", []):
		if typeof(profession_value) != TYPE_DICTIONARY:
			continue
		if String((profession_value as Dictionary).get("id", "")) == profession_id:
			return true
	return false


func _get_stage(stage_number: int) -> Dictionary:
	if not _object_has_method(_stage_repository, "get_stage"):
		return {}
	return _dictionary_copy(_stage_repository.call("get_stage", stage_number))


func _get_final_stage_number() -> int:
	if not _object_has_method(_stage_repository, "get_stage_numbers"):
		return 0
	var stage_numbers_value: Variant = _stage_repository.call("get_stage_numbers")
	if typeof(stage_numbers_value) != TYPE_ARRAY:
		return 0
	var final_stage_number := 0
	for stage_number_value in stage_numbers_value:
		var stage_number := int(stage_number_value)
		if stage_number > final_stage_number:
			final_stage_number = stage_number
	return final_stage_number


func _is_restored_boss_fallback_progression() -> bool:
	if (
		_state.progression_complete
		or String(_state.online_activity_mode) != "farming"
	):
		return false
	var current_stage_number := int(_state.current_stage_number)
	var highest_cleared_stage := int(_state.highest_cleared_stage)
	var next_uncleared_stage_number := highest_cleared_stage + 1
	var resolver = FarmingStageResolverScript.new()
	var resolved: Dictionary = resolver.resolve(
		_state.progression_snapshot(), _stage_repository
	)
	if (
		not bool(resolved.get("success", false))
		or not bool(resolved.get("has_stage", false))
		or current_stage_number != int(resolved.get("stage_number", 0))
		or current_stage_number == next_uncleared_stage_number
	):
		return false
	var current_stage := _get_stage(current_stage_number)
	var next_uncleared_stage := _get_stage(next_uncleared_stage_number)
	return (
		_valid_stage(current_stage, current_stage_number)
		and String(current_stage.get("enemy_type_id", "")) == ENEMY_TYPE_NORMAL
		and _valid_stage(next_uncleared_stage, next_uncleared_stage_number)
		and String(next_uncleared_stage.get("enemy_type_id", ""))
		== ENEMY_TYPE_BOSS
	)


func _is_debug_stage_progression_consistent(
	stage_number: int, stage: Dictionary
) -> bool:
	if _boss_fallback_pending:
		return false
	var final_stage_number := _get_final_stage_number()
	var highest_cleared := int(_state.highest_cleared_stage)
	var highest_stable_normal := int(_state.highest_stable_normal_stage)
	if (
		final_stage_number <= 0
		or highest_cleared < 0
		or highest_cleared > final_stage_number
		or highest_stable_normal < 0
		or highest_stable_normal > highest_cleared
		or (_state.progression_complete and highest_cleared != final_stage_number)
		or (highest_cleared == final_stage_number and not _state.progression_complete)
	):
		return false
	if highest_stable_normal > 0:
		var stable_stage := _get_stage(highest_stable_normal)
		if (
			not _valid_stage(stable_stage, highest_stable_normal)
			or String(stable_stage.get("enemy_type_id", ""))
			!= ENEMY_TYPE_NORMAL
		):
			return false

	var boss_failure_stage := int(_state.boss_failure_stage)
	var boss_failure_count := int(_state.consecutive_boss_failures)
	if _state.progression_blocked_by_boss:
		var blocked_boss_stage_number := highest_cleared + 1
		var blocked_boss_stage := _get_stage(blocked_boss_stage_number)
		var fallback_threshold := int(
			_session_runtime_config.get("boss_failures_before_fallback", 0)
		)
		return (
			highest_stable_normal > 0
			and stage_number == highest_stable_normal
			and String(stage.get("enemy_type_id", "")) == ENEMY_TYPE_NORMAL
			and _valid_stage(blocked_boss_stage, blocked_boss_stage_number)
			and String(blocked_boss_stage.get("enemy_type_id", ""))
			== ENEMY_TYPE_BOSS
			and boss_failure_stage == blocked_boss_stage_number
			and fallback_threshold > 0
			and boss_failure_count >= fallback_threshold
		)

	if _state.pending_challenge_stage != 0 or stage_number > highest_cleared + 1:
		return false
	if boss_failure_stage == 0 and boss_failure_count == 0:
		return true
	if boss_failure_stage <= 0 or boss_failure_count <= 0:
		return false
	var failed_boss_stage := _get_stage(boss_failure_stage)
	return (
		stage_number == boss_failure_stage
		and boss_failure_stage == highest_cleared + 1
		and _valid_stage(failed_boss_stage, boss_failure_stage)
		and String(failed_boss_stage.get("enemy_type_id", ""))
		== ENEMY_TYPE_BOSS
	)


func _valid_stage(stage: Dictionary, expected_stage_number: int) -> bool:
	if (
		stage.is_empty()
		or int(stage.get("number", 0)) != expected_stage_number
		or not _is_supported_enemy_type(String(stage.get("enemy_type_id", "")))
	):
		return false
	for stat_id in ["hp", "atk", "def"]:
		var stat_value: Variant = stage.get(stat_id)
		if not _is_number(stat_value) or float(stat_value) < 0.0:
			return false
	return float(stage.get("hp", 0.0)) > 0.0


func _resolve_boss_mechanic(stage: Dictionary) -> Dictionary:
	var enemy_type_id := String(stage.get("enemy_type_id", ""))
	if enemy_type_id != ENEMY_TYPE_BOSS:
		if stage.has("boss_mechanic_id"):
			return {"error": REASON_INVALID_BOSS_MECHANIC}
		return {"mechanic": {}}
	var mechanic_id := String(stage.get("boss_mechanic_id", ""))
	if (
		mechanic_id.is_empty()
		or String(stage.get("enemy_display_name_zh", "")).is_empty()
		or not _object_has_method(_boss_mechanic_repository, "get_mechanic")
	):
		return {"error": REASON_INVALID_BOSS_MECHANIC}
	var mechanic := _dictionary_copy(
		_boss_mechanic_repository.call("get_mechanic", mechanic_id)
	)
	if (
		mechanic.is_empty()
		or String(mechanic.get("id", "")) != mechanic_id
		or not BalanceValidatorScript.validate_boss_mechanic(
			mechanic
		).is_empty()
	):
		return {"error": REASON_INVALID_BOSS_MECHANIC}
	return {"mechanic": mechanic}


func _is_supported_enemy_type(enemy_type_id: String) -> bool:
	return enemy_type_id in [
		ENEMY_TYPE_NORMAL,
		ENEMY_TYPE_ELITE,
		ENEMY_TYPE_BOSS,
	]


func _valid_player_stats(player_stats: Dictionary) -> bool:
	for stat_id in [
		"hp",
		"atk",
		"def",
		"aps",
		"crit_rate",
		"crit_damage_multiplier",
		"penetration",
		"haste",
		"skill_damage_multiplier",
		"burn_damage_multiplier",
		"basic_attack_damage_multiplier",
		"boss_damage_multiplier",
		"full_hp_damage_multiplier",
		"low_hp_damage_multiplier",
		"low_hp_damage_activation_ratio",
		"crit_heal_max_hp_ratio",
		"crit_heal_internal_cooldown_seconds",
	]:
		var stat_value: Variant = player_stats.get(stat_id)
		if not _is_number(stat_value) or float(stat_value) < 0.0:
			return false
	return (
		float(player_stats.get("hp", 0.0)) > 0.0
		and float(player_stats.get("low_hp_damage_activation_ratio", 0.0)) <= 1.0
		and typeof(player_stats.get("profession_parameters")) == TYPE_DICTIONARY
	)


func _valid_equipment_dependencies() -> bool:
	var has_loadout := _equipment_loadout != null
	var has_aggregator := _equipment_stat_aggregator != null
	var has_enhancement_state := _slot_enhancement_state != null
	if (
		has_loadout != has_aggregator
		or has_loadout != has_enhancement_state
	):
		return false
	if not has_loadout:
		return true
	return (
		_object_has_method(_equipment_loadout, "get_items_by_slot")
		and _object_has_method(_equipment_stat_aggregator, "is_valid")
		and _object_has_method(_equipment_stat_aggregator, "aggregate")
		and _object_has_method(_equipment_stat_aggregator, "get_last_error")
		and _object_has_method(
			_equipment_stat_aggregator, "uses_slot_enhancement_state"
		)
		and _object_has_method(_slot_enhancement_state, "is_valid")
		and _object_has_method(_slot_enhancement_state, "levels_snapshot")
		and bool(_slot_enhancement_state.call("is_valid"))
		and bool(
			_equipment_stat_aggregator.call(
				"uses_slot_enhancement_state", _slot_enhancement_state
			)
		)
		and bool(_equipment_stat_aggregator.call("is_valid"))
	)


func _valid_reward_settlement_dependency() -> bool:
	return (
		typeof(_reward_settlement_service) == TYPE_OBJECT
		and _reward_settlement_service != null
		and _reward_settlement_service.get_script()
		== BattleRewardSettlementServiceScript
		and _reward_settlement_service.has_method("settle_victory")
	)


func _valid_breakthrough_dependencies() -> bool:
	return (
		typeof(_breakthrough_service) == TYPE_OBJECT
		and _breakthrough_service != null
		and _breakthrough_service.has_method("evaluate_breakthrough")
		and _breakthrough_service.has_method("attempt_breakthrough")
		and typeof(_resource_wallet) == TYPE_OBJECT
		and _resource_wallet != null
		and _resource_wallet.has_method("get_material")
		and _resource_wallet.has_method("can_apply_delta")
		and _resource_wallet.has_method("apply_delta")
		and _resource_wallet.has_method("to_dictionary")
	)


func _is_usable_combat_engine(combat_engine: Variant) -> bool:
	if typeof(combat_engine) != TYPE_OBJECT or combat_engine == null:
		return false
	for method_name in [
		"start_battle",
		"advance",
		"is_finished",
		"get_result",
		"get_state",
		"get_events_since",
	]:
		if not combat_engine.has_method(method_name):
			return false
	return true


func _create_default_combat_rng(seed_value: int):
	return GameRNGScript.new(seed_value)


func _create_default_combat_engine(
	core_stats: Dictionary, combat_runtime: Dictionary, combat_rng: RefCounted
):
	return CombatEngineScript.new(core_stats, combat_runtime, combat_rng)


static func _dictionary_copy(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _skill_ids(skills_value: Variant) -> Array[String]:
	var ids: Array[String] = []
	if typeof(skills_value) != TYPE_ARRAY:
		return ids
	for skill_value in skills_value as Array:
		if typeof(skill_value) == TYPE_DICTIONARY:
			ids.append(String((skill_value as Dictionary).get("id", "")))
	return ids


static func _is_number(value: Variant) -> bool:
	return (
		(typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT)
		and is_finite(float(value))
	)


static func _object_has_method(value: Variant, method_name: String) -> bool:
	return typeof(value) == TYPE_OBJECT and value != null and value.has_method(method_name)
