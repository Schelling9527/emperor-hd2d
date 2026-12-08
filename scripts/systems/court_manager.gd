class_name CourtManager
extends RefCounted

## 六部官制、殿试放榜与中央/地方任免管理系统。

const DEFAULT_OFFICIALS_PATH: String = "res://data/officials.json"
const DEPARTMENT_ORDER: Array[String] = [
	"personnel",
	"revenue",
	"rites",
	"war",
	"justice",
	"works",
]
const EFFECT_KEYS: Array[String] = ["treasury", "grain", "popularity"]
const SCOPE_CENTRAL: String = "central"
const SCOPE_LOCAL: String = "local"

const MINISTER_BONUS_THRESHOLD: int = 75
const MINISTER_BONUS_MULTIPLIER: float = 1.2
const AUDIT_LOYALTY_GAIN: int = 6
const AUDIT_CORRUPTION_THRESHOLD: int = 50
const AUDIT_CORRUPTION_RECOVERY: int = 160

const TOP_THREE_RANKS: Array[String] = ["zhuangyuan", "bangyan", "tanhua"]
const TOP_THREE_LABELS: Dictionary[String, String] = {
	"zhuangyuan": "状元",
	"bangyan": "榜眼",
	"tanhua": "探花",
}
const TOP_THREE_POLITICS_BONUS: Dictionary[String, int] = {
	"zhuangyuan": 5,
	"bangyan": 3,
	"tanhua": 2,
}
const TOP_THREE_LOYALTY_BONUS: Dictionary[String, int] = {
	"zhuangyuan": 6,
	"bangyan": 4,
	"tanhua": 3,
}

const SURNAMES: Array[String] = [
	"苏", "周", "陈", "韩", "温", "杜", "方", "程", "傅", "许", "何", "邓",
	"杨", "郑", "秦", "范", "徐", "袁", "叶", "卢", "姜", "萧", "柳", "谢",
]
const GIVEN_FIRST: Array[String] = [
	"景", "明", "清", "文", "子", "伯", "仲", "怀", "远", "修", "安", "正",
	"元", "彦", "思", "敬", "承", "允", "德", "维", "志", "季", "世", "长",
]
const GIVEN_SECOND: Array[String] = [
	"行", "远", "和", "渊", "衡", "谦", "直", "之", "肃", "诚", "毅", "武",
	"章", "亭", "策", "铭", "川", "礼", "风", "轩", "平", "儒", "安", "泽",
]

var _position_order: Array[String] = []
var _position_defs: Dictionary[String, Dictionary] = {}
var _departments: Dictionary[String, String] = {}
var _officials: Dictionary[String, Dictionary] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _recruit_counter: int = 0


func _init(data_path: String = DEFAULT_OFFICIALS_PATH) -> void:
	_rng.randomize()
	reset(data_path)


func reset(data_path: String = DEFAULT_OFFICIALS_PATH) -> void:
	_position_order.clear()
	_position_defs.clear()
	_departments.clear()
	_officials.clear()
	_recruit_counter = 0

	_load_officials_and_positions(data_path)
	if _position_order.is_empty():
		_init_fallback_positions()


func get_positions_by_scope(scope: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for pos_id: String in _position_order:
		var pos_def: Dictionary = _position_defs[pos_id]
		if str(pos_def.get("scope", SCOPE_CENTRAL)) == scope:
			result.append(pos_def.duplicate(true))
	return result


func get_position_scope(pos_id: String) -> String:
	if _position_defs.has(pos_id):
		return str(_position_defs[pos_id].get("scope", SCOPE_CENTRAL))
	return SCOPE_CENTRAL


func get_department_info(dept_id: String) -> Dictionary:
	if _position_defs.has(dept_id):
		return _position_defs[dept_id].duplicate(true)
	return {
		"id": dept_id,
		"name": "朝廷",
		"title": "朝廷重臣",
		"short": "政",
		"office": "朝廷衙门",
		"scope": SCOPE_CENTRAL,
		"primary_stat": "politics",
		"primary_stat_label": "政务",
		"duty": "执掌朝廷政务",
	}


func get_minister(dept_id: String) -> Dictionary:
	if not _departments.has(dept_id):
		return {}
	var official_id: String = _departments[dept_id]
	if official_id.is_empty() or not _officials.has(official_id):
		return {}
	return _officials[official_id].duplicate(true)


func get_reserve_officials() -> Array[Dictionary]:
	var assigned_ids: Dictionary[String, bool] = {}
	for pos_id: String in _position_order:
		var oid: String = _departments.get(pos_id, "")
		if not oid.is_empty():
			assigned_ids[oid] = true

	var reserves: Array[Dictionary] = []
	for oid: String in _officials.keys():
		if not assigned_ids.has(oid):
			reserves.append(_officials[oid].duplicate(true))
	return reserves


func find_official_by_name(target_name: String) -> Dictionary:
	var trimmed: String = target_name.strip_edges()
	if trimmed.is_empty():
		return {}
	for oid: String in _officials.keys():
		var off: Dictionary = _officials[oid]
		var off_name: String = str(off.get("name", ""))
		if not off_name.is_empty() and (off_name == trimmed or trimmed.contains(off_name)):
			return off.duplicate(true)
	return {}


func appoint_minister(dept_id: String, official_id: String) -> bool:
	if not _departments.has(dept_id) or not _officials.has(official_id):
		return false

	# 若该官员原任其他官职，先腾空原职
	for other_pos: String in _position_order:
		if _departments[other_pos] == official_id:
			_departments[other_pos] = ""

	# 原任该职的官员回到候补官库
	var prev_id: String = _departments[dept_id]
	if not prev_id.is_empty() and _officials.has(prev_id):
		_officials[prev_id]["department"] = ""

	_departments[dept_id] = official_id
	_officials[official_id]["department"] = dept_id
	return true


func dismiss_minister(dept_id: String) -> bool:
	if not _departments.has(dept_id):
		return false
	var prev_id: String = _departments[dept_id]
	if prev_id.is_empty():
		return false
	if _officials.has(prev_id):
		_officials[prev_id]["department"] = ""
	_departments[dept_id] = ""
	return true


func penalize_central_officials_loyalty(penalty: int) -> int:
	var affected_count: int = 0
	for pos_id: String in _position_order:
		if get_position_scope(pos_id) != SCOPE_CENTRAL:
			continue
		var oid: String = _departments.get(pos_id, "")
		if oid.is_empty() or not _officials.has(oid):
			continue
		var off: Dictionary = _officials[oid]
		var prev_loyalty: int = _to_int(off.get("loyalty", 70))
		off["loyalty"] = maxi(0, prev_loyalty - penalty)
		affected_count += 1
	return affected_count


func get_minister_core_stat_value(dept_id: String) -> int:
	var minister: Dictionary = get_minister(dept_id)
	if minister.is_empty():
		return 0
	var info: Dictionary = get_department_info(dept_id)
	var stat_key: String = str(info["primary_stat"])
	return _to_int(minister.get(stat_key, 0))


func has_minister_bonus(dept_id: String) -> bool:
	return get_minister_core_stat_value(dept_id) >= MINISTER_BONUS_THRESHOLD


func apply_minister_bonus(dept_id: String, base_effects: Dictionary) -> Dictionary:
	var final_effects: Dictionary = base_effects.duplicate(true)
	var minister: Dictionary = get_minister(dept_id)
	var bonus_triggered: bool = false
	var minister_name: String = str(minister.get("name", ""))

	if not minister.is_empty() and has_minister_bonus(dept_id):
		for key: String in EFFECT_KEYS:
			if not final_effects.has(key):
				continue
			var val: int = _to_int(final_effects[key])
			if val > 0:
				var boosted: int = ceili(float(val) * MINISTER_BONUS_MULTIPLIER)
				if boosted > val:
					final_effects[key] = boosted
					bonus_triggered = true

	return {
		"effects": final_effects,
		"bonus_triggered": bonus_triggered,
		"minister_name": minister_name,
	}


func generate_exam_candidates(count: int = 10) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var used_names: Dictionary[String, bool] = {}
	for oid: String in _officials.keys():
		used_names[str(_officials[oid].get("name", ""))] = true

	for i: int in range(maxi(1, count)):
		_recruit_counter += 1
		var cand_name: String = _generate_unique_name_with_set(used_names)
		used_names[cand_name] = true

		var exam_score: int = _rng.randi_range(60, 100)
		var score_tier: int = floori(float(exam_score - 60) * 0.45)

		var politics_val: int = clampi(_rng.randi_range(50, 74) + score_tier, 45, 95)
		var military_val: int = clampi(_rng.randi_range(34, 68) + floori(float(score_tier) * 0.4), 30, 92)
		var integrity_val: int = clampi(_rng.randi_range(46, 82) + floori(float(score_tier) * 0.35), 38, 96)
		var loyalty_val: int = clampi(_rng.randi_range(66, 86), 55, 95)

		# 随机赋予偏科特长，让殿试筛选更有策略辨识度
		var focus: int = _rng.randi_range(0, 3)
		var trait_name: String = "博学多闻"
		if focus == 0:
			politics_val = clampi(maxi(politics_val, _rng.randi_range(76, 92)), 50, 96)
			trait_name = "经世良才"
		elif focus == 1:
			military_val = clampi(maxi(military_val, _rng.randi_range(76, 91)), 40, 95)
			trait_name = "文武双全"
		elif focus == 2:
			integrity_val = clampi(maxi(integrity_val, _rng.randi_range(78, 94)), 50, 97)
			trait_name = "冰壶秋月"
		else:
			trait_name = "干练通达" if exam_score >= 82 else "沉稳务实"

		candidates.append({
			"id": "exam_cand_%d_%d" % [_recruit_counter, _rng.randi_range(100, 999)],
			"name": cand_name,
			"exam_score": exam_score,
			"politics": politics_val,
			"military": military_val,
			"integrity": integrity_val,
			"loyalty": loyalty_val,
			"trait": trait_name,
			"title_badge": "",
			"sprite_set": "military_young" if military_val > politics_val else "civil_young",
			"bio": "殿试考评 %d 分，候君钦点录用。" % exam_score,
		})

	candidates.sort_custom(_sort_candidates_by_score_desc)
	return candidates


func finalize_exam(
	candidates: Array[Dictionary],
	admitted_ids: Array[String],
	manual_top_three: Dictionary
) -> Dictionary:
	var admitted_set: Dictionary[String, bool] = {}
	for cid: String in admitted_ids:
		admitted_set[cid] = true

	var admitted_candidates: Array[Dictionary] = []
	for cand: Dictionary in candidates:
		var cid: String = str(cand.get("id", ""))
		if admitted_set.has(cid):
			admitted_candidates.append(cand.duplicate(true))

	admitted_candidates.sort_custom(_sort_candidates_by_score_desc)

	if admitted_candidates.is_empty():
		return {
			"admitted_count": 0,
			"admitted": [],
			"top_three": {},
			"summary": "本次殿试未录一人，礼部空榜而归。",
		}

	# 1. 先采纳合法的手动钦点名次（须在已录取名单中且不重名）
	var resolved_top_three: Dictionary = {}
	var ranked_ids: Dictionary[String, bool] = {}
	for rank_key: String in TOP_THREE_RANKS:
		if not manual_top_three.has(rank_key):
			continue
		var picked_id: String = str(manual_top_three[rank_key])
		if picked_id.is_empty() or not admitted_set.has(picked_id) or ranked_ids.has(picked_id):
			continue
		resolved_top_three[rank_key] = picked_id
		ranked_ids[picked_id] = true

	# 2. 未手动钦点的名次，从已录取且未获三甲的贡士中按殿试分数从高到低依次补齐
	for rank_key: String in TOP_THREE_RANKS:
		if resolved_top_three.has(rank_key):
			continue
		for cand: Dictionary in admitted_candidates:
			var cid: String = str(cand.get("id", ""))
			if not ranked_ids.has(cid):
				resolved_top_three[rank_key] = cid
				ranked_ids[cid] = true
				break

	# 反向映射 candidate_id -> rank_key
	var id_to_rank: Dictionary[String, String] = {}
	for rank_key: String in TOP_THREE_RANKS:
		if resolved_top_three.has(rank_key):
			id_to_rank[str(resolved_top_three[rank_key])] = rank_key

	# 3. 正式录入候补官库并施加三甲头衔与属性/忠诚加成
	var saved_officials: Array[Dictionary] = []
	var top_three_names: Dictionary = {}

	for cand: Dictionary in admitted_candidates:
		_recruit_counter += 1
		var cid: String = str(cand.get("id", ""))
		var rank_key: String = id_to_rank.get(cid, "")
		var badge: String = "进士"
		var pol: int = _to_int(cand.get("politics", 65))
		var mil: int = _to_int(cand.get("military", 50))
		var integ: int = _to_int(cand.get("integrity", 65))
		var loy: int = _to_int(cand.get("loyalty", 75))

		if not rank_key.is_empty():
			badge = TOP_THREE_LABELS[rank_key]
			pol = clampi(pol + TOP_THREE_POLITICS_BONUS[rank_key], 0, 100)
			loy = clampi(loy + TOP_THREE_LOYALTY_BONUS[rank_key], 0, 100)
			top_three_names[rank_key] = str(cand.get("name", ""))

		var perm_id: String = "off_exam_%d_%d" % [_recruit_counter, _rng.randi_range(100, 999)]
		var new_official: Dictionary = {
			"id": perm_id,
			"name": str(cand.get("name", "新科进士")),
			"department": "",
			"politics": pol,
			"military": mil,
			"integrity": integ,
			"loyalty": loy,
			"trait": str(cand.get("trait", "新科进士")),
			"title_badge": badge,
			"exam_score": _to_int(cand.get("exam_score", 75)),
			"bio": "礼部殿试%s（殿试 %d 分），已入候补官库听候任用。" % [
				badge,
				_to_int(cand.get("exam_score", 75)),
			],
		}
		_officials[perm_id] = new_official
		saved_officials.append(new_official.duplicate(true))

	var top_parts: Array[String] = []
	for rank_key: String in TOP_THREE_RANKS:
		if top_three_names.has(rank_key):
			top_parts.append("%s【%s】" % [TOP_THREE_LABELS[rank_key], str(top_three_names[rank_key])])

	var top_text: String = "、".join(PackedStringArray(top_parts))
	var summary: String = "金榜题名！共录取 %d 名贡士入候补官库：%s！" % [
		saved_officials.size(),
		top_text,
	]

	return {
		"admitted_count": saved_officials.size(),
		"admitted": saved_officials,
		"top_three": top_three_names,
		"summary": summary,
	}


func recruit_random_official() -> Dictionary:
	var cands: Array[Dictionary] = generate_exam_candidates(1)
	var first_id: String = str(cands[0]["id"])
	var res: Dictionary = finalize_exam(cands, [first_id], {})
	var admitted: Array = res.get("admitted", [])
	if not admitted.is_empty() and admitted[0] is Dictionary:
		return admitted[0]
	return {}


func conduct_capital_audit() -> Dictionary:
	var audited_count: int = 0
	var corrupt_names: Array[String] = []
	var recovered_treasury: int = 0

	for pos_id: String in _position_order:
		if get_position_scope(pos_id) != SCOPE_CENTRAL:
			continue
		var oid: String = _departments.get(pos_id, "")
		if oid.is_empty() or not _officials.has(oid):
			continue

		var off: Dictionary = _officials[oid]
		audited_count += 1
		var prev_loyalty: int = _to_int(off.get("loyalty", 70))
		off["loyalty"] = clampi(prev_loyalty + AUDIT_LOYALTY_GAIN, 0, 100)

		var integrity_val: int = _to_int(off.get("integrity", 60))
		if integrity_val < AUDIT_CORRUPTION_THRESHOLD:
			var pos_info: Dictionary = get_department_info(pos_id)
			corrupt_names.append("%s%s" % [str(pos_info["title"]), str(off["name"])])
			recovered_treasury += AUDIT_CORRUPTION_RECOVERY
			off["integrity"] = clampi(integrity_val + 4, 0, 100)

	var summary: String = ""
	if audited_count == 0:
		summary = "中央朝堂皆缺员，本次京察无官可考。"
	elif corrupt_names.is_empty():
		summary = "京察考课毕，在任 %d 位中央重臣忠诚 +%d，查核尚属清廉。" % [
			audited_count,
			AUDIT_LOYALTY_GAIN,
		]
	else:
		var named_list: String = "、".join(PackedStringArray(corrupt_names))
		summary = "京察点名警示贪官【%s】，追缴赃银 +%d 充库，在任中央重臣忠诚 +%d！" % [
			named_list,
			recovered_treasury,
			AUDIT_LOYALTY_GAIN,
		]

	return {
		"audited_count": audited_count,
		"corrupt_names": corrupt_names,
		"recovered_treasury": recovered_treasury,
		"feedback": summary,
	}


func _sort_candidates_by_score_desc(a: Dictionary, b: Dictionary) -> bool:
	var score_a: int = _to_int(a.get("exam_score", 0))
	var score_b: int = _to_int(b.get("exam_score", 0))
	if score_a != score_b:
		return score_a > score_b
	return _to_int(a.get("politics", 0)) > _to_int(b.get("politics", 0))


func _load_officials_and_positions(data_path: String) -> void:
	if not FileAccess.file_exists(data_path):
		push_warning("CourtManager: 找不到官员配置文件 %s" % data_path)
		return

	var raw_text: String = FileAccess.get_file_as_string(data_path)
	if raw_text.is_empty():
		return

	var json_parser: JSON = JSON.new()
	if json_parser.parse(raw_text) != OK:
		push_error("CourtManager: 官员 JSON 解析失败 (%s)" % data_path)
		return

	var parsed: Variant = json_parser.data
	if not (parsed is Dictionary):
		return

	var root_dict: Dictionary = parsed

	# 1. 加载官职定义（含 central / local scope）
	if root_dict.has("positions") and root_dict["positions"] is Array:
		var raw_positions: Array = root_dict["positions"]
		for raw_pos: Variant in raw_positions:
			if not (raw_pos is Dictionary):
				continue
			var pos: Dictionary = raw_pos
			var pos_id: String = _read_string(pos, "id", "")
			if pos_id.is_empty() or _position_defs.has(pos_id):
				continue
			var scope_val: String = _read_string(pos, "scope", SCOPE_CENTRAL).to_lower()
			if scope_val != SCOPE_CENTRAL and scope_val != SCOPE_LOCAL:
				scope_val = SCOPE_CENTRAL
			var pos_name: String = _read_string(pos, "name", pos_id)
			var clean_pos: Dictionary = {
				"id": pos_id,
				"name": pos_name,
				"title": _read_string(pos, "title", pos_name),
				"short": _read_string(pos, "short", pos_name.substr(0, 1)),
				"office": _read_string(pos, "office", "%s衙门" % pos_name),
				"scope": scope_val,
				"primary_stat": _read_string(pos, "primary_stat", "politics"),
				"primary_stat_label": _read_string(pos, "primary_stat_label", "政务"),
				"duty": _read_string(pos, "duty", "执掌本司政务"),
			}
			_position_order.append(pos_id)
			_position_defs[pos_id] = clean_pos
			_departments[pos_id] = ""

	if _position_order.is_empty():
		_init_fallback_positions()

	# 2. 加载官员列表
	var raw_list: Array = []
	if root_dict.has("officials") and root_dict["officials"] is Array:
		raw_list = root_dict["officials"]

	for i: int in range(raw_list.size()):
		var raw_item: Variant = raw_list[i]
		if not (raw_item is Dictionary):
			continue
		var item: Dictionary = raw_item
		var oid: String = _read_string(item, "id", "off_%d" % (i + 1))
		var dept: String = _read_string(item, "department", "")
		if not _departments.has(dept):
			dept = ""

		var clean_off: Dictionary = {
			"id": oid,
			"name": _read_string(item, "name", "朝臣 %d" % (i + 1)),
			"department": dept,
			"politics": clampi(_to_int(item.get("politics", 65)), 0, 100),
			"military": clampi(_to_int(item.get("military", 50)), 0, 100),
			"integrity": clampi(_to_int(item.get("integrity", 65)), 0, 100),
			"loyalty": clampi(_to_int(item.get("loyalty", 75)), 0, 100),
			"trait": _read_string(item, "trait", "勤勉任事"),
			"title_badge": _read_string(item, "title_badge", ""),
			"bio": _read_string(item, "bio", "朝中听用官员。"),
		}
		_officials[oid] = clean_off
		if not dept.is_empty() and _departments[dept].is_empty():
			_departments[dept] = oid


func _init_fallback_positions() -> void:
	for dept_id: String in DEPARTMENT_ORDER:
		_position_order.append(dept_id)
		_position_defs[dept_id] = {
			"id": dept_id,
			"name": dept_id,
			"title": dept_id,
			"short": "政",
			"office": "衙门",
			"scope": SCOPE_CENTRAL,
			"primary_stat": "politics",
			"primary_stat_label": "政务",
			"duty": "执掌政务",
		}
		_departments[dept_id] = ""


func _generate_unique_name_with_set(used_names: Dictionary[String, bool]) -> String:
	for _attempt: int in range(36):
		var s: String = SURNAMES[_rng.randi_range(0, SURNAMES.size() - 1)]
		var g1: String = GIVEN_FIRST[_rng.randi_range(0, GIVEN_FIRST.size() - 1)]
		var g2: String = GIVEN_SECOND[_rng.randi_range(0, GIVEN_SECOND.size() - 1)]
		var full_name: String = "%s%s%s" % [s, g1, g2]
		if not used_names.has(full_name):
			return full_name
	return "苏景明%d" % _recruit_counter


func _read_string(dict: Dictionary, key: String, fallback: String) -> String:
	if not dict.has(key) or dict[key] == null:
		return fallback
	var text: String = str(dict[key]).strip_edges()
	return fallback if text.is_empty() else text


func _to_int(value: Variant) -> int:
	if value is int:
		return value
	if value is float:
		return roundi(value)
	return 0
