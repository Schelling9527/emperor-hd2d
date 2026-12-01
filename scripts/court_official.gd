class_name CourtOfficial
extends Sprite3D

## 可交互 3D 像素大臣节点：负责点击检测、头顶奏折气泡浮动、悬停高亮放大及出列/归班演出。

signal clicked(official: CourtOfficial)

const BUBBLE_BASE_Y: float = 2.24
const BUBBLE_BOB_AMPLITUDE: float = 0.075
const BUBBLE_BOB_SPEED: float = 3.4
const BUBBLE_PIXEL_SIZE: float = 0.042

const HOVER_SCALE_MULTIPLIER: float = 1.08
const HOVER_MODULATE_COLOR: Color = Color(1.26, 1.22, 1.12, 1.0)
const HOVER_LERP_SPEED: float = 12.0

const STEP_OUT_DISTANCE: float = 1.15
const STEP_DURATION: float = 0.25
const STEP_ARC_HEIGHT: float = 0.06

var role: String = "civil"

var _home_position: Vector3 = Vector3.ZERO
var _step_out_position: Vector3 = Vector3.ZERO
var _base_scale: Vector3 = Vector3.ONE
var _breath_phase: float = 0.0
var _breath_speed: float = 1.9
var _elapsed_time: float = 0.0

var _bound_memorial: Dictionary = {}
var _interaction_enabled: bool = true
var _is_hovered: bool = false
var _hover_weight: float = 0.0

var _click_area: Area3D
var _bubble_sprite: Sprite3D
var _move_tween: Tween
var _arc_tween: Tween


func setup(
	official_role: String,
	home_pos: Vector3,
	sprite_texture: ImageTexture,
	bubble_texture: ImageTexture,
	phase: float,
	speed: float
) -> void:
	role = official_role
	_home_position = home_pos
	position = home_pos

	var dir_to_center: float = 1.0 if home_pos.x < 0.0 else -1.0
	_step_out_position = Vector3(
		home_pos.x + dir_to_center * STEP_OUT_DISTANCE,
		home_pos.y,
		home_pos.z
	)

	PixelSpriteFactory.configure_hd2d_sprite(self, sprite_texture)
	_base_scale = scale
	_breath_phase = phase
	_breath_speed = speed

	_build_click_area()
	_build_memorial_bubble(bubble_texture)


func _process(delta: float) -> void:
	_elapsed_time += delta

	var should_highlight: bool = _is_hovered and _interaction_enabled and has_memorial()
	var target_weight: float = 1.0 if should_highlight else 0.0
	_hover_weight = lerpf(_hover_weight, target_weight, minf(1.0, delta * HOVER_LERP_SPEED))

	var hover_scale_factor: float = lerpf(1.0, HOVER_SCALE_MULTIPLIER, _hover_weight)
	var breath_wave: float = sin(_elapsed_time * _breath_speed + _breath_phase)
	var scale_y: float = _base_scale.y * hover_scale_factor * (1.0 + breath_wave * 0.020)
	var scale_x: float = _base_scale.x * hover_scale_factor * (1.0 - breath_wave * 0.007)
	scale = Vector3(scale_x, scale_y, _base_scale.z)

	modulate = Color.WHITE.lerp(HOVER_MODULATE_COLOR, _hover_weight)

	if _bubble_sprite != null and _bubble_sprite.visible:
		var bob_offset: float = sin(_elapsed_time * BUBBLE_BOB_SPEED + _breath_phase) * BUBBLE_BOB_AMPLITUDE
		_bubble_sprite.position.y = BUBBLE_BASE_Y + bob_offset


func assign_memorial(memorial_data: Dictionary) -> void:
	_bound_memorial = memorial_data.duplicate(true)
	if _bubble_sprite != null:
		_bubble_sprite.visible = true


func clear_memorial() -> void:
	_bound_memorial.clear()
	_is_hovered = false
	if _bubble_sprite != null:
		_bubble_sprite.visible = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func has_memorial() -> bool:
	return not _bound_memorial.is_empty()


func get_memorial() -> Dictionary:
	return _bound_memorial


func set_interaction_enabled(enabled: bool) -> void:
	_interaction_enabled = enabled
	if not enabled and _is_hovered:
		_is_hovered = false
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func play_step_out() -> Tween:
	return _tween_move_to(_step_out_position, Tween.EASE_OUT)


func play_step_back() -> Tween:
	return _tween_move_to(_home_position, Tween.EASE_IN_OUT)


func _tween_move_to(target_pos: Vector3, ease_mode: Tween.EaseType) -> Tween:
	if _move_tween != null and _move_tween.is_running():
		_move_tween.kill()
	if _arc_tween != null and _arc_tween.is_running():
		_arc_tween.kill()

	var half_duration: float = STEP_DURATION * 0.5
	_move_tween = create_tween()
	_move_tween.set_parallel(true)
	_move_tween.tween_property(self, "position:x", target_pos.x, STEP_DURATION) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(ease_mode)
	_move_tween.tween_property(self, "position:z", target_pos.z, STEP_DURATION) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(ease_mode)

	_arc_tween = create_tween()
	_arc_tween.tween_property(self, "position:y", target_pos.y + STEP_ARC_HEIGHT, half_duration) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)
	_arc_tween.tween_property(self, "position:y", target_pos.y, half_duration) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN)

	return _move_tween


func _build_click_area() -> void:
	_click_area = Area3D.new()
	_click_area.name = "ClickArea"
	_click_area.input_ray_pickable = true
	_click_area.monitoring = false
	_click_area.monitorable = true
	_click_area.collision_layer = 1
	_click_area.collision_mask = 0

	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.name = "ClickShape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.25, 2.25, 0.70)
	collision.shape = box
	collision.position = Vector3(0.0, 1.08, 0.0)
	_click_area.add_child(collision)

	_click_area.mouse_entered.connect(_on_mouse_entered)
	_click_area.mouse_exited.connect(_on_mouse_exited)
	_click_area.input_event.connect(_on_area_input_event)
	add_child(_click_area)


func _build_memorial_bubble(bubble_texture: ImageTexture) -> void:
	_bubble_sprite = Sprite3D.new()
	_bubble_sprite.name = "MemorialBubble"
	_bubble_sprite.texture = bubble_texture
	_bubble_sprite.pixel_size = BUBBLE_PIXEL_SIZE
	_bubble_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_sprite.shaded = false
	_bubble_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_bubble_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_bubble_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble_sprite.position = Vector3(0.0, BUBBLE_BASE_Y, 0.0)
	# 抵消父节点纵向透视补偿（1.28），确保头顶 16x16 图标保持正方像素比例
	_bubble_sprite.scale = Vector3(
		1.0,
		1.0 / PixelSpriteFactory.DEFAULT_VERTICAL_COMPENSATION,
		1.0
	)
	_bubble_sprite.visible = false
	add_child(_bubble_sprite)


func _on_mouse_entered() -> void:
	if not _interaction_enabled or not has_memorial():
		return
	_is_hovered = true
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)


func _on_mouse_exited() -> void:
	if _is_hovered:
		_is_hovered = false
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _on_area_input_event(
	_camera: Node,
	event: InputEvent,
	_event_position: Vector3,
	_normal: Vector3,
	_shape_idx: int
) -> void:
	if not _interaction_enabled or not has_memorial():
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			clicked.emit(self)
