class_name ExamPopup
extends Control

## 礼部殿试放榜弹窗：展示 10 名贡士供勾选录取与手动钦点三甲，确认后向上层派发录取名单。

signal exam_confirmed(
	candidates: Array[Dictionary],
	admitted_ids: Array[String],
	manual_top_three: Dictionary
)

const TOP_THREE_RANKS: Array[String] = ["zhuangyuan", "bangyan", "tanhua"]
const TOP_THREE_LABELS: Dictionary[String, String] = {
	"zhuangyuan": "状元",
	"bangyan": "榜眼",
	"tanhua": "探花",
}

@onready var selected_count_label: Label = %SelectedCountLabel
@onready var select_all_button: Button = %SelectAllButton
@onready var clear_all_button: Button = %ClearAllButton
@onready var candidates_list: VBoxContainer = %CandidatesList
@onready var top_three_preview_label: Label = %TopThreePreviewLabel
@onready var confirm_button: Button = %ConfirmButton

var _candidates: Array[Dictionary] = []
var _admitted_map: Dictionary[String, bool] = {}
var _manual_top_three: Dictionary[String, String] = {}

var _checkbox_by_id: Dictionary[String, CheckBox] = {}
var _rank_buttons_by_id: Dictionary[String, Dictionary] = {}

var _row_normal_style: StyleBoxFlat
var _row_admitted_style: StyleBoxFlat
var _rank_btn_normal: StyleBoxFlat
var _rank_btn_active: StyleBoxFlat
var _portrait_frame_style: StyleBoxFlat


func _ready() -> void:
	_build_styles()
	select_all_button.pressed.connect(_on_select_all_pressed)
	clear_all_button.pressed.connect(_on_clear_all_pressed)
	confirm_button.pressed.connect(_on_confirm_pressed)
	visible = false


func open_exam(candidates: Array[Dictionary]) -> void:
	_candidates = []
	for cand: Dictionary in candidates:
		_candidates.append(cand.duplicate(true))

	_admitted_map.clear()
	_manual_top_three.clear()
	for rank_key: String in TOP_THREE_RANKS:
		_manual_top_three[rank_key] = ""

	# 默认预先勾选殿试前 3 名，便于玩家快速放榜或自由微调
	for i: int in range(_candidates.size()):
		var cid: String = str(_candidates[i].get("id", ""))
		_admitted_map[cid] = (i < 3)

	_rebuild_candidate_rows()
	_refresh_selection_visuals()
	visible = true


func close_exam() -> void:
	visible = false


func _rebuild_candidate_rows() -> void:
	for child: Node in candidates_list.get_children():
		child.queue_free()
	_checkbox_by_id.clear()
	_rank_buttons_by_id.clear()

	for i: int in range(_candidates.size()):
		var cand: Dictionary = _candidates[i]
		var cid: String = str(cand.get("id", ""))
		var score_val: int = int(cand.get("exam_score", 70))

		var card: PanelContainer = PanelContainer.new()
		card.name = "CandidateRow_%d" % (i + 1)
		card.set_meta("candidate_id", cid)
		card.add_theme_stylebox_override("panel", _row_normal_style)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var admit_cb: CheckBox = CheckBox.new()
		admit_cb.text = "录"
		admit_cb.button_pressed = _admitted_map.get(cid, false)
		admit_cb.custom_minimum_size = Vector2(54.0, 30.0)
		admit_cb.add_theme_font_size_override("font_size", 14)
		admit_cb.add_theme_color_override("font_color", Color(0.24, 0.12, 0.08, 1.0))
		admit_cb.add_theme_color_override("font_hover_color", Color(0.46, 0.12, 0.09, 1.0))
		admit_cb.add_theme_color_override("font_pressed_color", Color(0.46, 0.12, 0.09, 1.0))
		admit_cb.toggled.connect(_on_candidate_admit_toggled.bind(cid))
		row.add_child(admit_cb)
		_checkbox_by_id[cid] = admit_cb

		row.add_child(_create_candidate_portrait(cand, i))

		var name_lbl: Label = Label.new()
		name_lbl.custom_minimum_size = Vector2(168.0, 0.0)
		name_lbl.text = "%d. %s（%s）" % [i + 1, str(cand["name"]), str(cand["trait"])]
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color(0.20, 0.10, 0.07, 1.0))
		row.add_child(name_lbl)

		var score_lbl: Label = Label.new()
		score_lbl.custom_minimum_size = Vector2(76.0, 0.0)
		score_lbl.text = "殿试 %d" % score_val
		score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		score_lbl.add_theme_font_size_override("font_size", 15)
		if score_val >= 88:
			score_lbl.add_theme_color_override("font_color", Color(0.64, 0.12, 0.10, 1.0))
		else:
			score_lbl.add_theme_color_override("font_color", Color(0.38, 0.24, 0.12, 1.0))
		row.add_child(score_lbl)

		var stats_lbl: Label = Label.new()
		stats_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats_lbl.text = "政 %d   军 %d   廉 %d   忠 %d" % [
			int(cand["politics"]),
			int(cand["military"]),
			int(cand["integrity"]),
			int(cand["loyalty"]),
		]
		stats_lbl.add_theme_font_size_override("font_size", 14)
		stats_lbl.add_theme_color_override("font_color", Color(0.32, 0.21, 0.12, 1.0))
		row.add_child(stats_lbl)

		var rank_btn_map: Dictionary = {}
		for rank_key: String in TOP_THREE_RANKS:
			var r_btn: Button = Button.new()
			r_btn.text = TOP_THREE_LABELS[rank_key]
			r_btn.custom_minimum_size = Vector2(54.0, 30.0)
			r_btn.add_theme_font_size_override("font_size", 13)
			r_btn.pressed.connect(_on_rank_button_pressed.bind(cid, rank_key))
			row.add_child(r_btn)
			rank_btn_map[rank_key] = r_btn

		_rank_buttons_by_id[cid] = rank_btn_map
		candidates_list.add_child(card)


func _on_candidate_admit_toggled(toggled_on: bool, cid: String) -> void:
	_admitted_map[cid] = toggled_on
	if not toggled_on:
		for rank_key: String in TOP_THREE_RANKS:
			if _manual_top_three.get(rank_key, "") == cid:
				_manual_top_three[rank_key] = ""
	_refresh_selection_visuals()


func _on_rank_button_pressed(cid: String, rank_key: String) -> void:
	if _manual_top_three.get(rank_key, "") == cid:
		# 再次点击已钦点名次：取消钦点
		_manual_top_three[rank_key] = ""
	else:
		# 同一贡士只能担任一个三甲名次；同一名次全榜唯一
		for other_rank: String in TOP_THREE_RANKS:
			if _manual_top_three.get(other_rank, "") == cid:
				_manual_top_three[other_rank] = ""
		_manual_top_three[rank_key] = cid

		# 若该贡士尚未勾选录取，自动为其勾选
		if not _admitted_map.get(cid, false):
			_admitted_map[cid] = true
			if _checkbox_by_id.has(cid):
				_checkbox_by_id[cid].set_pressed_no_signal(true)

	_refresh_selection_visuals()


func _on_select_all_pressed() -> void:
	for cand: Dictionary in _candidates:
		var cid: String = str(cand.get("id", ""))
		_admitted_map[cid] = true
		if _checkbox_by_id.has(cid):
			_checkbox_by_id[cid].set_pressed_no_signal(true)
	_refresh_selection_visuals()


func _on_clear_all_pressed() -> void:
	for cand: Dictionary in _candidates:
		var cid: String = str(cand.get("id", ""))
		_admitted_map[cid] = false
		if _checkbox_by_id.has(cid):
			_checkbox_by_id[cid].set_pressed_no_signal(false)
	for rank_key: String in TOP_THREE_RANKS:
		_manual_top_three[rank_key] = ""
	_refresh_selection_visuals()


func _on_confirm_pressed() -> void:
	var admitted_ids: Array[String] = []
	for cand: Dictionary in _candidates:
		var cid: String = str(cand.get("id", ""))
		if _admitted_map.get(cid, false):
			admitted_ids.append(cid)

	var manual_copy: Dictionary = {}
	for rank_key: String in TOP_THREE_RANKS:
		var picked_id: String = _manual_top_three.get(rank_key, "")
		if not picked_id.is_empty():
			manual_copy[rank_key] = picked_id

	visible = false
	exam_confirmed.emit(_candidates.duplicate(true), admitted_ids, manual_copy)


func _refresh_selection_visuals() -> void:
	var admitted_count: int = 0
	var admitted_candidates: Array[Dictionary] = []

	for cand: Dictionary in _candidates:
		var cid: String = str(cand.get("id", ""))
		if _admitted_map.get(cid, false):
			admitted_count += 1
			admitted_candidates.append(cand)

	selected_count_label.text = "已勾选录取：%d / %d 人" % [admitted_count, _candidates.size()]

	# 刷新每行底色与三甲钦点按钮高亮态
	for child: Node in candidates_list.get_children():
		if not (child is PanelContainer):
			continue
		var card: PanelContainer = child
		var cid: String = str(card.get_meta("candidate_id", ""))
		var is_admitted: bool = _admitted_map.get(cid, false)
		card.add_theme_stylebox_override("panel", _row_admitted_style if is_admitted else _row_normal_style)

		if _rank_buttons_by_id.has(cid):
			var btn_map: Dictionary = _rank_buttons_by_id[cid]
			for rank_key: String in TOP_THREE_RANKS:
				var btn: Button = btn_map[rank_key] as Button
				var is_active: bool = (_manual_top_three.get(rank_key, "") == cid)
				btn.add_theme_stylebox_override("normal", _rank_btn_active if is_active else _rank_btn_normal)
				btn.add_theme_stylebox_override("hover", _rank_btn_active if is_active else _rank_btn_normal)
				btn.add_theme_stylebox_override("pressed", _rank_btn_active)
				btn.add_theme_color_override(
					"font_color",
					Color(0.99, 0.95, 0.80, 1.0) if is_active else Color(0.32, 0.18, 0.10, 1.0)
				)
				btn.add_theme_color_override(
					"font_hover_color",
					Color(1.0, 0.98, 0.88, 1.0) if is_active else Color(0.56, 0.12, 0.10, 1.0)
				)

	# 实时预览最终三甲归属（手动钦点 + 殿试分数自动补位）
	if admitted_candidates.is_empty():
		top_three_preview_label.text = "拟定三甲：尚未勾选录取贡士（确认后将空榜而归）"
		return

	var preview_ids: Dictionary[String, String] = {}
	var taken_ids: Dictionary[String, bool] = {}
	for rank_key: String in TOP_THREE_RANKS:
		var manual_id: String = _manual_top_three.get(rank_key, "")
		if not manual_id.is_empty() and _admitted_map.get(manual_id, false) and not taken_ids.has(manual_id):
			preview_ids[rank_key] = manual_id
			taken_ids[manual_id] = true

	for rank_key: String in TOP_THREE_RANKS:
		if preview_ids.has(rank_key):
			continue
		for cand: Dictionary in admitted_candidates:
			var cid: String = str(cand.get("id", ""))
			if not taken_ids.has(cid):
				preview_ids[rank_key] = cid
				taken_ids[cid] = true
				break

	var name_by_id: Dictionary[String, String] = {}
	for cand: Dictionary in admitted_candidates:
		name_by_id[str(cand.get("id", ""))] = str(cand.get("name", ""))

	var preview_parts: Array[String] = []
	for rank_key: String in TOP_THREE_RANKS:
		if not preview_ids.has(rank_key):
			continue
		var picked_id: String = preview_ids[rank_key]
		var tag: String = "钦点" if _manual_top_three.get(rank_key, "") == picked_id else "自动"
		preview_parts.append("%s【%s·%s】" % [TOP_THREE_LABELS[rank_key], name_by_id[picked_id], tag])

	top_three_preview_label.text = "拟定三甲：%s" % "   ".join(PackedStringArray(preview_parts))


func _build_styles() -> void:
	_row_normal_style = StyleBoxFlat.new()
	_row_normal_style.bg_color = Color(0.90, 0.85, 0.73, 0.82)
	_row_normal_style.border_color = Color(0.64, 0.48, 0.28, 0.65)
	_row_normal_style.set_border_width_all(1)
	_row_normal_style.set_corner_radius_all(4)
	_row_normal_style.content_margin_left = 10.0
	_row_normal_style.content_margin_top = 5.0
	_row_normal_style.content_margin_right = 10.0
	_row_normal_style.content_margin_bottom = 5.0

	_row_admitted_style = _row_normal_style.duplicate() as StyleBoxFlat
	_row_admitted_style.bg_color = Color(0.96, 0.90, 0.71, 0.98)
	_row_admitted_style.border_color = Color(0.72, 0.46, 0.16, 0.95)
	_row_admitted_style.set_border_width_all(2)

	_rank_btn_normal = StyleBoxFlat.new()
	_rank_btn_normal.bg_color = Color(0.86, 0.80, 0.66, 0.92)
	_rank_btn_normal.border_color = Color(0.56, 0.40, 0.22, 0.85)
	_rank_btn_normal.set_border_width_all(1)
	_rank_btn_normal.set_corner_radius_all(3)
	_rank_btn_normal.content_margin_left = 6.0
	_rank_btn_normal.content_margin_right = 6.0

	_rank_btn_active = StyleBoxFlat.new()
	_rank_btn_active.bg_color = Color(0.62, 0.16, 0.12, 1.0)
	_rank_btn_active.border_color = Color(0.92, 0.74, 0.30, 1.0)
	_rank_btn_active.set_border_width_all(2)
	_rank_btn_active.set_corner_radius_all(3)
	_rank_btn_active.content_margin_left = 6.0
	_rank_btn_active.content_margin_right = 6.0

	_portrait_frame_style = StyleBoxFlat.new()
	_portrait_frame_style.bg_color = Color(0.24, 0.15, 0.10, 0.90)
	_portrait_frame_style.border_color = Color(0.74, 0.56, 0.24, 0.95)
	_portrait_frame_style.set_border_width_all(1)
	_portrait_frame_style.set_corner_radius_all(3)
	_portrait_frame_style.content_margin_left = 2.0
	_portrait_frame_style.content_margin_top = 2.0
	_portrait_frame_style.content_margin_right = 2.0
	_portrait_frame_style.content_margin_bottom = 2.0


func _create_candidate_portrait(cand: Dictionary, row_index: int) -> PanelContainer:
	var frame: PanelContainer = PanelContainer.new()
	frame.custom_minimum_size = Vector2(36.0, 36.0)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", _portrait_frame_style)

	# 贡士按文/武倾向取 civil_young 或 military_young 的年轻头像（p_00..p_02 轮换微表情）
	var portrait_tex: Texture2D = HD2DCharacterBuilder.get_official_portrait_texture(cand, row_index % 3)
	if portrait_tex != null:
		var tex_rect: TextureRect = TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(32.0, 32.0)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.texture = portrait_tex
		frame.add_child(tex_rect)
	else:
		var fallback_lbl: Label = Label.new()
		fallback_lbl.text = "士"
		fallback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback_lbl.add_theme_font_size_override("font_size", 13)
		fallback_lbl.add_theme_color_override("font_color", Color(0.78, 0.68, 0.52, 0.9))
		frame.add_child(fallback_lbl)

	return frame
