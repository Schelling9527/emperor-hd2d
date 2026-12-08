class_name CourtActionPanel
extends Control

## 分部司署面板：按六部展示尚书名牌、政令列表、互斥锁定与资源校验，通过信号向上层派发决策。

signal action_selected(
	dept_id: String,
	action_id: String,
	action_name: String,
	effects: Dictionary,
	conflict_group: String,
	max_uses_per_turn: int,
	special_type: String,
	feedback_text: String
)
signal open_roster_requested(dept_id: String)
signal closed

const DEFAULT_DATA_PATH: String = "res://data/court_actions.json"
const EFFECT_ORDER: Array[String] = ["treasury", "grain", "popularity"]
const EFFECT_LABELS: Dictionary[String, String] = {
	"treasury": "国库",
	"grain": "粮草",
	"popularity": "民心",
}

@onready var title_label: Label = %TitleLabel
@onready var close_button: Button = %CloseButton
@onready var minister_plaque_label: Label = %MinisterPlaqueLabel
@onready var open_roster_button: Button = %OpenRosterButton
@onready var actions_container: VBoxContainer = %ActionsContainer
@onready var feedback_label: Label = %FeedbackLabel

var _all_actions: Array[Dictionary] = []
var _current_dept_id: String = "revenue"
var _visible_actions: Array[Dictionary] = []
var _action_buttons: Array[Button] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _btn_normal_style: StyleBoxFlat
var _btn_hover_style: StyleBoxFlat
var _btn_pressed_style: StyleBoxFlat
var _btn_disabled_style: StyleBoxFlat
var _btn_conflict_style: StyleBoxFlat


func _ready() -> void:
	_rng.randomize()
	_build_button_styles()
	_load_actions(DEFAULT_DATA_PATH)

	close_button.pressed.connect(_on_close_button_pressed)
	open_roster_button.pressed.connect(_on_open_roster_button_pressed)
	visible = false


func open_for_department(dept_id: String) -> void:
	if CourtManager.DEPARTMENT_ORDER.has(dept_id):
		_current_dept_id = dept_id
	else:
		_current_dept_id = "revenue"

	var info: Dictionary = GameState.court_manager.get_department_info(_current_dept_id)
	title_label.text = "【%s】" % str(info["office"])
	open_roster_button.visible = (_current_dept_id == "personnel")
	feedback_label.text = "%s。请选择本司政务施行。" % str(info["duty"])

	_rebuild_department_actions()
	refresh_state()
	visible = true


func close_panel() -> void:
	visible = false


func get_current_department() -> String:
	return _current_dept_id


func refresh_state() -> void:
	_refresh_minister_plaque()

	var has_bonus: bool = GameState.court_manager.has_minister_bonus(_current_dept_id)
	var count: int = mini(_visible_actions.size(), _action_buttons.size())
	for i: int in range(count):
		var action_data: Dictionary = _visible_actions[i]
		var btn: Button = _action_buttons[i]
		var action_id: String = str(action_data["id"])
		var action_name: String = str(action_data["name"])
		var base_effects: Dictionary = action_data["effects"]
		var conflict_group: String = str(action_data["conflict_group"])
		var max_uses: int = int(action_data["max_uses_per_turn"])
		var special_type: String = str(action_data["special_type"])
		var random_outcomes: Array = action_data["random_outcomes"]

		var preview_effects: Dictionary = base_effects
		var bonus_note: bool = false
		if has_bonus:
			var bonus_res: Dictionary = GameState.court_manager.apply_minister_bonus(
				_current_dept_id,
				base_effects
			)
			preview_effects = bonus_res["effects"]
			bonus_note = bool(bonus_res["bonus_triggered"])

		var effects_preview: String = _format_effects_preview(
			preview_effects,
			not random_outcomes.is_empty(),
			special_type,
			bonus_note
		)

		var check: Dictionary = GameState.can_execute_department_action(
			action_id,
			base_effects,
			conflict_group,
			max_uses
		)
		var can_run: bool = bool(check["ok"])
		var block_type: String = str(check["block_type"])
		var reason: String = str(check["reason"])

		if can_run:
			btn.disabled = false
			btn.tooltip_text = ""
			btn.add_theme_stylebox_override("disabled", _btn_disabled_style)
			btn.text = "【%s】  |  %s\n  %s" % [
				action_name,
				effects_preview,
				str(action_data["desc"]),
			]
		elif block_type == "conflict":
			btn.disabled = true
			btn.tooltip_text = reason
			btn.add_theme_stylebox_override("disabled", _btn_conflict_style)
			btn.add_theme_color_override("font_disabled_color", Color(0.56, 0.14, 0.12, 0.95))
			btn.text = "【%s】  [互斥锁定] %s\n  %s" % [
				action_name,
				reason,
				str(action_data["desc"]),
			]
		else:
			btn.disabled = true
			btn.tooltip_text = reason
			btn.add_theme_stylebox_override("disabled", _btn_disabled_style)
			btn.add_theme_color_override("font_disabled_color", Color(0.46, 0.42, 0.38, 0.90))
			btn.text = "【%s】  [%s]  |  %s\n  %s" % [
				action_name,
				reason,
				effects_preview,
				str(action_data["desc"]),
			]


func show_action_feedback(feedback_text: String) -> void:
	feedback_label.text = "【圣旨已下】%s" % feedback_text
	refresh_state()


func _refresh_minister_plaque() -> void:
	var info: Dictionary = GameState.court_manager.get_department_info(_current_dept_id)
	var minister: Dictionary = GameState.court_manager.get_minister(_current_dept_id)
	var stat_label: String = str(info["primary_stat_label"])

	if minister.is_empty():
		minister_plaque_label.text = "主官尚书：缺员（无加成，可赴【吏部】任免）"
		minister_plaque_label.add_theme_color_override("font_color", Color(0.56, 0.16, 0.14, 1.0))
		return

	var stat_val: int = GameState.court_manager.get_minister_core_stat_value(_current_dept_id)
	var has_bonus: bool = GameState.court_manager.has_minister_bonus(_current_dept_id)
	var badge: String = str(minister.get("title_badge", ""))
	var badge_prefix: String = "【%s】" % badge if not badge.is_empty() else ""

	if has_bonus:
		minister_plaque_label.text = "主官尚书：%s%s（%s） | 核心%s %d 【事半功倍 +20%%】" % [
			badge_prefix,
			str(minister["name"]),
			str(minister["trait"]),
			stat_label,
			stat_val,
		]
		minister_plaque_label.add_theme_color_override("font_color", Color(0.14, 0.42, 0.18, 1.0))
	else:
		minister_plaque_label.text = "主官尚书：%s%s（%s） | 核心%s %d（达 75 享 +20%% 加成）" % [
			badge_prefix,
			str(minister["name"]),
			str(minister["trait"]),
			stat_label,
			stat_val,
		]
		minister_plaque_label.add_theme_color_override("font_color", Color(0.38, 0.24, 0.12, 1.0))


func _load_actions(data_path: String) -> void:
	_all_actions.clear()
	if not FileAccess.file_exists(data_path):
		push_warning("CourtActionPanel: 找不到政务配置文件 %s" % data_path)
		return

	var raw_text: String = FileAccess.get_file_as_string(data_path)
	if raw_text.is_empty():
		push_warning("CourtActionPanel: 政务配置文件为空 %s" % data_path)
		return

	var json_parser: JSON = JSON.new()
	var parse_err: Error = json_parser.parse(raw_text)
	if parse_err != OK:
		push_error(
			"CourtActionPanel: JSON 解析失败 (%s 第 %d 行): %s" % [
				data_path,
				json_parser.get_error_line(),
				json_parser.get_error_message(),
			]
		)
		return

	var raw_list: Array = []
	var parsed: Variant = json_parser.data
	if parsed is Array:
		raw_list = parsed
	elif parsed is Dictionary:
		var root_dict: Dictionary = parsed
		if root_dict.has("actions") and root_dict["actions"] is Array:
			raw_list = root_dict["actions"]

	for i: int in range(raw_list.size()):
		var sanitized: Dictionary = _sanitize_action(raw_list[i], i + 1)
		if not sanitized.is_empty():
			_all_actions.append(sanitized)


func _sanitize_action(raw_item: Variant, index: int) -> Dictionary:
	if not (raw_item is Dictionary):
		return {}

	var item: Dictionary = raw_item
	var action_id: String = _read_string(item, "id", "court_action_%d" % index)
	var department: String = _read_string(item, "department", "revenue")
	if not CourtManager.DEPARTMENT_ORDER.has(department):
		department = "revenue"
	var action_name: String = _read_string(item, "name", "朝廷政务 %d" % index)
	var desc: String = _read_string(item, "desc", "下旨施行该项政务。")
	var max_uses: int = maxi(1, _to_int(item.get("max_uses_per_turn", 1)))
	var conflict_group: String = _read_string(item, "conflict_group", "")
	var special_type: String = _read_string(item, "special_type", "")
	var feedback: String = _read_string(item, "feedback", "旨意已下，六部遵旨办理。")
	var base_effects: Dictionary = _sanitize_effects(item.get("effects", {}))

	var clean_outcomes: Array[Dictionary] = []
	if item.has("random_outcomes") and item["random_outcomes"] is Array:
		var raw_outcomes: Array = item["random_outcomes"]
		for raw_out: Variant in raw_outcomes:
			if not (raw_out is Dictionary):
				continue
			var out_dict: Dictionary = raw_out
			clean_outcomes.append({
				"effects": _sanitize_effects(out_dict.get("effects", {})),
				"feedback": _read_string(out_dict, "feedback", feedback),
			})

	return {
		"id": action_id,
		"department": department,
		"name": action_name,
		"desc": desc,
		"max_uses_per_turn": max_uses,
		"conflict_group": conflict_group,
		"special_type": special_type,
		"effects": base_effects,
		"feedback": feedback,
		"random_outcomes": clean_outcomes,
	}


func _sanitize_effects(raw_effects: Variant) -> Dictionary:
	var result: Dictionary = {}
	if not (raw_effects is Dictionary):
		return result
	var dict: Dictionary = raw_effects
	for key: String in EFFECT_ORDER:
		if dict.has(key):
			var val: int = _to_int(dict[key])
			if val != 0:
				result[key] = val
	return result


func _rebuild_department_actions() -> void:
	for child: Node in actions_container.get_children():
		child.queue_free()
	_visible_actions.clear()
	_action_buttons.clear()

	for action_data: Dictionary in _all_actions:
		if str(action_data["department"]) == _current_dept_id:
			_visible_actions.append(action_data)

	for i: int in range(_visible_actions.size()):
		var btn: Button = Button.new()
		btn.name = "DeptActionBtn_%d" % (i + 1)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 68.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_color_override("font_color", Color(0.22, 0.12, 0.08, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.48, 0.10, 0.08, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.32, 0.08, 0.06, 1.0))
		btn.add_theme_color_override("font_disabled_color", Color(0.46, 0.42, 0.38, 0.90))
		btn.add_theme_stylebox_override("normal", _btn_normal_style)
		btn.add_theme_stylebox_override("hover", _btn_hover_style)
		btn.add_theme_stylebox_override("pressed", _btn_pressed_style)
		btn.add_theme_stylebox_override("focus", _btn_hover_style)
		btn.add_theme_stylebox_override("disabled", _btn_disabled_style)

		btn.pressed.connect(_on_action_button_pressed.bind(i))
		actions_container.add_child(btn)
		_action_buttons.append(btn)


func _on_action_button_pressed(action_index: int) -> void:
	if action_index < 0 or action_index >= _visible_actions.size():
		return

	var action_data: Dictionary = _visible_actions[action_index]
	var action_id: String = str(action_data["id"])
	var action_name: String = str(action_data["name"])
	var base_effects: Dictionary = action_data["effects"]
	var conflict_group: String = str(action_data["conflict_group"])
	var max_uses: int = int(action_data["max_uses_per_turn"])
	var special_type: String = str(action_data["special_type"])

	var check: Dictionary = GameState.can_execute_department_action(
		action_id,
		base_effects,
		conflict_group,
		max_uses
	)
	if not bool(check["ok"]):
		refresh_state()
		return

	var final_effects: Dictionary = base_effects.duplicate(true)
	var final_feedback: String = str(action_data["feedback"])
	var random_outcomes: Array = action_data["random_outcomes"]

	if not random_outcomes.is_empty():
		var pick_idx: int = _rng.randi_range(0, random_outcomes.size() - 1)
		var chosen: Dictionary = random_outcomes[pick_idx]
		var extra_effects: Dictionary = chosen["effects"]
		for key: String in EFFECT_ORDER:
			if extra_effects.has(key):
				var base_val: int = _to_int(final_effects.get(key, 0))
				var extra_val: int = _to_int(extra_effects[key])
				var merged: int = base_val + extra_val
				if merged != 0:
					final_effects[key] = merged
				else:
					final_effects.erase(key)
		final_feedback = str(chosen["feedback"])

	action_selected.emit(
		_current_dept_id,
		action_id,
		action_name,
		final_effects,
		conflict_group,
		max_uses,
		special_type,
		final_feedback
	)


func _on_open_roster_button_pressed() -> void:
	visible = false
	open_roster_requested.emit(_current_dept_id)


func _on_close_button_pressed() -> void:
	visible = false
	closed.emit()


func _format_effects_preview(
	effects: Dictionary,
	has_random_outcomes: bool,
	special_type: String,
	bonus_applied: bool
) -> String:
	var parts: Array[String] = []
	for key: String in EFFECT_ORDER:
		if not effects.has(key):
			continue
		var delta: int = _to_int(effects[key])
		if delta == 0:
			continue
		var sign_prefix: String = "+" if delta > 0 else ""
		parts.append("%s %s%d" % [EFFECT_LABELS[key], sign_prefix, delta])

	if special_type == "imperial_exam":
		parts.append("开启殿试十选放榜")
	elif special_type == "capital_audit":
		parts.append("考课加忠/查贪追赃")
	if has_random_outcomes:
		parts.append("随机奇遇")
	if bonus_applied:
		parts.append("★含尚书+20%")

	if parts.is_empty():
		return "无直接消耗"
	return " / ".join(PackedStringArray(parts))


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


func _build_button_styles() -> void:
	_btn_normal_style = StyleBoxFlat.new()
	_btn_normal_style.bg_color = Color(0.90, 0.83, 0.67, 1.0)
	_btn_normal_style.border_color = Color(0.56, 0.36, 0.18, 0.9)
	_btn_normal_style.set_border_width_all(2)
	_btn_normal_style.set_corner_radius_all(4)
	_btn_normal_style.content_margin_left = 14.0
	_btn_normal_style.content_margin_top = 8.0
	_btn_normal_style.content_margin_right = 14.0
	_btn_normal_style.content_margin_bottom = 8.0

	_btn_hover_style = _btn_normal_style.duplicate() as StyleBoxFlat
	_btn_hover_style.bg_color = Color(0.95, 0.88, 0.66, 1.0)
	_btn_hover_style.border_color = Color(0.68, 0.18, 0.14, 1.0)

	_btn_pressed_style = _btn_normal_style.duplicate() as StyleBoxFlat
	_btn_pressed_style.bg_color = Color(0.84, 0.74, 0.54, 1.0)
	_btn_pressed_style.border_color = Color(0.50, 0.12, 0.10, 1.0)

	_btn_disabled_style = _btn_normal_style.duplicate() as StyleBoxFlat
	_btn_disabled_style.bg_color = Color(0.81, 0.78, 0.71, 0.76)
	_btn_disabled_style.border_color = Color(0.56, 0.52, 0.46, 0.65)

	_btn_conflict_style = _btn_normal_style.duplicate() as StyleBoxFlat
	_btn_conflict_style.bg_color = Color(0.88, 0.78, 0.75, 0.82)
	_btn_conflict_style.border_color = Color(0.68, 0.24, 0.20, 0.85)
