class_name HudFeedbackOverlay
extends Control

## HUD 反馈覆盖层：负责顶部危机预警横条（闪烁提示）与数值变动飘字动画。

const CRISIS_POPULARITY_THRESHOLD: int = 20
const CRISIS_GRAIN_THRESHOLD: int = 100
const CRISIS_TREASURY_THRESHOLD: int = 150

const DELTA_ORDER: Array[String] = ["treasury", "grain", "popularity"]
const DELTA_LABELS: Dictionary[String, String] = {
	"treasury": "国库",
	"grain": "粮草",
	"popularity": "民心",
}
const DELTA_X_OFFSETS: Dictionary[String, float] = {
	"treasury": -135.0,
	"grain": 35.0,
	"popularity": 205.0,
}

const POSITIVE_TEXT_COLOR: Color = Color(0.44, 0.93, 0.58, 1.0)
const NEGATIVE_TEXT_COLOR: Color = Color(1.00, 0.34, 0.28, 1.0)
const OUTLINE_COLOR: Color = Color(0.08, 0.04, 0.03, 0.96)

const FLOAT_DISTANCE_Y: float = 46.0
const FLOAT_DURATION: float = 1.05
const CRISIS_PULSE_SPEED: float = 4.2

var _crisis_panel: PanelContainer
var _crisis_label: Label
var _float_layer: Control
var _pulse_time: float = 0.0


func _ready() -> void:
	name = "HudFeedbackOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_crisis_banner()
	_build_float_layer()
	refresh_crisis_warnings()


func _process(delta: float) -> void:
	if _crisis_panel != null and _crisis_panel.visible:
		_pulse_time += delta
		var pulse: float = 0.78 + 0.22 * (0.5 + 0.5 * sin(_pulse_time * CRISIS_PULSE_SPEED))
		_crisis_panel.modulate.a = pulse


func refresh_crisis_warnings() -> void:
	if _crisis_panel == null or _crisis_label == null:
		return

	var warnings: Array[String] = []
	if GameState.popularity <= CRISIS_POPULARITY_THRESHOLD:
		warnings.append("【危】民心将失")
	if GameState.grain <= CRISIS_GRAIN_THRESHOLD:
		warnings.append("【危】粮草告急")
	if GameState.treasury_zero_streak >= 1 and GameState.treasury <= CRISIS_TREASURY_THRESHOLD:
		warnings.append("【危】国库已竭，再空必亡")
	elif GameState.treasury <= CRISIS_TREASURY_THRESHOLD:
		warnings.append("【危】国库空虚")

	if warnings.is_empty():
		_crisis_panel.visible = false
		return

	_crisis_label.text = "   ·   ".join(PackedStringArray(warnings))
	_crisis_panel.visible = true


func spawn_floating_deltas(deltas: Dictionary) -> void:
	if _float_layer == null or deltas.is_empty():
		return

	var base_y: float = 104.0 if (_crisis_panel != null and _crisis_panel.visible) else 68.0
	var center_x: float = get_viewport_rect().size.x * 0.5
	var stagger_index: int = 0

	for key: String in DELTA_ORDER:
		if not deltas.has(key):
			continue
		var delta_val: int = _to_int(deltas[key])
		if delta_val == 0:
			continue

		var label_name: String = DELTA_LABELS[key]
		var sign_prefix: String = "+" if delta_val > 0 else ""
		var text_color: Color = POSITIVE_TEXT_COLOR if delta_val > 0 else NEGATIVE_TEXT_COLOR

		var float_label: Label = Label.new()
		float_label.name = "DeltaFloat_%s" % key
		float_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		float_label.text = "%s %s%d" % [label_name, sign_prefix, delta_val]
		float_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		float_label.add_theme_font_size_override("font_size", 20)
		float_label.add_theme_color_override("font_color", text_color)
		float_label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
		float_label.add_theme_constant_override("outline_size", 5)

		var x_offset: float = DELTA_X_OFFSETS[key]
		var start_pos: Vector2 = Vector2(
			center_x + x_offset - 64.0,
			base_y + float(stagger_index) * 8.0
		)
		float_label.position = start_pos
		float_label.custom_minimum_size = Vector2(128.0, 28.0)
		_float_layer.add_child(float_label)

		var tween: Tween = float_label.create_tween()
		tween.set_parallel(true)
		tween.tween_property(
			float_label,
			"position:y",
			start_pos.y - FLOAT_DISTANCE_Y,
			FLOAT_DURATION
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(
			float_label,
			"modulate:a",
			0.0,
			FLOAT_DURATION * 0.65
		).set_delay(FLOAT_DURATION * 0.35)
		tween.chain().tween_callback(float_label.queue_free)

		stagger_index += 1


func clear_floating_deltas() -> void:
	if _float_layer == null:
		return
	for child: Node in _float_layer.get_children():
		child.queue_free()


func _build_crisis_banner() -> void:
	_crisis_panel = PanelContainer.new()
	_crisis_panel.name = "CrisisWarningBanner"
	_crisis_panel.visible = false
	_crisis_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crisis_panel.anchor_left = 0.5
	_crisis_panel.anchor_right = 0.5
	_crisis_panel.anchor_top = 0.0
	_crisis_panel.anchor_bottom = 0.0
	_crisis_panel.offset_left = -280.0
	_crisis_panel.offset_right = 280.0
	_crisis_panel.offset_top = 64.0
	_crisis_panel.offset_bottom = 98.0
	_crisis_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.42, 0.07, 0.07, 0.90)
	style.border_color = Color(0.95, 0.34, 0.26, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 18.0
	style.content_margin_top = 4.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 4.0
	_crisis_panel.add_theme_stylebox_override("panel", style)

	_crisis_label = Label.new()
	_crisis_label.name = "CrisisLabel"
	_crisis_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crisis_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crisis_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_crisis_label.add_theme_font_size_override("font_size", 15)
	_crisis_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.86, 1.0))
	_crisis_panel.add_child(_crisis_label)

	add_child(_crisis_panel)


func _build_float_layer() -> void:
	_float_layer = Control.new()
	_float_layer.name = "FloatingDeltasLayer"
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_float_layer)


func _to_int(value: Variant) -> int:
	if value is int:
		return value
	if value is float:
		return roundi(value)
	return 0
