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
	"invalid_breakthrough_dependency": "突破运行依赖无效",
	"breakthrough_transaction_failed": "突破事务一致性检查失败",
}

const BREAKTHROUGH_BLOCKER_NAMES := {
	"level_not_maximum": "角色等级尚未达到当前层上限",
	"cultivation_insufficient": "修为不足",
	"material_insufficient": "突破材料不足",
	"no_next_layer": "当前 Alpha 境界已达上限",
	"not_minor_breakthrough": "当前不是小层突破边界",
	"not_major_breakthrough": "当前不是大境界突破边界",
	"invalid_state": "角色突破状态无效",
	"invalid_config": "突破配置无效",
	"invalid_wallet": "突破材料钱包无效",
}

const BREAKTHROUGH_TECHNICAL_ERROR_NAMES := {
	"technical_failure": "突破事务发生内部错误",
	"invalid_breakthrough_dependency": "突破运行依赖无效",
	"breakthrough_transaction_failed": "突破事务一致性检查失败",
	"plan_invalid": "突破提交计划无效",
	"commit_rejected": "角色突破提交被拒绝",
	"commit_state_mismatch": "角色突破提交结果不一致",
	"wallet_preflight_failed": "突破材料预检失败",
	"wallet_commit_failed": "突破材料提交失败",
	"final_state_mismatch": "突破最终状态不一致",
	"rollback_failed": "突破回滚失败",
	"eligibility_rejected": "突破资格校验未通过",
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
	return String(TECHNICAL_REASON_NAMES.get(reason_id, "未知技术原因"))


static func breakthrough_blocker_name(blocker_id: String) -> String:
	return String(
		BREAKTHROUGH_BLOCKER_NAMES.get(blocker_id, "突破条件暂不可用")
	)


static func breakthrough_technical_error_name(error_id: String) -> String:
	return String(
		BREAKTHROUGH_TECHNICAL_ERROR_NAMES.get(
			error_id, "突破事务发生未知技术错误"
		)
	)


static func _name_or_id(names: Dictionary, stable_id: String, fallback: String) -> String:
	if names.has(stable_id):
		return String(names[stable_id])
	if stable_id.is_empty():
		return fallback
	return "%s（%s）" % [fallback, stable_id]
