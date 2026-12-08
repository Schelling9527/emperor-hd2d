extends Node

## 全局模拟经营状态管理单例（Autoload: GameState）。

signal state_changed
signal deltas_applied(deltas: Dictionary)
signal ending_triggered(ending_data: Dictionary)

const INITIAL_YEAR: int = 1
const INITIAL_MONTH: int = 1
const INITIAL_TREASURY: int = 1000
const INITIAL_GRAIN: int = 500
const INITIAL_POPULARITY: int = 60

const TARGET_YEARS: int = 3
const TREASURY_BANKRUPT_TURNS: int = 2
const MONTHS_PER_YEAR: int = 12
const MIN_POPULARITY: int = 0
const MAX_POPULARITY: int = 100

const CENTRAL_TURMOIL_THRESHOLD: int = 5
const CENTRAL_TURMOIL_POPULARITY_PENALTY: int = -8
const CENTRAL_TURMOIL_LOYALTY_PENALTY: int = 10

const BASE_TAX_INCOME: int = 40
const TAX_PER_POPULARITY: int = 2
const BASE_GRAIN_CONSUMPTION: int = 30
const GRAIN_CONSUMPTION_PER_POPULARITY: float = 0.5
const GRAIN_SHORTAGE_POPULARITY_PENALTY: int = 5

var year: int = INITIAL_YEAR
var month: int = INITIAL_MONTH
var treasury: int = INITIAL_TREASURY
var grain: int = INITIAL_GRAIN
var popularity: int = INITIAL_POPULARITY
var treasury_zero_streak: int = 0
var is_game_ended: bool = false

var used_action_counts: Dictionary = {}
var used_conflict_groups: Dictionary = {}
var central_appointments_this_turn: int = 0

var court_manager: CourtManager


func _ready() -> void:
	court_manager = CourtManager.new()


func can_afford_resources(effects: Dictionary) -> Dictionary:
	if is_game_ended:
		return {"ok": false, "reason": "本局已终结"}

	var delta_treasury: int = _extract_int_effect(effects, "treasury")
	if delta_treasury < 0 and treasury + delta_treasury < 0:
		return {"ok": false, "reason": "国库不足（需 %d）" % absi(delta_treasury)}

	var delta_grain: int = _extract_int_effect(effects, "grain")
	if delta_grain < 0 and grain + delta_grain < 0:
		return {"ok": false, "reason": "粮草不足（需 %d）" % absi(delta_grain)}

	return {"ok": true, "reason": ""}


func can_execute_department_action(
	action_id: String,
	effects: Dictionary,
	conflict_group: String = "",
	max_uses_per_turn: int = 1
) -> Dictionary:
	if is_game_ended:
		return {"ok": false, "reason": "本局已终结", "block_type": "ended"}

	var used_count: int = _extract_int_effect(used_action_counts, action_id)
	if max_uses_per_turn > 0 and used_count >= max_uses_per_turn:
		return {"ok": false, "reason": "本回合已颁布", "block_type": "used"}

	if not conflict_group.is_empty() and used_conflict_groups.has(conflict_group):
		var blocker_name: String = str(used_conflict_groups[conflict_group])
		return {
			"ok": false,
			"reason": "与【%s】冲突（本回合不可同颁）" % blocker_name,
			"block_type": "conflict",
		}

	var res_check: Dictionary = can_afford_resources(effects)
	if not bool(res_check["ok"]):
		return {
			"ok": false,
			"reason": str(res_check["reason"]),
			"block_type": "resource",
		}

	return {"ok": true, "reason": "", "block_type": ""}


func execute_department_action(
	dept_id: String,
	action_id: String,
	action_name: String,
	effects: Dictionary,
	conflict_group: String = "",
	max_uses_per_turn: int = 1,
	special_type: String = "",
	base_feedback: String = ""
) -> Dictionary:
	var check: Dictionary = can_execute_department_action(
		action_id,
		effects,
		conflict_group,
		max_uses_per_turn
	)
	if not bool(check["ok"]):
		return {
			"success": false,
			"feedback": str(check["reason"]),
			"bonus_triggered": false,
			"open_exam": false,
		}

	if court_manager == null:
		court_manager = CourtManager.new()

	var prev_uses: int = _extract_int_effect(used_action_counts, action_id)
	used_action_counts[action_id] = prev_uses + 1
	if not conflict_group.is_empty():
		used_conflict_groups[conflict_group] = action_name

	var bonus_result: Dictionary = court_manager.apply_minister_bonus(dept_id, effects)
	var final_effects: Dictionary = bonus_result["effects"]
	var bonus_triggered: bool = bool(bonus_result["bonus_triggered"])
	var feedback_parts: Array[String] = []
	var should_open_exam: bool = false

	if special_type == "imperial_exam":
		should_open_exam = true
		feedback_parts.append(
			base_feedback if not base_feedback.is_empty() else "礼部殿试开榜，十名贡士候君钦点。"
		)
	elif special_type == "capital_audit":
		var audit_result: Dictionary = court_manager.conduct_capital_audit()
		var recovered: int = _extract_int_effect(audit_result, "recovered_treasury")
		if recovered > 0:
			var curr_treasury_delta: int = _extract_int_effect(final_effects, "treasury")
			final_effects["treasury"] = curr_treasury_delta + recovered
		feedback_parts.append(str(audit_result.get("feedback", base_feedback)))
	else:
		feedback_parts.append(base_feedback if not base_feedback.is_empty() else "圣旨既下，各部遵旨施行。")

	if bonus_triggered:
		var minister_name: String = str(bonus_result.get("minister_name", ""))
		if minister_name.is_empty():
			feedback_parts.append("（尚书干练，事半功倍！）")
		else:
			feedback_parts.append("（%s干练，事半功倍！）" % minister_name)

	apply_effects(final_effects)
	return {
		"success": true,
		"feedback": "".join(PackedStringArray(feedback_parts)),
		"bonus_triggered": bonus_triggered,
		"open_exam": should_open_exam,
	}


func record_appointment(scope: String) -> Dictionary:
	if scope == CourtManager.SCOPE_LOCAL:
		return {
			"turmoil_triggered": false,
			"warning": false,
			"count": central_appointments_this_turn,
			"message": "",
		}

	central_appointments_this_turn += 1

	if central_appointments_this_turn == CENTRAL_TURMOIL_THRESHOLD:
		state_changed.emit()
		return {
			"turmoil_triggered": false,
			"warning": true,
			"count": central_appointments_this_turn,
			"message": "【朝堂预警】本回合已任免 %d 名中央重臣，若继续调动将引发朝廷动荡！" % CENTRAL_TURMOIL_THRESHOLD,
		}

	if central_appointments_this_turn > CENTRAL_TURMOIL_THRESHOLD:
		if court_manager != null:
			court_manager.penalize_central_officials_loyalty(CENTRAL_TURMOIL_LOYALTY_PENALTY)
		apply_effects({"popularity": CENTRAL_TURMOIL_POPULARITY_PENALTY})
		return {
			"turmoil_triggered": true,
			"warning": true,
			"count": central_appointments_this_turn,
			"message": "【朝廷动荡！】本回合频繁调动中央重臣（第 %d 次），朝野不安！民心 %d，在任中央官员忠诚 -%d！" % [
				central_appointments_this_turn,
				CENTRAL_TURMOIL_POPULARITY_PENALTY,
				CENTRAL_TURMOIL_LOYALTY_PENALTY,
			],
		}

	state_changed.emit()
	return {
		"turmoil_triggered": false,
		"warning": false,
		"count": central_appointments_this_turn,
		"message": "",
	}


func apply_effects(effects: Dictionary) -> void:
	if is_game_ended:
		return

	var prev_treasury: int = treasury
	var prev_grain: int = grain
	var prev_popularity: int = popularity

	var delta_treasury: int = _extract_int_effect(effects, "treasury")
	var delta_grain: int = _extract_int_effect(effects, "grain")
	var delta_popularity: int = _extract_int_effect(effects, "popularity")

	treasury = maxi(0, treasury + delta_treasury)
	grain = maxi(0, grain + delta_grain)
	popularity = clampi(popularity + delta_popularity, MIN_POPULARITY, MAX_POPULARITY)

	state_changed.emit()
	_emit_actual_deltas(prev_treasury, prev_grain, prev_popularity)
	check_ending()


func next_turn() -> void:
	if is_game_ended:
		return

	var prev_treasury: int = treasury
	var prev_grain: int = grain
	var prev_popularity: int = popularity

	if treasury <= 0:
		treasury_zero_streak += 1
	else:
		treasury_zero_streak = 0

	month += 1
	if month > MONTHS_PER_YEAR:
		month = 1
		year += 1

	var tax_income: int = _calculate_tax_income()
	var grain_consumption: int = _calculate_grain_consumption()

	treasury = maxi(0, treasury + tax_income)

	if grain < grain_consumption:
		grain = 0
		popularity = clampi(
			popularity - GRAIN_SHORTAGE_POPULARITY_PENALTY,
			MIN_POPULARITY,
			MAX_POPULARITY
		)
	else:
		grain -= grain_consumption

	used_action_counts.clear()
	used_conflict_groups.clear()
	central_appointments_this_turn = 0

	state_changed.emit()
	_emit_actual_deltas(prev_treasury, prev_grain, prev_popularity)
	check_ending()


func check_ending() -> void:
	if is_game_ended:
		return

	if popularity <= 0:
		_trigger_ending(
			false,
			"defeat_popularity",
			"民变四起，社稷倾覆",
			"亡国之鉴 · 苛政失民",
			"陛下临朝期间苛政频仍、不恤民生，致四海黎民怨声沸腾。及至州县揭竿而起，守军望风归附，绵延社稷终在怒涛之中倾覆，史官掩卷长叹。"
		)
		return

	if grain <= 0:
		_trigger_ending(
			false,
			"defeat_grain",
			"饥荒遍野，军心溃散",
			"亡国之鉴 · 仓廪俱竭",
			"京通官仓颗粒无存，漕运断绝。千里沃野饿殍相望，九边将士因断粮哗变倒戈。纵有金銮深宫，终难抵饥民与叛军合围，大统至此中绝。"
		)
		return

	if treasury_zero_streak >= TREASURY_BANKRUPT_TURNS:
		_trigger_ending(
			false,
			"defeat_treasury",
			"国库枯竭，朝纲崩坏",
			"亡国之鉴 · 财政破产",
			"国库连续两月枯竭见底，百官俸禄停发、河工边饷尽断。朝廷威信扫地，地方豪强与藩镇趁势割据自雄，天子诏令不出京畿，王朝气数遂尽。"
		)
		return

	if year >= TARGET_YEARS + 1 and month >= 1:
		_trigger_victory_ending()


func reset_game() -> void:
	year = INITIAL_YEAR
	month = INITIAL_MONTH
	treasury = INITIAL_TREASURY
	grain = INITIAL_GRAIN
	popularity = INITIAL_POPULARITY
	treasury_zero_streak = 0
	is_game_ended = false
	used_action_counts.clear()
	used_conflict_groups.clear()
	central_appointments_this_turn = 0
	if court_manager != null:
		court_manager.reset()
	state_changed.emit()


func _trigger_victory_ending() -> void:
	if popularity >= 75 and treasury >= 1200 and grain >= 400:
		_trigger_ending(
			true,
			"victory_golden_age",
			"海晏河清，万邦来朝",
			"庙号：太宗 · 贞观盛世",
			"陛下御极三载，励精图治、轻徭薄赋。府库充盈而不奢，仓廪丰实而民安，朝野清明、四夷宾服。太史公赞曰：此诚千古罕见之中兴盛世也！"
		)
	elif popularity >= 50 and treasury >= 600 and grain >= 200:
		_trigger_ending(
			true,
			"victory_steady_reign",
			"政通人和，守成有道",
			"庙号：高宗 · 守成之治",
			"陛下在位三年，权衡朝局、宽猛相济。虽偶遇水旱边警，皆能从容化解，保得国用无虞、百姓安居。史家评之：虽未臻极盛，亦不失为守成贤君。"
		)
	else:
		_trigger_ending(
			true,
			"victory_barely_held",
			"风雨飘摇，勉力维系",
			"庙号：哀宗 · 勉力维系",
			"三载春秋如履薄冰，国用窘迫而民生多艰。陛下虽殚精竭虑勉强撑持大局、未致社稷倾颓，然积弊未除、隐忧犹存，后世史官读之唯有唏嘘。"
		)


func _trigger_ending(
	is_victory: bool,
	ending_id: String,
	title: String,
	badge: String,
	epilogue: String
) -> void:
	is_game_ended = true
	var ending_data: Dictionary = {
		"is_victory": is_victory,
		"ending_id": ending_id,
		"title": title,
		"badge": badge,
		"reign_duration": _format_reign_duration(is_victory),
		"epilogue": epilogue,
		"treasury": treasury,
		"grain": grain,
		"popularity": popularity,
	}
	ending_triggered.emit(ending_data)


func _format_reign_duration(is_victory: bool) -> String:
	if is_victory:
		return "在位 %d 年整（共 %d 月）" % [TARGET_YEARS, TARGET_YEARS * MONTHS_PER_YEAR]

	var elapsed_months: int = maxi(1, (year - 1) * MONTHS_PER_YEAR + month)
	var years_served: int = floori(float(elapsed_months) / float(MONTHS_PER_YEAR))
	var months_rem: int = elapsed_months % MONTHS_PER_YEAR
	if years_served <= 0:
		return "在位 %d 月" % months_rem
	if months_rem == 0:
		return "在位 %d 年整" % years_served
	return "在位 %d 年 %d 月" % [years_served, months_rem]


func _emit_actual_deltas(
	prev_treasury: int,
	prev_grain: int,
	prev_popularity: int
) -> void:
	var actual_deltas: Dictionary = {}
	var diff_treasury: int = treasury - prev_treasury
	var diff_grain: int = grain - prev_grain
	var diff_popularity: int = popularity - prev_popularity

	if diff_treasury != 0:
		actual_deltas["treasury"] = diff_treasury
	if diff_grain != 0:
		actual_deltas["grain"] = diff_grain
	if diff_popularity != 0:
		actual_deltas["popularity"] = diff_popularity

	if not actual_deltas.is_empty():
		deltas_applied.emit(actual_deltas)


func _calculate_tax_income() -> int:
	return BASE_TAX_INCOME + popularity * TAX_PER_POPULARITY


func _calculate_grain_consumption() -> int:
	return BASE_GRAIN_CONSUMPTION + floori(float(popularity) * GRAIN_CONSUMPTION_PER_POPULARITY)


func _extract_int_effect(effects: Dictionary, key: String) -> int:
	if not effects.has(key):
		return 0
	var raw_value: Variant = effects[key]
	if raw_value is int:
		return raw_value
	if raw_value is float:
		return roundi(value_to_float(raw_value))
	return 0


func value_to_float(raw_value: Variant) -> float:
	if raw_value is float:
		return raw_value
	if raw_value is int:
		return float(raw_value)
	return 0.0
