class_name MemorialManager
extends RefCounted

## 奏折数据加载与抽取系统：安全解析 res://data/memorials.json，提供不重复随机抽折。

const DEFAULT_DATA_PATH: String = "res://data/memorials.json"
const EFFECT_KEYS: Array[String] = ["treasury", "grain", "popularity"]
const ROLE_CIVIL: String = "civil"
const ROLE_MILITARY: String = "military"

var _memorials: Array[Dictionary] = []
var _last_drawn_ids: Array[String] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(data_path: String = DEFAULT_DATA_PATH) -> void:
	_rng.randomize()
	load_memorials(data_path)


func load_memorials(data_path: String = DEFAULT_DATA_PATH) -> bool:
	_memorials.clear()
	_last_drawn_ids.clear()

	if not FileAccess.file_exists(data_path):
		push_warning("MemorialManager: 找不到奏折配置文件 %s" % data_path)
		return false

	var raw_text: String = FileAccess.get_file_as_string(data_path)
	if raw_text.is_empty():
		push_warning("MemorialManager: 奏折配置文件为空 %s" % data_path)
		return false

	var json_parser: JSON = JSON.new()
	var parse_error: Error = json_parser.parse(raw_text)
	if parse_error != OK:
		push_error(
			"MemorialManager: JSON 解析失败 (%s 第 %d 行): %s" % [
				data_path,
				json_parser.get_error_line(),
				json_parser.get_error_message(),
			]
		)
		return false

	var raw_list: Array = []
	var parsed_data: Variant = json_parser.data
	if parsed_data is Array:
		raw_list = parsed_data
	elif parsed_data is Dictionary:
		var root_dict: Dictionary = parsed_data
		if root_dict.has("memorials") and root_dict["memorials"] is Array:
			raw_list = root_dict["memorials"]
		else:
			push_warning("MemorialManager: JSON 根节点缺少 memorials 数组字段")
			return false
	else:
		push_warning("MemorialManager: JSON 根节点格式无效")
		return false

	for i: int in range(raw_list.size()):
		var sanitized: Dictionary = _sanitize_memorial(raw_list[i], i + 1)
		if not sanitized.is_empty():
			_memorials.append(sanitized)

	return not _memorials.is_empty()


func get_memorial_count() -> int:
	return _memorials.size()


func draw_turn_memorials(count: int = 2) -> Array[Dictionary]:
	var drawn: Array[Dictionary] = []
	if count <= 0 or _memorials.is_empty():
		return drawn

	var target_count: int = mini(count, _memorials.size())
	var fresh_indices: Array[int] = []
	var fallback_indices: Array[int] = []

	for i: int in range(_memorials.size()):
		var mem_id: String = str(_memorials[i].get("id", ""))
		if _last_drawn_ids.has(mem_id):
			fallback_indices.append(i)
		else:
			fresh_indices.append(i)

	_shuffle_int_array(fresh_indices)
	_shuffle_int_array(fallback_indices)

	var candidate_indices: Array[int] = []
	candidate_indices.append_array(fresh_indices)
	candidate_indices.append_array(fallback_indices)

	var new_drawn_ids: Array[String] = []
	for i: int in range(target_count):
		var memorial_idx: int = candidate_indices[i]
		var copy_item: Dictionary = _memorials[memorial_idx].duplicate(true)
		drawn.append(copy_item)
		new_drawn_ids.append(str(copy_item.get("id", "")))

	_last_drawn_ids = new_drawn_ids
	return drawn


func _sanitize_memorial(raw_item: Variant, index: int) -> Dictionary:
	if not (raw_item is Dictionary):
		return {}

	var item: Dictionary = raw_item
	var mem_id: String = _read_non_empty_string(item, "id", "memorial_%d" % index)
	var role_value: String = _sanitize_role(item)
	var title: String = _read_non_empty_string(item, "title", "无题奏折")
	var sender: String = _read_non_empty_string(item, "sender", "朝中大臣")
	var content: String = _read_non_empty_string(
		item,
		"content",
		"臣启陛下：地方事务繁杂，谨呈此折，伏乞圣裁。"
	)

	var clean_options: Array[Dictionary] = []
	if item.has("options") and item["options"] is Array:
		var raw_options: Array = item["options"]
		for opt_idx: int in range(raw_options.size()):
			var sanitized_opt: Dictionary = _sanitize_option(raw_options[opt_idx], opt_idx + 1)
			if not sanitized_opt.is_empty():
				clean_options.append(sanitized_opt)

	if clean_options.is_empty():
		clean_options.append({
			"label": "准奏施行",
			"effects": {},
			"result_text": "旨意已下，群臣领命退班。",
		})

	return {
		"id": mem_id,
		"role": role_value,
		"title": title,
		"sender": sender,
		"content": content,
		"options": clean_options,
	}


func _sanitize_role(item: Dictionary) -> String:
	var raw_role: String = _read_non_empty_string(item, "role", "").to_lower()
	if raw_role == ROLE_CIVIL or raw_role == ROLE_MILITARY:
		return raw_role
	return ROLE_CIVIL if _rng.randi_range(0, 1) == 0 else ROLE_MILITARY


func _sanitize_option(raw_option: Variant, option_index: int) -> Dictionary:
	if not (raw_option is Dictionary):
		return {}

	var opt: Dictionary = raw_option
	var label: String = _read_non_empty_string(opt, "label", "批复方案 %d" % option_index)
	var result_text: String = _read_non_empty_string(
		opt,
		"result_text",
		"圣旨既下，各部遵旨办理。"
	)

	var clean_effects: Dictionary = {}
	if opt.has("effects") and opt["effects"] is Dictionary:
		var raw_effects: Dictionary = opt["effects"]
		for key: String in EFFECT_KEYS:
			if raw_effects.has(key):
				var int_val: int = _to_int(raw_effects[key])
				if int_val != 0:
					clean_effects[key] = int_val

	return {
		"label": label,
		"effects": clean_effects,
		"result_text": result_text,
	}


func _read_non_empty_string(dict: Dictionary, key: String, fallback: String) -> String:
	if not dict.has(key):
		return fallback
	var raw_val: Variant = dict[key]
	if raw_val == null:
		return fallback
	var text: String = str(raw_val).strip_edges()
	return fallback if text.is_empty() else text


func _to_int(value: Variant) -> int:
	if value is int:
		return value
	if value is float:
		return roundi(value)
	return 0


func _shuffle_int_array(arr: Array[int]) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var swap_idx: int = _rng.randi_range(0, i)
		var tmp: int = arr[i]
		arr[i] = arr[swap_idx]
		arr[swap_idx] = tmp
