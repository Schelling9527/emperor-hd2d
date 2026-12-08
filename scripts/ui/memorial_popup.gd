class_name MemorialPopup
extends Control

## 独立奏折审批弹窗：展示单份奏折、动态渲染决策按钮，并通过信号向上层汇报批复结果。

signal option_selected(effects: Dictionary, result_text: String)
signal closed
signal deferred

const EFFECT_LABELS: Dictionary[String, String] = {
	"treasury": "国库",
	"grain": "粮草",
	"popularity": "民心",
}
const EFFECT_ORDER: Array[String] = ["treasury", "grain", "popularity"]

@onready var progress_label: Label = %ProgressLabel
@onready var defer_button: Button = %DeferButton
@onready var title_label: Label = %TitleLabel
@onready var sender_label: Label = %SenderLabel
@onready var content_label: Label = %ContentLabel
@onready var options_container: VBoxContainer = %OptionsContainer
@onready var feedback_container: VBoxContainer = %FeedbackContainer
@onready var feedback_label: Label = %FeedbackLabel
@onready var effect_summary_label: Label = %EffectSummaryLabel
@onready var continue_button: Button = %ContinueButton

var _has_more_memorials: bool = false
var _option_normal_style: StyleBoxFlat
var _option_hover_style: StyleBoxFlat
var _option_pressed_style: StyleBoxFlat
var _portrait_frame_style: StyleBoxFlat
var _sender_portrait_frame: PanelContainer
var _sender_portrait_rect: TextureRect
var _emperor_portrait_frame: PanelContainer
var _emperor_portrait_rect: TextureRect
var _decree_caption_label: Label


func _ready() -> void:
	_build_option_button_styles()
	_setup_portrait_widgets()
	defer_button.pressed.connect(_on_defer_button_pressed)
	continue_button.pressed.connect(_on_continue_button_pressed)
	visible = false


func open_memorial(
	memorial_data: Dictionary,
	current_index: int = 1,
	total_count: int = 1
) -> void:
	_has_more_memorials = current_index < total_count

	var title_text: String = str(memorial_data.get("title", "无题奏折"))
	var sender_text: String = str(memorial_data.get("sender", "朝中大臣"))
	var body_text: String = str(memorial_data.get("content", ""))

	progress_label.text = "【早朝奏折 · 第 %d / %d 份】" % [current_index, maxi(1, total_count)]
	title_label.text = title_text
	sender_label.text = "呈奏：%s" % sender_text
	content_label.text = body_text

	_refresh_memorial_portraits(memorial_data, sender_text)
	_rebuild_option_buttons(memorial_data)

	defer_button.visible = true
	options_container.visible = true
	feedback_container.visible = false
	if _decree_caption_label != null:
		_decree_caption_label.text = "【御批宸断】请陛下斟酌国本，朱批裁决"
	visible = true


func _rebuild_option_buttons(memorial_data: Dictionary) -> void:
	for child: Node in options_container.get_children():
		child.queue_free()

	var raw_options: Variant = memorial_data.get("options", [])
	var options_list: Array = raw_options if raw_options is Array else []

	if options_list.is_empty():
		options_list = [{
			"label": "准奏施行",
			"effects": {},
			"result_text": "旨意已下，群臣领命退班。",
		}]

	for i: int in range(options_list.size()):
		var raw_opt: Variant = options_list[i]
		if not (raw_opt is Dictionary):
			continue
		var opt: Dictionary = raw_opt
		var opt_label: String = str(opt.get("label", "批复方案 %d" % (i + 1)))
		var opt_result: String = str(opt.get("result_text", "圣旨既下，各部遵旨办理。"))
		var raw_effects: Variant = opt.get("effects", {})
		var opt_effects: Dictionary = raw_effects if raw_effects is Dictionary else {}

		var btn: Button = Button.new()
		btn.name = "OptionButton_%d" % (i + 1)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 56.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var effects_hint: String = _format_effects_text(opt_effects)
		if effects_hint.is_empty():
			btn.text = "  %d. %s" % [i + 1, opt_label]
		else:
			btn.text = "  %d. %s\n      影响：%s" % [i + 1, opt_label, effects_hint]

		btn.add_theme_font_size_override("font_size", 16)
		btn.add_theme_color_override("font_color", Color(0.22, 0.12, 0.08, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.45, 0.10, 0.08, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.32, 0.08, 0.06, 1.0))
		btn.add_theme_stylebox_override("normal", _option_normal_style)
		btn.add_theme_stylebox_override("hover", _option_hover_style)
		btn.add_theme_stylebox_override("pressed", _option_pressed_style)
		btn.add_theme_stylebox_override("focus", _option_hover_style)

		var effects_copy: Dictionary = opt_effects.duplicate(true)
		btn.pressed.connect(_on_option_button_pressed.bind(effects_copy, opt_result))
		options_container.add_child(btn)


func _on_option_button_pressed(effects: Dictionary, result_text: String) -> void:
	defer_button.visible = false
	options_container.visible = false
	feedback_container.visible = true

	feedback_label.text = "【朱批已下】%s" % result_text
	var effects_text: String = _format_effects_text(effects)
	if effects_text.is_empty():
		effect_summary_label.text = "国力变动：无明显数值增减"
	else:
		effect_summary_label.text = "国力变动：%s" % effects_text

	continue_button.text = "宣旨归班" if _has_more_memorials else "批毕归案"
	if _decree_caption_label != null:
		_decree_caption_label.text = "【圣旨已下】朱批既定，群臣谨遵圣裁"
	if _emperor_portrait_rect != null:
		var smile_tex: Texture2D = HD2DCharacterBuilder.get_emperor_portrait_texture("smile", GameState.year)
		if smile_tex != null:
			_emperor_portrait_rect.texture = smile_tex
	option_selected.emit(effects, result_text)


func _on_continue_button_pressed() -> void:
	visible = false
	closed.emit()


func _on_defer_button_pressed() -> void:
	visible = false
	deferred.emit()


func _format_effects_text(effects: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for key: String in EFFECT_ORDER:
		if not effects.has(key):
			continue
		var delta: int = _to_int(effects[key])
		if delta == 0:
			continue
		var label_name: String = EFFECT_LABELS[key]
		var sign_prefix: String = "+" if delta > 0 else ""
		parts.append("%s %s%d" % [label_name, sign_prefix, delta])
	return "  /  ".join(parts)


func _to_int(value: Variant) -> int:
	if value is int:
		return value
	if value is float:
		return roundi(value)
	return 0


func _build_option_button_styles() -> void:
	_option_normal_style = StyleBoxFlat.new()
	_option_normal_style.bg_color = Color(0.90, 0.83, 0.67, 1.0)
	_option_normal_style.border_color = Color(0.56, 0.36, 0.18, 0.9)
	_option_normal_style.set_border_width_all(2)
	_option_normal_style.set_corner_radius_all(4)
	_option_normal_style.content_margin_left = 14.0
	_option_normal_style.content_margin_top = 10.0
	_option_normal_style.content_margin_right = 14.0
	_option_normal_style.content_margin_bottom = 10.0

	_option_hover_style = _option_normal_style.duplicate() as StyleBoxFlat
	_option_hover_style.bg_color = Color(0.95, 0.87, 0.65, 1.0)
	_option_hover_style.border_color = Color(0.68, 0.18, 0.14, 1.0)

	_option_pressed_style = _option_normal_style.duplicate() as StyleBoxFlat
	_option_pressed_style.bg_color = Color(0.84, 0.74, 0.54, 1.0)
	_option_pressed_style.border_color = Color(0.50, 0.12, 0.10, 1.0)

	_portrait_frame_style = StyleBoxFlat.new()
	_portrait_frame_style.bg_color = Color(0.24, 0.15, 0.10, 0.92)
	_portrait_frame_style.border_color = Color(0.76, 0.58, 0.24, 1.0)
	_portrait_frame_style.set_border_width_all(2)
	_portrait_frame_style.set_corner_radius_all(4)
	_portrait_frame_style.content_margin_left = 2.0
	_portrait_frame_style.content_margin_top = 2.0
	_portrait_frame_style.content_margin_right = 2.0
	_portrait_frame_style.content_margin_bottom = 2.0


func _setup_portrait_widgets() -> void:
	var vbox: VBoxContainer = sender_label.get_parent() as VBoxContainer
	if vbox == null:
		return

	# 1. 上奏人 52x52 像素头像框与姓名并排居中
	var sender_idx: int = sender_label.get_index()
	var sender_row: HBoxContainer = HBoxContainer.new()
	sender_row.name = "SenderPortraitRow"
	sender_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sender_row.add_theme_constant_override("separation", 12)
	vbox.add_child(sender_row)
	vbox.move_child(sender_row, sender_idx)

	_sender_portrait_frame = PanelContainer.new()
	_sender_portrait_frame.name = "SenderPortraitFrame"
	_sender_portrait_frame.custom_minimum_size = Vector2(52.0, 52.0)
	_sender_portrait_frame.add_theme_stylebox_override("panel", _portrait_frame_style)

	_sender_portrait_rect = TextureRect.new()
	_sender_portrait_rect.name = "SenderPortraitRect"
	_sender_portrait_rect.custom_minimum_size = Vector2(48.0, 48.0)
	_sender_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sender_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sender_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sender_portrait_frame.add_child(_sender_portrait_rect)
	sender_row.add_child(_sender_portrait_frame)

	vbox.remove_child(sender_label)
	sender_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sender_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sender_row.add_child(sender_label)

	# 2. 底部批复区域旁嵌入皇帝小头像（calm.png），增强君臣奏对氛围
	var opt_idx: int = options_container.get_index()
	var decree_row: HBoxContainer = HBoxContainer.new()
	decree_row.name = "EmperorDecreeRow"
	decree_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	decree_row.add_theme_constant_override("separation", 12)
	vbox.add_child(decree_row)
	vbox.move_child(decree_row, opt_idx)

	_emperor_portrait_frame = PanelContainer.new()
	_emperor_portrait_frame.name = "EmperorPortraitFrame"
	_emperor_portrait_frame.custom_minimum_size = Vector2(46.0, 46.0)
	_emperor_portrait_frame.add_theme_stylebox_override("panel", _portrait_frame_style)

	_emperor_portrait_rect = TextureRect.new()
	_emperor_portrait_rect.name = "EmperorPortraitRect"
	_emperor_portrait_rect.custom_minimum_size = Vector2(42.0, 42.0)
	_emperor_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emperor_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_emperor_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_emperor_portrait_frame.add_child(_emperor_portrait_rect)
	decree_row.add_child(_emperor_portrait_frame)

	_decree_caption_label = Label.new()
	_decree_caption_label.name = "DecreeCaptionLabel"
	_decree_caption_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_decree_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_decree_caption_label.add_theme_font_size_override("font_size", 15)
	_decree_caption_label.add_theme_color_override("font_color", Color(0.48, 0.14, 0.10, 1.0))
	_decree_caption_label.text = "【御批宸断】请陛下斟酌国本，朱批裁决"
	decree_row.add_child(_decree_caption_label)


func _refresh_memorial_portraits(memorial_data: Dictionary, sender_text: String) -> void:
	if _sender_portrait_rect != null and _sender_portrait_frame != null:
		var matched_official: Dictionary = {}
		if GameState.court_manager != null:
			matched_official = GameState.court_manager.find_official_by_name(sender_text)
		if matched_official.is_empty():
			matched_official = {
				"sender": sender_text,
				"role": str(memorial_data.get("role", "civil")),
				"id": str(memorial_data.get("id", sender_text)),
			}
		var sender_tex: Texture2D = HD2DCharacterBuilder.get_official_portrait_texture(matched_official, 0)
		_sender_portrait_rect.texture = sender_tex
		_sender_portrait_frame.visible = (sender_tex != null)

	if _emperor_portrait_rect != null and _emperor_portrait_frame != null:
		var emp_tex: Texture2D = HD2DCharacterBuilder.get_emperor_portrait_texture("calm", GameState.year)
		_emperor_portrait_rect.texture = emp_tex
		_emperor_portrait_frame.visible = (emp_tex != null)
