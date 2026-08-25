class_name BattleRewardSettlementService
extends RefCounted

const RewardSettlementResultScript = preload(
	"res://scripts/reward/reward_settlement_result.gd"
)
const VictoryRewardContextScript = preload(
	"res://scripts/reward/victory_reward_context.gd"
)

const ERROR_INVALID_DEPENDENCIES := "invalid_dependencies"
const ERROR_WALLET_PREFLIGHT_FAILED := "wallet_preflight_failed"
const ERROR_WALLET_COMMIT_FAILED := "wallet_commit_failed"
const ERROR_PREVIEW_COMMIT_MISMATCH := "preview_commit_mismatch"
const ERROR_INVALID_PROFESSION_EXP_MULTIPLIER := "invalid_profession_exp_multiplier"
const MAX_INTEGER := 9223372036854775807

var _resolver
var _progression_service
var _wallet


func _init(resolver = null, progression_service = null, wallet = null) -> void:
	_resolver = resolver
	_progression_service = progression_service
	_wallet = wallet


func settle_victory(character_state, context) -> RewardSettlementResultScript:
	var metadata := _context_metadata(context)
	if not _dependencies_are_valid():
		return _failure_result(
			ERROR_INVALID_DEPENDENCIES, "settlement", metadata
		)
	var wallet_before: Dictionary = _wallet.to_dictionary()
	var gold_before := int(wallet_before.get("gold", 0))

	var grant = _resolver.resolve(context)
	if grant == null:
		return _failure_result(
			_resolver.get_last_error(),
			"resolver",
			metadata,
			{},
			{},
			{},
			wallet_before,
		)
	var grant_snapshot: Dictionary = grant.to_dictionary()
	var scaled_profession_exp := _scaled_profession_exp(
		int(grant.profession_exp), float(context.profession_exp_multiplier_snapshot)
	)
	if scaled_profession_exp < 0:
		return _failure_result(
			ERROR_INVALID_PROFESSION_EXP_MULTIPLIER,
			"profession",
			metadata,
			grant_snapshot,
			{},
			{},
			wallet_before,
		)
	grant_snapshot["profession_exp"] = scaled_profession_exp

	var character_preview = _progression_service.preview_character_growth(
		character_state,
		int(grant.character_exp),
		int(grant.cultivation),
	)
	if not character_preview.is_success():
		return _failure_result(
			character_preview.error,
			"character",
			metadata,
			grant_snapshot,
			character_preview.to_dictionary(),
			{},
			wallet_before,
		)

	var profession_preview = _progression_service.preview_profession_growth(
		character_state,
		String(context.profession_id_snapshot),
		scaled_profession_exp,
	)
	if not profession_preview.is_success():
		return _failure_result(
			profession_preview.error,
			"profession",
			metadata,
			grant_snapshot,
			character_preview.to_dictionary(),
			profession_preview.to_dictionary(),
			wallet_before,
		)

	var wallet_delta := {
		"gold": int(grant.gold),
		"materials": grant.materials,
	}
	if not bool(_wallet.can_apply_delta(wallet_delta)):
		return _failure_result(
			ERROR_WALLET_PREFLIGHT_FAILED,
			"wallet",
			metadata,
			grant_snapshot,
			character_preview.to_dictionary(),
			profession_preview.to_dictionary(),
			wallet_before,
		)

	var state_before: Dictionary = _snapshot_growth_state(character_state)
	var character_result = _progression_service.apply_character_growth(
		character_state,
		int(grant.character_exp),
		int(grant.cultivation),
	)
	if not character_result.is_success():
		_restore_growth_state(character_state, state_before)
		return _failure_result(
			character_result.error,
			"character",
			metadata,
			grant_snapshot,
			character_result.to_dictionary(),
			profession_preview.to_dictionary(),
			wallet_before,
		)
	if character_result.to_dictionary() != character_preview.to_dictionary():
		_restore_growth_state(character_state, state_before)
		return _failure_result(
			ERROR_PREVIEW_COMMIT_MISMATCH,
			"character",
			metadata,
			grant_snapshot,
			character_result.to_dictionary(),
			profession_preview.to_dictionary(),
			wallet_before,
		)

	var profession_result = _progression_service.apply_profession_growth(
		character_state,
		String(context.profession_id_snapshot),
		scaled_profession_exp,
	)
	if not profession_result.is_success():
		_restore_growth_state(character_state, state_before)
		return _failure_result(
			profession_result.error,
			"profession",
			metadata,
			grant_snapshot,
			character_result.to_dictionary(),
			profession_result.to_dictionary(),
			wallet_before,
		)
	if profession_result.to_dictionary() != profession_preview.to_dictionary():
		_restore_growth_state(character_state, state_before)
		return _failure_result(
			ERROR_PREVIEW_COMMIT_MISMATCH,
			"profession",
			metadata,
			grant_snapshot,
			character_result.to_dictionary(),
			profession_result.to_dictionary(),
			wallet_before,
		)

	if not bool(_wallet.apply_delta(wallet_delta)):
		_restore_growth_state(character_state, state_before)
		return _failure_result(
			ERROR_WALLET_COMMIT_FAILED,
			"wallet",
			metadata,
			grant_snapshot,
			character_result.to_dictionary(),
			profession_result.to_dictionary(),
			wallet_before,
		)

	var wallet_after: Dictionary = _wallet.to_dictionary()
	var gold_after := int(wallet_after.get("gold", 0))
	var materials_before: Dictionary = wallet_before.get("materials", {})
	var materials_after: Dictionary = wallet_after.get("materials", {})
	return RewardSettlementResultScript.new(
		"",
		"",
		int(metadata.get("battle_serial", 0)),
		int(metadata.get("stage_number", 0)),
		String(metadata.get("enemy_type_id", "")),
		bool(metadata.get("first_progression_clear", false)),
		String(metadata.get("profession_id_snapshot", "")),
		grant_snapshot,
		character_result.to_dictionary(),
		profession_result.to_dictionary(),
		gold_before,
		gold_after,
		int(grant.gold),
		int(metadata.get("profession_level_snapshot", 0)),
		materials_before,
		materials_after,
		grant.materials,
	)


func _dependencies_are_valid() -> bool:
	return (
		typeof(_resolver) == TYPE_OBJECT
		and _resolver != null
		and _resolver.has_method("resolve")
		and _resolver.has_method("get_last_error")
		and typeof(_progression_service) == TYPE_OBJECT
		and _progression_service != null
		and _progression_service.has_method("preview_character_growth")
		and _progression_service.has_method("preview_profession_growth")
		and _progression_service.has_method("apply_character_growth")
		and _progression_service.has_method("apply_profession_growth")
		and typeof(_wallet) == TYPE_OBJECT
		and _wallet != null
		and _wallet.has_method("get_gold")
		and _wallet.has_method("can_apply_delta")
		and _wallet.has_method("apply_delta")
		and _wallet.has_method("to_dictionary")
	)


static func _context_metadata(context) -> Dictionary:
	if (
		typeof(context) != TYPE_OBJECT
		or context == null
		or context.get_script() != VictoryRewardContextScript
	):
		return {}
	return {
		"battle_serial": context.battle_serial,
		"stage_number": context.stage_number,
		"enemy_type_id": context.enemy_type_id,
		"first_progression_clear": context.first_progression_clear,
		"profession_id_snapshot": context.profession_id_snapshot,
		"profession_level_snapshot": context.profession_level_snapshot,
		"profession_exp_multiplier_snapshot": context.profession_exp_multiplier_snapshot,
	}


static func _scaled_profession_exp(base_amount: int, multiplier: float) -> int:
	if base_amount < 0 or not is_finite(multiplier) or multiplier <= 0.0:
		return -1
	var scaled := float(base_amount) * multiplier
	if not is_finite(scaled) or scaled > float(MAX_INTEGER):
		return -1
	return floori(scaled)


static func _snapshot_growth_state(character_state) -> Dictionary:
	return {
		"level": character_state.level,
		"current_exp": character_state.current_exp,
		"global_layer": character_state.global_layer,
		"major_realm": character_state.major_realm,
		"minor_layer": character_state.minor_layer,
		"cultivation": character_state.cultivation,
		"foundation_hp": character_state.foundation_hp,
		"foundation_atk": character_state.foundation_atk,
		"foundation_def": character_state.foundation_def,
		"profession_id": character_state.profession_id,
		"profession_level": character_state.profession_level,
		"profession_exp": character_state.profession_exp,
		"profession_progress": character_state.profession_progress.duplicate(true),
	}


static func _restore_growth_state(character_state, snapshot: Dictionary) -> void:
	character_state.level = int(snapshot["level"])
	character_state.current_exp = int(snapshot["current_exp"])
	character_state.global_layer = int(snapshot["global_layer"])
	character_state.major_realm = String(snapshot["major_realm"])
	character_state.minor_layer = int(snapshot["minor_layer"])
	character_state.cultivation = int(snapshot["cultivation"])
	character_state.foundation_hp = float(snapshot["foundation_hp"])
	character_state.foundation_atk = float(snapshot["foundation_atk"])
	character_state.foundation_def = float(snapshot["foundation_def"])
	character_state.profession_id = String(snapshot["profession_id"])
	character_state.profession_level = int(snapshot["profession_level"])
	character_state.profession_exp = int(snapshot["profession_exp"])
	character_state.profession_progress = snapshot["profession_progress"].duplicate(true)


static func _failure_result(
	error: String,
	error_source: String,
	metadata: Dictionary,
	grant: Dictionary = {},
	character_progression: Dictionary = {},
	profession_progression: Dictionary = {},
	wallet_before: Dictionary = {}
) -> RewardSettlementResultScript:
	var gold_before := int(wallet_before.get("gold", 0))
	var materials_before_value: Variant = wallet_before.get("materials", {})
	var materials_before: Dictionary = (
		materials_before_value
		if typeof(materials_before_value) == TYPE_DICTIONARY
		else {}
	)
	return RewardSettlementResultScript.new(
		error,
		error_source,
		int(metadata.get("battle_serial", 0)),
		int(metadata.get("stage_number", 0)),
		String(metadata.get("enemy_type_id", "")),
		bool(metadata.get("first_progression_clear", false)),
		String(metadata.get("profession_id_snapshot", "")),
		grant,
		character_progression,
		profession_progression,
		gold_before,
		gold_before,
		0,
		int(metadata.get("profession_level_snapshot", 0)),
		materials_before,
		materials_before,
		{},
	)
