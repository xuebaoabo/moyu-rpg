class_name UITextCatalog
extends RefCounted

const PHASE_NAMES := {
	"idle": "待机",
	"battle": "战斗中",
	"intermission": "战斗间隔",
	"revive": "复活中",
	"technical_stop": "技术停止",
}

const ENEMY_TYPE_NAMES := {
	"normal": "普通敌人",
	"elite": "精英敌人",
	"boss": "首领",
}

const OUTCOME_NAMES := {
	"victory": "胜利",
	"defeat": "战败",
	"timeout": "技术超时",
}

const UNIT_NAMES := {
	"player": "玩家",
	"enemy": "敌人",
}

const TECHNICAL_REASON_NAMES := {
	"max_battle_duration": "单场战斗超过技术时限",
	"max_processed_events": "单场事件处理超过技术上限",
	"max_session_transitions_per_advance": "单次 Session 推进超过技术上限",
	"missing_dependencies": "运行依赖不完整",
	"invalid_runtime_config": "运行配置无效",
	"invalid_stage": "关卡数据无效",
	"invalid_character_state": "角色状态无效",
	"invalid_profession": "职业数据无效",
	"invalid_player_stats": "角色战斗属性无效",
	"invalid_enemy": "敌人状态无效",
	"invalid_skill": "技能数据无效",
	"combat_rng_creation_failed": "战斗随机实例创建失败",
	"combat_engine_creation_failed": "战斗引擎创建失败",
	"combat_start_rejected": "战斗启动被拒绝",
	"combat_result_missing": "战斗结果缺失",
	"unsupported_combat_outcome": "战斗结果类型不受支持",
	"invalid_reward_settlement_dependency": "奖励结算依赖无效",
	"reward_settlement_failed": "奖励结算失败",
}


static func phase_name(phase_id: String) -> String:
	return _name_or_id(PHASE_NAMES, phase_id, "未知阶段")


static func enemy_type_name(enemy_type_id: String) -> String:
	return _name_or_id(ENEMY_TYPE_NAMES, enemy_type_id, "未知敌人")


static func outcome_name(outcome_id: String) -> String:
	return _name_or_id(OUTCOME_NAMES, outcome_id, "未知结果")


static func unit_name(unit_id: String) -> String:
	return _name_or_id(UNIT_NAMES, unit_id, "未知单位")


static func technical_reason_name(reason_id: String) -> String:
	return _name_or_id(TECHNICAL_REASON_NAMES, reason_id, "未知技术原因")


static func _name_or_id(names: Dictionary, stable_id: String, fallback: String) -> String:
	if names.has(stable_id):
		return String(names[stable_id])
	if stable_id.is_empty():
		return fallback
	return "%s（%s）" % [fallback, stable_id]
