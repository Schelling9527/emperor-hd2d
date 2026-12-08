class_name CourtRosterPopup
extends Control

## 朝廷官制与任免弹窗：支持【中央朝堂】与【地方大员】切换、无限任免与中央动荡预警/惩罚反馈。

signal roster_changed
signal closed

const COLOR_NORMAL_STATUS: Color = Color(0.36, 0.22, 0.12, 1.0)
const COLOR_WARNING_STATUS: Color = Color(0.84, 0.34, 0.05, 1.0)
const COLOR_TURMOIL_STATUS: Color = Color(0.72, 0.08, 0.08, 1.0)

@onready var close_button: Button = %CloseButton
@onready var turmoil_status_label: Label = %TurmoilStatusLabel
@onready var selected_dept_label: Label = %SelectedDeptLabel
@onready var central_tab_button: Button = %CentralTabButton
@onready var local_tab_button: Button = %LocalTabButton
@onready var ministries_list: VBoxContainer = %MinistriesList
@onready var reserves_list: VBoxContainer = %ReservesList
@onready var roster_feedback_label: Label = %RosterFeedbackLabel

var _current_scope: String = CourtManager.SCOPE_CENTRAL
var _selected_pos_id: String = "personnel"

var _card_style: StyleBoxFlat
var _card_selected_style: StyleBoxFlat
var _small_btn_normal: StyleBoxFlat
var _small_btn_hover: StyleBoxFlat
var _tab_active_style: StyleBoxFlat
var _tab_inactive_style: StyleBoxFlat
var _portrait_frame_style: StyleBoxFlat


func _ready() -> void:
	_build_styles()
	close_button.pressed.connect(_on_close_button_pressed)
	central_tab_button.pressed.connect(_on_scope_tab_pressed.bind(CourtManager.SCOPE_CENTRAL))
	local_tab_button.pressed.connect(_on_scope_tab_pressed.bind(CourtManager.SCOPE_LOCAL))
	visible = false


func open_roster(initial_pos_id: String = "personnel") -> void:
	if GameState.court_manager != null:
		_current_scope = GameState.court_manager.get_position_scope(initial_pos_id)
		_selected_pos_id = initial_pos_id
		_ensure_selected_position_in_scope()
	else:
		_current_scope = CourtManager.SCOPE_CENTRAL
		_selected_pos_id = "personnel"

	roster_feedback_label.text = "任免不限次数：调动地方大员无动荡惩罚；单回合调动中央重臣超过 %d 名将引发朝廷动荡。" % GameState.CENTRAL_TURMOIL_THRESHOLD
	roster_feedback_label.add_theme_color_override("font_color", COLOR_NORMAL_STATUS)
	refresh_roster()
	visible = true


func close_roster() -> void:
	visible = false


func refresh_roster() -> void:
	if GameState.court_manager == null:
		return

	_ensure_selected_position_in_scope()
	_refresh_turmoil_banner()
	_refresh_scope_tabs()

	var pos_info: Dictionary = GameState.court_manager.get_department_info(_selected_pos_id)
	var scope_text: String = "中央朝堂" if _current_scope == CourtManager.SCOPE_CENTRAL else "地方大员 · 调动无动荡"
	selected_dept_label.text = "当前拟任官职：%s（%s · 核心：%s）" % [
		str(pos_info["title"]),
		scope_text,
		str(pos_info["primary_stat_label"]),
	]

	_rebuild_positions_list()
	_rebuild_reserves_list()


func _refresh_turmoil_banner() -> void:
	var count: int = GameState.central_appointments_this_turn
	var threshold: int = GameState.CENTRAL_TURMOIL_THRESHOLD
	turmoil_status_label.text = "本回合中央任免：%d 名（超 %d 名将引发朝廷动荡）" % [count, threshold]

	if count > threshold:
		turmoil_status_label.add_theme_color_override("font_color", COLOR_TURMOIL_STATUS)
	elif count == threshold:
		turmoil_status_label.add_theme_color_override("font_color", COLOR_WARNING_STATUS)
	else:
		turmoil_status_label.add_theme_color_override("font_color", COLOR_NORMAL_STATUS)


func _refresh_scope_tabs() -> void:
	var central_count: int = GameState.court_manager.get_positions_by_scope(CourtManager.SCOPE_CENTRAL).size()
	var local_count: int = GameState.court_manager.get_positions_by_scope(CourtManager.SCOPE_LOCAL).size()
	central_tab_button.text = "【中央朝堂 (%d)】" % central_count
	local_tab_button.text = "【地方大员 (%d)】" % local_count

	var is_central: bool = (_current_scope == CourtManager.SCOPE_CENTRAL)
	central_tab_button.add_theme_stylebox_override("normal", _tab_active_style if is_central else _tab_inactive_style)
	central_tab_button.add_theme_stylebox_override("hover", _tab_active_style if is_central else _tab_inactive_style)
	central_tab_button.add_theme_color_override(
		"font_color",
		Color(0.98, 0.93, 0.78, 1.0) if is_central else Color(0.28, 0.16, 0.10, 1.0)
	)

	local_tab_button.add_theme_stylebox_override("normal", _tab_inactive_style if is_central else _tab_active_style)
	local_tab_button.add_theme_stylebox_override("hover", _tab_inactive_style if is_central else _tab_active_style)
	local_tab_button.add_theme_color_override(
		"font_color",
		Color(0.28, 0.16, 0.10, 1.0) if is_central else Color(0.98, 0.93, 0.78, 1.0)
	)


func _ensure_selected_position_in_scope() -> void:
	var scope_positions: Array[Dictionary] = GameState.court_manager.get_positions_by_scope(_current_scope)
	for pos: Dictionary in scope_positions:
		if str(pos["id"]) == _selected_pos_id:
			return
	if not scope_positions.is_empty():
		_selected_pos_id = str(scope_positions[0]["id"])


func _rebuild_positions_list() -> void:
	for child: Node in ministries_list.get_children():
		child.queue_free()

	var scope_positions: Array[Dictionary] = GameState.court_manager.get_positions_by_scope(_current_scope)
	for info: Dictionary in scope_positions:
		var pos_id: String = str(info["id"])
		var holder: Dictionary = GameState.court_manager.get_minister(pos_id)
		var is_selected: bool = (pos_id == _selected_pos_id)

		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_selected_style if is_selected else _card_style)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		row.add_child(_create_portrait_widget(holder, 40))

		var info_col: VBoxContainer = VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_col.add_theme_constant_override("separation", 2)
		row.add_child(info_col)

		var header_lbl: Label = Label.new()
		header_lbl.add_theme_font_size_override("font_size", 15)
		if holder.is_empty():
			header_lbl.text = "%s：缺员" % str(info["title"])
			header_lbl.add_theme_color_override("font_color", Color(0.56, 0.16, 0.14, 1.0))
		else:
			var has_bonus: bool = (
				CourtManager.DEPARTMENT_ORDER.has(pos_id)
				and GameState.court_manager.has_minister_bonus(pos_id)
			)
			var bonus_tag: String = " ★事半功倍" if has_bonus else ""
			var badge: String = str(holder.get("title_badge", ""))
			var badge_prefix: String = "【%s】" % badge if not badge.is_empty() else ""
			header_lbl.text = "%s：%s%s（%s）%s" % [
				str(info["title"]),
				badge_prefix,
				str(holder["name"]),
				str(holder["trait"]),
				bonus_tag,
			]
			header_lbl.add_theme_color_override("font_color", Color(0.22, 0.10, 0.08, 1.0))
		info_col.add_child(header_lbl)

		var stats_lbl: Label = Label.new()
		stats_lbl.add_theme_font_size_override("font_size", 13)
		if holder.is_empty():
			stats_lbl.text = str(info["duty"])
			stats_lbl.add_theme_color_override("font_color", Color(0.46, 0.34, 0.24, 1.0))
		else:
			var integrity_val: int = int(holder["integrity"])
			var corrupt_warn: String = " [贪]" if integrity_val < CourtManager.AUDIT_CORRUPTION_THRESHOLD else ""
			stats_lbl.text = "政 %d  军 %d  廉 %d%s  忠 %d" % [
				int(holder["politics"]),
				int(holder["military"]),
				integrity_val,
				corrupt_warn,
				int(holder["loyalty"]),
			]
			stats_lbl.add_theme_color_override("font_color", Color(0.36, 0.24, 0.14, 1.0))
		info_col.add_child(stats_lbl)

		var select_btn: Button = _create_small_button("已选" if is_selected else "选此职")
		select_btn.disabled = is_selected
		select_btn.pressed.connect(_on_select_pos_pressed.bind(pos_id))
		row.add_child(select_btn)

		if not holder.is_empty():
			var dismiss_btn: Button = _create_small_button("罢免")
			dismiss_btn.pressed.connect(_on_dismiss_pressed.bind(pos_id))
			row.add_child(dismiss_btn)

		ministries_list.add_child(card)


func _rebuild_reserves_list() -> void:
	for child: Node in reserves_list.get_children():
		child.queue_free()

	var reserves: Array[Dictionary] = GameState.court_manager.get_reserve_officials()
	if reserves.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "当前候补官库空缺，可往【礼部】行“开科取士”殿试录才。"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 14)
		empty_lbl.add_theme_color_override("font_color", Color(0.44, 0.30, 0.18, 1.0))
		reserves_list.add_child(empty_lbl)
		return

	var target_info: Dictionary = GameState.court_manager.get_department_info(_selected_pos_id)
	var target_short: String = str(target_info["short"])

	for off: Dictionary in reserves:
		var oid: String = str(off["id"])
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		row.add_child(_create_portrait_widget(off, 40))

		var info_col: VBoxContainer = VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_col.add_theme_constant_override("separation", 2)
		row.add_child(info_col)

		var badge: String = str(off.get("title_badge", ""))
		var badge_prefix: String = "【%s】" % badge if not badge.is_empty() else ""
		var name_lbl: Label = Label.new()
		name_lbl.text = "%s%s（%s）" % [badge_prefix, str(off["name"]), str(off["trait"])]
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color(0.22, 0.10, 0.08, 1.0))
		info_col.add_child(name_lbl)

		var stats_lbl: Label = Label.new()
		stats_lbl.text = "政 %d  军 %d  廉 %d  忠 %d" % [
			int(off["politics"]),
			int(off["military"]),
			int(off["integrity"]),
			int(off["loyalty"]),
		]
		stats_lbl.add_theme_font_size_override("font_size", 13)
		stats_lbl.add_theme_color_override("font_color", Color(0.36, 0.24, 0.14, 1.0))
		info_col.add_child(stats_lbl)

		var appoint_btn: Button = _create_small_button("任%s职" % target_short)
		appoint_btn.pressed.connect(_on_appoint_pressed.bind(oid, str(off["name"])))
		row.add_child(appoint_btn)

		reserves_list.add_child(card)


func _on_scope_tab_pressed(scope: String) -> void:
	_current_scope = scope
	_ensure_selected_position_in_scope()
	refresh_roster()


func _on_select_pos_pressed(pos_id: String) -> void:
	_selected_pos_id = pos_id
	refresh_roster()


func _on_appoint_pressed(official_id: String, official_name: String) -> void:
	if GameState.court_manager == null or GameState.is_game_ended:
		return
	var pos_info: Dictionary = GameState.court_manager.get_department_info(_selected_pos_id)
	var pos_scope: String = str(pos_info.get("scope", CourtManager.SCOPE_CENTRAL))
	var ok: bool = GameState.court_manager.appoint_minister(_selected_pos_id, official_id)
	if not ok:
		return

	var turmoil_res: Dictionary = GameState.record_appointment(pos_scope)
	var base_msg: String = "【任免旨下】已擢升【%s】出任%s！" % [official_name, str(pos_info["title"])]
	_display_appointment_feedback(base_msg, turmoil_res)
	refresh_roster()
	roster_changed.emit()


func _on_dismiss_pressed(pos_id: String) -> void:
	if GameState.court_manager == null or GameState.is_game_ended:
		return
	var pos_info: Dictionary = GameState.court_manager.get_department_info(pos_id)
	var pos_scope: String = str(pos_info.get("scope", CourtManager.SCOPE_CENTRAL))
	var prev: Dictionary = GameState.court_manager.get_minister(pos_id)
	var ok: bool = GameState.court_manager.dismiss_minister(pos_id)
	if not ok:
		return

	var turmoil_res: Dictionary = GameState.record_appointment(pos_scope)
	var base_msg: String = "【罢免旨下】已免去【%s】%s之职，退回候补官库。" % [
		str(prev.get("name", "原任官员")),
		str(pos_info["title"]),
	]
	_display_appointment_feedback(base_msg, turmoil_res)
	refresh_roster()
	roster_changed.emit()


func _display_appointment_feedback(base_msg: String, turmoil_res: Dictionary) -> void:
	var extra_msg: String = str(turmoil_res.get("message", ""))
	var is_turmoil: bool = bool(turmoil_res.get("turmoil_triggered", false))
	var is_warning: bool = bool(turmoil_res.get("warning", false))

	if extra_msg.is_empty():
		roster_feedback_label.text = base_msg
		roster_feedback_label.add_theme_color_override("font_color", COLOR_NORMAL_STATUS)
	else:
		roster_feedback_label.text = "%s\n%s" % [base_msg, extra_msg]
		roster_feedback_label.add_theme_color_override(
			"font_color",
			COLOR_TURMOIL_STATUS if is_turmoil else (COLOR_WARNING_STATUS if is_warning else COLOR_NORMAL_STATUS)
		)


func _on_close_button_pressed() -> void:
	visible = false
	closed.emit()


func _create_small_button(label_text: String) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(64.0, 32.0)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.86, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.75, 0.70, 0.62, 0.85))
	btn.add_theme_stylebox_override("normal", _small_btn_normal)
	btn.add_theme_stylebox_override("hover", _small_btn_hover)
	btn.add_theme_stylebox_override("pressed", _small_btn_normal)
	btn.add_theme_stylebox_override("disabled", _small_btn_normal)
	return btn


func _build_styles() -> void:
	_card_style = StyleBoxFlat.new()
	_card_style.bg_color = Color(0.91, 0.85, 0.71, 0.92)
	_card_style.border_color = Color(0.62, 0.44, 0.24, 0.8)
	_card_style.set_border_width_all(1)
	_card_style.set_corner_radius_all(4)
	_card_style.content_margin_left = 10.0
	_card_style.content_margin_top = 6.0
	_card_style.content_margin_right = 10.0
	_card_style.content_margin_bottom = 6.0

	_card_selected_style = _card_style.duplicate() as StyleBoxFlat
	_card_selected_style.bg_color = Color(0.96, 0.89, 0.67, 1.0)
	_card_selected_style.border_color = Color(0.64, 0.16, 0.13, 1.0)
	_card_selected_style.set_border_width_all(2)

	_small_btn_normal = StyleBoxFlat.new()
	_small_btn_normal.bg_color = Color(0.50, 0.15, 0.13, 0.95)
	_small_btn_normal.border_color = Color(0.80, 0.62, 0.26, 0.95)
	_small_btn_normal.set_border_width_all(1)
	_small_btn_normal.set_corner_radius_all(3)
	_small_btn_normal.content_margin_left = 8.0
	_small_btn_normal.content_margin_right = 8.0

	_small_btn_hover = _small_btn_normal.duplicate() as StyleBoxFlat
	_small_btn_hover.bg_color = Color(0.62, 0.20, 0.15, 1.0)

	_tab_active_style = StyleBoxFlat.new()
	_tab_active_style.bg_color = Color(0.54, 0.14, 0.12, 1.0)
	_tab_active_style.border_color = Color(0.84, 0.66, 0.28, 1.0)
	_tab_active_style.set_border_width_all(2)
	_tab_active_style.set_corner_radius_all(4)
	_tab_active_style.content_margin_left = 12.0
	_tab_active_style.content_margin_top = 5.0
	_tab_active_style.content_margin_right = 12.0
	_tab_active_style.content_margin_bottom = 5.0

	_tab_inactive_style = StyleBoxFlat.new()
	_tab_inactive_style.bg_color = Color(0.85, 0.79, 0.65, 0.92)
	_tab_inactive_style.border_color = Color(0.58, 0.42, 0.24, 0.85)
	_tab_inactive_style.set_border_width_all(1)
	_tab_inactive_style.set_corner_radius_all(4)
	_tab_inactive_style.content_margin_left = 12.0
	_tab_inactive_style.content_margin_top = 5.0
	_tab_inactive_style.content_margin_right = 12.0
	_tab_inactive_style.content_margin_bottom = 5.0

	_portrait_frame_style = StyleBoxFlat.new()
	_portrait_frame_style.bg_color = Color(0.24, 0.15, 0.10, 0.90)
	_portrait_frame_style.border_color = Color(0.74, 0.56, 0.24, 0.95)
	_portrait_frame_style.set_border_width_all(1)
	_portrait_frame_style.set_corner_radius_all(3)
	_portrait_frame_style.content_margin_left = 2.0
	_portrait_frame_style.content_margin_top = 2.0
	_portrait_frame_style.content_margin_right = 2.0
	_portrait_frame_style.content_margin_bottom = 2.0


func _create_portrait_widget(official_data: Dictionary, size_px: int = 40) -> PanelContainer:
	var frame: PanelContainer = PanelContainer.new()
	frame.custom_minimum_size = Vector2(float(size_px), float(size_px))
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", _portrait_frame_style)

	var portrait_tex: Texture2D = null
	if not official_data.is_empty():
		portrait_tex = HD2DCharacterBuilder.get_official_portrait_texture(official_data, 0)

	if portrait_tex != null:
		var tex_rect: TextureRect = TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(float(size_px - 4), float(size_px - 4))
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.texture = portrait_tex
		frame.add_child(tex_rect)
	else:
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "缺"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 14)
		empty_lbl.add_theme_color_override("font_color", Color(0.72, 0.62, 0.46, 0.85))
		frame.add_child(empty_lbl)

	return frame
