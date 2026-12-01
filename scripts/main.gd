extends Node3D

## HD-2D 金銮殿主场景控制器：挂载箱庭建筑/陈设/百官/宫灯、校准景深并驱动 3D 大臣出列上奏闭环。

const EMPEROR_CENTER_HEIGHT_OFFSET: float = 1.23
const DOF_BLUR_AMOUNT: float = 0.055
const DOF_NEAR_CLEAR_MARGIN: float = 7.0
const DOF_FAR_CLEAR_MARGIN: float = 1.8
const DOF_NEAR_TRANSITION: float = 4.0
const DOF_FAR_TRANSITION: float = 6.0

const MEMORIALS_PER_TURN: int = 2
const MEMORIAL_POPUP_SCENE: PackedScene = preload("res://scenes/ui/memorial_popup.tscn")

@onready var main_camera: Camera3D = $Camera3D
@onready var throne_hall: Node3D = $ThroneHall
@onready var emperor_sprite: Sprite3D = $EmperorSprite
@onready var hud_layer: CanvasLayer = $HUD
@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var next_turn_button: Button = $HUD/NextTurnButton

var _elapsed_time: float = 0.0
var _lanterns: Array[ThroneHallBuilder.LanternFlickerData] = []
var _emperor_idle: ThroneHallBuilder.CharacterIdleData

var _civil_officials: Array[CourtOfficial] = []
var _military_officials: Array[CourtOfficial] = []
var _all_officials: Array[CourtOfficial] = []
var _bound_officials_order: Array[CourtOfficial] = []

var _memorial_manager: MemorialManager
var _assign_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _turn_total_memorials: int = 0
var _completed_memorials_this_turn: int = 0
var _active_official: CourtOfficial = null
var _is_official_transitioning: bool = false

var _memorial_popup: MemorialPopup
var _review_memorials_button: Button
var _hint_panel: PanelContainer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _status_pulse_tween: Tween


func _ready() -> void:
	_assign_rng.randomize()
	_setup_emperor_sprite()
	_build_throne_hall_diorama()
	_calibrate_camera_dof()

	_memorial_manager = MemorialManager.new()
	_setup_memorial_ui()

	next_turn_button.pressed.connect(_on_next_turn_button_pressed)
	GameState.state_changed.connect(_on_game_state_changed)

	_refresh_hud()
	_draw_memorials_for_current_turn()


func _exit_tree() -> void:
	if is_instance_valid(GameState) and GameState.state_changed.is_connected(_on_game_state_changed):
		GameState.state_changed.disconnect(_on_game_state_changed)


func _process(delta: float) -> void:
	_elapsed_time += delta
	_update_lantern_flicker()
	_update_emperor_idle_breathing()


func _setup_emperor_sprite() -> void:
	var emperor_texture: ImageTexture = PixelSpriteFactory.create_emperor_texture()
	PixelSpriteFactory.configure_hd2d_sprite(emperor_sprite, emperor_texture)

	_emperor_idle = ThroneHallBuilder.CharacterIdleData.new()
	_emperor_idle.sprite = emperor_sprite
	_emperor_idle.base_scale = emperor_sprite.scale
	_emperor_idle.phase = 0.0
	_emperor_idle.speed = 1.65
	_emperor_idle.scale_y_amplitude = 0.016
	_emperor_idle.scale_x_amplitude = 0.005


func _build_throne_hall_diorama() -> void:
	var build_result: ThroneHallBuilder.BuildResult = ThroneHallBuilder.build_diorama(
		throne_hall,
		self
	)
	_lanterns = build_result.lanterns
	_civil_officials = build_result.civil_officials
	_military_officials = build_result.military_officials

	_all_officials.clear()
	_all_officials.append_array(_civil_officials)
	_all_officials.append_array(_military_officials)

	for official: CourtOfficial in _all_officials:
		official.clicked.connect(_on_official_clicked)


func _calibrate_camera_dof() -> void:
	var camera_attrs: CameraAttributesPractical = main_camera.attributes as CameraAttributesPractical
	if camera_attrs == null:
		camera_attrs = CameraAttributesPractical.new()
		main_camera.attributes = camera_attrs

	var emperor_focus_world: Vector3 = emperor_sprite.global_position + Vector3(
		0.0,
		EMPEROR_CENTER_HEIGHT_OFFSET,
		0.0
	)
	var emperor_focus_local: Vector3 = main_camera.to_local(emperor_focus_world)
	var focus_depth: float = maxf(2.0, -emperor_focus_local.z)

	camera_attrs.dof_blur_far_enabled = true
	camera_attrs.dof_blur_far_distance = focus_depth + DOF_FAR_CLEAR_MARGIN
	camera_attrs.dof_blur_far_transition = DOF_FAR_TRANSITION
	camera_attrs.dof_blur_near_enabled = true
	camera_attrs.dof_blur_near_distance = maxf(0.5, focus_depth - DOF_NEAR_CLEAR_MARGIN)
	camera_attrs.dof_blur_near_transition = DOF_NEAR_TRANSITION
	camera_attrs.dof_blur_amount = DOF_BLUR_AMOUNT


func _setup_memorial_ui() -> void:
	# 1. 右下角（“下一回合”按钮左侧）醒目的“批阅奏折”快捷按钮
	_review_memorials_button = Button.new()
	_review_memorials_button.name = "ReviewMemorialsButton"
	_review_memorials_button.anchor_left = 1.0
	_review_memorials_button.anchor_top = 1.0
	_review_memorials_button.anchor_right = 1.0
	_review_memorials_button.anchor_bottom = 1.0
	_review_memorials_button.offset_left = -376.0
	_review_memorials_button.offset_top = -68.0
	_review_memorials_button.offset_right = -184.0
	_review_memorials_button.offset_bottom = -20.0
	_review_memorials_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_review_memorials_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_review_memorials_button.add_theme_font_size_override("font_size", 18)
	_review_memorials_button.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78, 1.0))
	_review_memorials_button.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.86, 1.0))
	_review_memorials_button.add_theme_color_override("font_disabled_color", Color(0.72, 0.68, 0.62, 0.85))
	_apply_review_button_styles(_review_memorials_button)
	_review_memorials_button.pressed.connect(_on_review_memorials_button_pressed)
	hud_layer.add_child(_review_memorials_button)

	# 2. 左下角极简操作提示条（本月政务全部批完后自动隐藏）
	_hint_panel = PanelContainer.new()
	_hint_panel.name = "CourtHintPanel"
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.anchor_left = 0.0
	_hint_panel.anchor_top = 1.0
	_hint_panel.anchor_right = 0.0
	_hint_panel.anchor_bottom = 1.0
	_hint_panel.offset_left = 24.0
	_hint_panel.offset_top = -60.0
	_hint_panel.offset_right = 334.0
	_hint_panel.offset_bottom = -20.0
	_hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var hint_style: StyleBoxFlat = StyleBoxFlat.new()
	hint_style.bg_color = Color(0.12, 0.08, 0.07, 0.82)
	hint_style.border_color = Color(0.76, 0.58, 0.24, 0.75)
	hint_style.set_border_width_all(1)
	hint_style.set_corner_radius_all(4)
	hint_style.content_margin_left = 14.0
	hint_style.content_margin_top = 6.0
	hint_style.content_margin_right = 14.0
	hint_style.content_margin_bottom = 6.0
	_hint_panel.add_theme_stylebox_override("panel", hint_style)

	var hint_label: Label = Label.new()
	hint_label.name = "HintLabel"
	hint_label.text = "点击头顶有标记的大臣出列上奏"
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", 15)
	hint_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.72, 0.95))
	_hint_panel.add_child(hint_label)
	hud_layer.add_child(_hint_panel)

	# 3. 顶部下方简短朝堂批复反馈横幅
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "CourtFeedbackToast"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -320.0
	_toast_panel.offset_right = 320.0
	_toast_panel.offset_top = 64.0
	_toast_panel.offset_bottom = 108.0
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var toast_style: StyleBoxFlat = StyleBoxFlat.new()
	toast_style.bg_color = Color(0.14, 0.08, 0.07, 0.92)
	toast_style.border_color = Color(0.78, 0.60, 0.26, 0.95)
	toast_style.set_border_width_all(2)
	toast_style.set_corner_radius_all(4)
	toast_style.content_margin_left = 18.0
	toast_style.content_margin_top = 8.0
	toast_style.content_margin_right = 18.0
	toast_style.content_margin_bottom = 8.0
	_toast_panel.add_theme_stylebox_override("panel", toast_style)

	_toast_label = Label.new()
	_toast_label.name = "ToastLabel"
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.add_theme_color_override("font_color", Color(0.97, 0.91, 0.74, 1.0))
	_toast_panel.add_child(_toast_label)
	hud_layer.add_child(_toast_panel)

	# 4. 实例化独立奏折审批弹窗子场景（挂于 HUD 最顶层）
	_memorial_popup = MEMORIAL_POPUP_SCENE.instantiate() as MemorialPopup
	_memorial_popup.option_selected.connect(_on_memorial_option_selected)
	_memorial_popup.closed.connect(_on_memorial_popup_closed)
	_memorial_popup.deferred.connect(_on_memorial_popup_deferred)
	hud_layer.add_child(_memorial_popup)


func _apply_review_button_styles(btn: Button) -> void:
	var normal_style: StyleBoxFlat = StyleBoxFlat.new()
	normal_style.bg_color = Color(0.54, 0.14, 0.12, 0.96)
	normal_style.border_color = Color(0.84, 0.66, 0.28, 1.0)
	normal_style.set_border_width_all(2)
	normal_style.set_corner_radius_all(4)
	normal_style.content_margin_left = 14.0
	normal_style.content_margin_right = 14.0

	var hover_style: StyleBoxFlat = normal_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = Color(0.66, 0.18, 0.14, 1.0)
	hover_style.border_color = Color(0.95, 0.78, 0.36, 1.0)

	var pressed_style: StyleBoxFlat = normal_style.duplicate() as StyleBoxFlat
	pressed_style.bg_color = Color(0.42, 0.10, 0.09, 1.0)

	var disabled_style: StyleBoxFlat = normal_style.duplicate() as StyleBoxFlat
	disabled_style.bg_color = Color(0.24, 0.21, 0.19, 0.85)
	disabled_style.border_color = Color(0.46, 0.42, 0.36, 0.75)

	btn.add_theme_stylebox_override("normal", normal_style)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", pressed_style)
	btn.add_theme_stylebox_override("focus", hover_style)
	btn.add_theme_stylebox_override("disabled", disabled_style)


func _draw_memorials_for_current_turn() -> void:
	for official: CourtOfficial in _all_officials:
		official.clear_memorial()
	_bound_officials_order.clear()
	_active_official = null
	_completed_memorials_this_turn = 0

	var drawn_memorials: Array[Dictionary] = _memorial_manager.draw_turn_memorials(MEMORIALS_PER_TURN)
	var available_civil: Array[CourtOfficial] = _civil_officials.duplicate()
	var available_military: Array[CourtOfficial] = _military_officials.duplicate()
	_shuffle_officials(available_civil)
	_shuffle_officials(available_military)

	for memorial: Dictionary in drawn_memorials:
		var role_str: String = str(memorial.get("role", MemorialManager.ROLE_CIVIL))
		var target_official: CourtOfficial = _pick_available_official(
			role_str,
			available_civil,
			available_military
		)
		if target_official == null:
			continue
		target_official.assign_memorial(memorial)
		_bound_officials_order.append(target_official)

	_turn_total_memorials = _bound_officials_order.size()
	_set_officials_interaction_enabled(true)
	_update_memorial_controls()


func _pick_available_official(
	role_str: String,
	available_civil: Array[CourtOfficial],
	available_military: Array[CourtOfficial]
) -> CourtOfficial:
	if role_str == MemorialManager.ROLE_MILITARY:
		if not available_military.is_empty():
			return available_military.pop_back() as CourtOfficial
		if not available_civil.is_empty():
			return available_civil.pop_back() as CourtOfficial
	else:
		if not available_civil.is_empty():
			return available_civil.pop_back() as CourtOfficial
		if not available_military.is_empty():
			return available_military.pop_back() as CourtOfficial
	return null


func _shuffle_officials(list: Array[CourtOfficial]) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var swap_idx: int = _assign_rng.randi_range(0, i)
		var tmp: CourtOfficial = list[i]
		list[i] = list[swap_idx]
		list[swap_idx] = tmp


func _get_remaining_memorial_count() -> int:
	var count: int = 0
	for official: CourtOfficial in _bound_officials_order:
		if is_instance_valid(official) and official.has_memorial():
			count += 1
	return count


func _find_first_pending_official() -> CourtOfficial:
	for official: CourtOfficial in _bound_officials_order:
		if is_instance_valid(official) and official.has_memorial():
			return official
	return null


func _set_officials_interaction_enabled(enabled: bool) -> void:
	for official: CourtOfficial in _all_officials:
		if is_instance_valid(official):
			official.set_interaction_enabled(enabled)


func _update_memorial_controls() -> void:
	var remaining: int = _get_remaining_memorial_count()
	var is_busy: bool = _is_official_transitioning or _memorial_popup.visible

	if remaining > 0:
		_review_memorials_button.disabled = is_busy
		_review_memorials_button.text = "批阅奏折 (%d)" % remaining
		next_turn_button.disabled = true
		next_turn_button.tooltip_text = "尚有 %d 份奏折待批阅，批毕方可推进下一回合" % remaining
		_hint_panel.visible = not _memorial_popup.visible
	else:
		_review_memorials_button.disabled = true
		_review_memorials_button.text = "本月政务已毕"
		next_turn_button.disabled = is_busy
		next_turn_button.tooltip_text = "进入下一月并自动结算税收与粮草"
		_hint_panel.visible = false


func _begin_official_audience(official: CourtOfficial) -> void:
	if _is_official_transitioning or _memorial_popup.visible:
		return
	if official == null or not official.has_memorial():
		return

	_is_official_transitioning = true
	_active_official = official
	_set_officials_interaction_enabled(false)
	_update_memorial_controls()

	var step_out_tween: Tween = official.play_step_out()
	await step_out_tween.finished

	if not is_instance_valid(self) or not is_instance_valid(official):
		return

	_is_official_transitioning = false
	var current_number: int = _completed_memorials_this_turn + 1
	_memorial_popup.open_memorial(
		official.get_memorial(),
		current_number,
		_turn_total_memorials
	)
	_update_memorial_controls()


func _on_official_clicked(official: CourtOfficial) -> void:
	_begin_official_audience(official)


func _on_review_memorials_button_pressed() -> void:
	var next_official: CourtOfficial = _find_first_pending_official()
	if next_official != null:
		_begin_official_audience(next_official)


func _on_memorial_option_selected(effects: Dictionary, result_text: String) -> void:
	GameState.apply_effects(effects)
	_pulse_status_bar()
	_show_feedback_toast("【朱批】%s" % result_text)


func _on_memorial_popup_closed() -> void:
	_is_official_transitioning = true
	_update_memorial_controls()

	if is_instance_valid(_active_official):
		var returning_official: CourtOfficial = _active_official
		returning_official.clear_memorial()
		_completed_memorials_this_turn += 1
		_update_memorial_controls()

		var step_back_tween: Tween = returning_official.play_step_back()
		await step_back_tween.finished

	if not is_instance_valid(self):
		return

	_active_official = null
	_is_official_transitioning = false
	_set_officials_interaction_enabled(true)
	_update_memorial_controls()

	if _get_remaining_memorial_count() == 0:
		_show_feedback_toast("本月政务已毕，可点击「下一回合」推进时令。")


func _on_memorial_popup_deferred() -> void:
	_is_official_transitioning = true
	_update_memorial_controls()

	if is_instance_valid(_active_official):
		var step_back_tween: Tween = _active_official.play_step_back()
		await step_back_tween.finished

	if not is_instance_valid(self):
		return

	_active_official = null
	_is_official_transitioning = false
	_set_officials_interaction_enabled(true)
	_update_memorial_controls()


func _on_next_turn_button_pressed() -> void:
	if _is_official_transitioning or _memorial_popup.visible:
		return
	var remaining: int = _get_remaining_memorial_count()
	if remaining > 0:
		_show_feedback_toast("尚有 %d 份奏折未批阅，请先处理本月政务。" % remaining)
		return
	GameState.next_turn()
	_draw_memorials_for_current_turn()
	_show_feedback_toast("第 %d 年 %d 月早朝启幕，新呈奏折 %d 份。" % [
		GameState.year,
		GameState.month,
		_get_remaining_memorial_count(),
	])


func _show_feedback_toast(message: String) -> void:
	_toast_label.text = message
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_toast_panel.visible = true

	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.8)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.45)
	_toast_tween.tween_callback(_hide_toast)


func _hide_toast() -> void:
	_toast_panel.visible = false


func _pulse_status_bar() -> void:
	if _status_pulse_tween != null and _status_pulse_tween.is_running():
		_status_pulse_tween.kill()
	status_label.modulate = Color(1.0, 0.90, 0.45, 1.0)
	_status_pulse_tween = create_tween()
	_status_pulse_tween.tween_property(status_label, "modulate", Color.WHITE, 0.45)


func _update_lantern_flicker() -> void:
	for lantern: ThroneHallBuilder.LanternFlickerData in _lanterns:
		var primary_wave: float = sin(_elapsed_time * lantern.speed + lantern.phase)
		var harmonic_wave: float = sin(
			_elapsed_time * (lantern.speed * 2.17) + lantern.phase * 1.37
		)
		var flicker: float = primary_wave * 0.7 + harmonic_wave * 0.3

		lantern.light.light_energy = maxf(
			0.3,
			lantern.base_energy + flicker * lantern.amplitude
		)
		lantern.glow_material.emission_energy_multiplier = maxf(
			0.8,
			lantern.base_emission_energy + flicker * 0.22
		)


func _update_emperor_idle_breathing() -> void:
	if _emperor_idle == null:
		return
	var breath_wave: float = sin(_elapsed_time * _emperor_idle.speed + _emperor_idle.phase)
	var scale_y: float = _emperor_idle.base_scale.y * (1.0 + breath_wave * _emperor_idle.scale_y_amplitude)
	var scale_x: float = _emperor_idle.base_scale.x * (1.0 - breath_wave * _emperor_idle.scale_x_amplitude)
	_emperor_idle.sprite.scale = Vector3(scale_x, scale_y, _emperor_idle.base_scale.z)


func _on_game_state_changed() -> void:
	_refresh_hud()


func _refresh_hud() -> void:
	status_label.text = "第 %d 年 %d 月 | 国库：%d | 粮草：%d | 民心：%d" % [
		GameState.year,
		GameState.month,
		GameState.treasury,
		GameState.grain,
		GameState.popularity,
	]
