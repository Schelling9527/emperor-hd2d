class_name CourtOfficial
extends Sprite3D

## 可交互 3D 像素大臣节点：支持精细 HD-2D PNG 外观与程序化回退、出列切姿、地板倒影、接触阴影、悬停高亮与奏折气泡。

signal clicked(official: CourtOfficial)

const BUBBLE_BASE_Y: float = 2.24
const EXTERNAL_BUBBLE_BASE_Y: float = 1.88
const BUBBLE_BOB_AMPLITUDE: float = 0.075
const BUBBLE_BOB_SPEED: float = 3.4
const BUBBLE_PIXEL_SIZE: float = 0.042

const TARGET_WORLD_HEIGHT: float = 1.78
const EXTERNAL_VERTICAL_COMPENSATION: float = 1.06
const EXTERNAL_BOTTOM_PAD_PX: float = 2.0

const HOVER_SCALE_MULTIPLIER: float = 1.07
const IDLE_HOVER_SCALE_MULTIPLIER: float = 1.035
const HOVER_MODULATE_COLOR: Color = Color(1.24, 1.20, 1.10, 1.0)
const IDLE_HOVER_MODULATE_COLOR: Color = Color(1.12, 1.09, 1.04, 1.0)
const HOVER_LERP_SPEED: float = 12.0

const STEP_OUT_CARPET_ABS_X: float = 1.12
const STEP_DURATION: float = 0.28
const STEP_ARC_HEIGHT: float = 0.06

var role: String = "civil"
var department_id: String = "revenue"
var roster_position_id: String = ""
var default_sprite_set: String = ""

var _home_position: Vector3 = Vector3.ZERO
var _step_out_position: Vector3 = Vector3.ZERO
var _base_scale: Vector3 = Vector3.ONE
var _bubble_base_y: float = BUBBLE_BASE_Y
var _breath_phase: float = 0.0
var _breath_interval: float = 0.78
var _frame_timer: float = 0.0
var _frame_index: int = 0
var _elapsed_time: float = 0.0

var _bound_memorial: Dictionary = {}
var _interaction_enabled: bool = true
var _is_hovered: bool = false
var _hover_weight: float = 0.0

var _uses_external_art: bool = false
var _is_reporting_pose: bool = false
var _idle_tex: Texture2D
var _idle_normal: ImageTexture
var _report_tex: Texture2D
var _report_normal: ImageTexture

var _frame_set: HD2DCharacterBuilder.CharacterFrameSet
var _char_material: StandardMaterial3D
var _contact_shadow: MeshInstance3D
var _floor_reflection: Sprite3D
var _click_area: Area3D
var _click_shape: CollisionShape3D
var _bubble_sprite: Sprite3D
var _move_tween: Tween
var _arc_tween: Tween


func setup(
	official_role: String,
	home_pos: Vector3,
	frame_set: HD2DCharacterBuilder.CharacterFrameSet,
	bubble_texture: ImageTexture,
	phase: float,
	breath_interval: float,
	dept_id: String = "revenue",
	pos_id: String = "",
	fallback_sprite_set: String = ""
) -> void:
	role = official_role
	department_id = dept_id
	roster_position_id = pos_id
	default_sprite_set = fallback_sprite_set
	_home_position = home_pos
	position = home_pos

	# 无论内排还是外排，出列均步入大殿中轴御道红毯边缘（±1.12），居中醒目且低视角下不挡后方皇帝
	var carpet_target_x: float = -STEP_OUT_CARPET_ABS_X if home_pos.x < 0.0 else STEP_OUT_CARPET_ABS_X
	_step_out_position = Vector3(
		carpet_target_x,
		home_pos.y,
		home_pos.z
	)

	_frame_set = frame_set
	_frame_index = 0
	PixelSpriteFactory.configure_hd2d_sprite(self, _frame_set.albedo_textures[0])
	_char_material = HD2DCharacterBuilder.create_character_material(
		_frame_set.albedo_textures[0],
		_frame_set.normal_textures[0],
		false
	)
	material_override = _char_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_base_scale = scale
	_breath_phase = phase
	_breath_interval = clampf(breath_interval, 0.65, 0.90)
	_frame_timer = fposmod(phase, _breath_interval)

	_contact_shadow = HD2DCharacterBuilder.create_contact_shadow(0.32, 0.18)
	add_child(_contact_shadow)

	_build_click_area()
	_build_memorial_bubble(bubble_texture)
	_sync_ground_attachments()


func apply_official_appearance(official_data: Dictionary) -> void:
	## 按官员数据加载精细 HD-2D 站姿与上奏姿贴图；若外部 PNG 缺失则无感回退至程序化占位立绘。
	var effective_data: Dictionary = official_data.duplicate(true)
	if effective_data.is_empty():
		effective_data = {
			"role": role,
			"department": roster_position_id,
			"sprite_set": default_sprite_set,
		}

	var sprite_dir: String = HD2DCharacterBuilder.get_official_sprite_dir(effective_data)
	var idle_path: String = "%s/idle.png" % sprite_dir
	var report_path: String = "%s/report.png" % sprite_dir
	var loaded_idle: Texture2D = HD2DCharacterBuilder.load_character_texture(idle_path)

	if loaded_idle == null:
		_revert_to_procedural_fallback()
		return

	_uses_external_art = true
	_idle_tex = loaded_idle
	_idle_normal = HD2DCharacterBuilder.get_or_generate_normal_map(loaded_idle, idle_path)

	var loaded_report: Texture2D = HD2DCharacterBuilder.load_character_texture(report_path)
	if loaded_report != null:
		_report_tex = loaded_report
		_report_normal = HD2DCharacterBuilder.get_or_generate_normal_map(loaded_report, report_path)
	else:
		_report_tex = _idle_tex
		_report_normal = _idle_normal

	# 左侧文官微侧朝右、右侧武官微侧朝左，面向大殿中轴御道形成对望朝拜感
	flip_h = (_home_position.x < 0.0)
	scale = Vector3(1.0, EXTERNAL_VERTICAL_COMPENSATION, 1.0)
	_base_scale = scale

	var active_tex: Texture2D = _report_tex if _is_reporting_pose else _idle_tex
	var active_norm: ImageTexture = _report_normal if _is_reporting_pose else _idle_normal

	_apply_external_texture_metrics(active_tex)
	_char_material = HD2DCharacterBuilder.create_character_material(active_tex, active_norm, true)
	material_override = _char_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_ensure_floor_reflection(active_tex)
	_calibrate_collider_and_bubble_for_external()
	_sync_ground_attachments()


func set_reporting_pose(is_reporting: bool) -> void:
	_is_reporting_pose = is_reporting
	if not _uses_external_art or _char_material == null:
		return
	var next_tex: Texture2D = _report_tex if _is_reporting_pose else _idle_tex
	var next_norm: ImageTexture = _report_normal if _is_reporting_pose else _idle_normal
	if next_tex == null or next_norm == null:
		return

	_apply_external_texture_metrics(next_tex)
	_char_material.albedo_texture = next_tex
	_char_material.normal_texture = next_norm
	if _floor_reflection != null:
		_floor_reflection.texture = next_tex
		_floor_reflection.pixel_size = pixel_size
		_floor_reflection.offset = Vector2(0.0, -float(next_tex.get_height()) * 0.5)
		_floor_reflection.flip_h = flip_h


func _process(delta: float) -> void:
	_elapsed_time += delta

	var should_highlight: bool = _is_hovered and _interaction_enabled
	var target_weight: float = 1.0 if should_highlight else 0.0
	_hover_weight = lerpf(_hover_weight, target_weight, minf(1.0, delta * HOVER_LERP_SPEED))

	var target_scale_mult: float = HOVER_SCALE_MULTIPLIER if has_memorial() else IDLE_HOVER_SCALE_MULTIPLIER
	var target_color: Color = HOVER_MODULATE_COLOR if has_memorial() else IDLE_HOVER_MODULATE_COLOR

	var hover_scale_factor: float = lerpf(1.0, target_scale_mult, _hover_weight)
	scale = Vector3(
		_base_scale.x * hover_scale_factor,
		_base_scale.y * hover_scale_factor,
		_base_scale.z
	)
	modulate = Color.WHITE.lerp(target_color, _hover_weight)

	# 仅程序化占位图使用 2 帧切换；外部精细图使用静态高精度站姿与出列切姿
	if (not _uses_external_art) and _frame_set != null and _frame_set.get_frame_count() > 1 and _char_material != null:
		_frame_timer += delta
		if _frame_timer >= _breath_interval:
			_frame_timer -= _breath_interval
			_frame_index = (_frame_index + 1) % _frame_set.get_frame_count()
			_apply_procedural_frame()

	_sync_ground_attachments()

	if _bubble_sprite != null and _bubble_sprite.visible:
		var bob_offset: float = sin(_elapsed_time * BUBBLE_BOB_SPEED + _breath_phase) * BUBBLE_BOB_AMPLITUDE
		_bubble_sprite.position.y = _bubble_base_y + bob_offset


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
	set_reporting_pose(true)
	return _tween_move_to(_step_out_position, Tween.EASE_OUT)


func play_step_back() -> Tween:
	set_reporting_pose(false)
	return _tween_move_to(_home_position, Tween.EASE_IN_OUT)


func snap_to_home() -> void:
	if _move_tween != null and _move_tween.is_running():
		_move_tween.kill()
	if _arc_tween != null and _arc_tween.is_running():
		_arc_tween.kill()
	position = _home_position
	_is_hovered = false
	_hover_weight = 0.0
	modulate = Color.WHITE
	scale = _base_scale
	set_reporting_pose(false)
	_sync_ground_attachments()
	clear_memorial()


func _apply_external_texture_metrics(tex: Texture2D) -> void:
	texture = tex
	var tex_h: float = maxf(1.0, float(tex.get_height()))
	pixel_size = TARGET_WORLD_HEIGHT / (tex_h * EXTERNAL_VERTICAL_COMPENSATION)
	offset = Vector2(0.0, tex_h * 0.5 - EXTERNAL_BOTTOM_PAD_PX)


func _ensure_floor_reflection(tex: Texture2D) -> void:
	if _floor_reflection == null:
		_floor_reflection = HD2DCharacterBuilder.create_floor_reflection(tex, pixel_size)
		add_child(_floor_reflection)
	else:
		_floor_reflection.texture = tex
		_floor_reflection.pixel_size = pixel_size
		_floor_reflection.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
	_floor_reflection.flip_h = flip_h
	_floor_reflection.visible = true


func _calibrate_collider_and_bubble_for_external() -> void:
	if _click_shape != null and _click_shape.shape is BoxShape3D:
		var box: BoxShape3D = _click_shape.shape as BoxShape3D
		box.size = Vector3(1.12, 1.72, 0.65)
		_click_shape.position = Vector3(0.0, 0.86, 0.0)
	_bubble_base_y = EXTERNAL_BUBBLE_BASE_Y
	if _bubble_sprite != null:
		_bubble_sprite.position.y = _bubble_base_y
		_bubble_sprite.scale = Vector3(1.0, 1.0 / EXTERNAL_VERTICAL_COMPENSATION, 1.0)


func _revert_to_procedural_fallback() -> void:
	_uses_external_art = false
	flip_h = false
	if _frame_set != null and _frame_set.get_frame_count() > 0:
		PixelSpriteFactory.configure_hd2d_sprite(self, _frame_set.albedo_textures[0])
		_char_material = HD2DCharacterBuilder.create_character_material(
			_frame_set.albedo_textures[0],
			_frame_set.normal_textures[0],
			false
		)
		material_override = _char_material
		_base_scale = scale
	if _floor_reflection != null:
		_floor_reflection.visible = false
	_bubble_base_y = BUBBLE_BASE_Y
	if _bubble_sprite != null:
		_bubble_sprite.position.y = _bubble_base_y
		_bubble_sprite.scale = Vector3(1.0, 1.0 / PixelSpriteFactory.DEFAULT_VERTICAL_COMPENSATION, 1.0)
	_sync_ground_attachments()


func _apply_procedural_frame() -> void:
	if _frame_set == null or _char_material == null:
		return
	var next_albedo: ImageTexture = _frame_set.albedo_textures[_frame_index]
	var next_normal: ImageTexture = _frame_set.normal_textures[_frame_index]
	texture = next_albedo
	_char_material.albedo_texture = next_albedo
	_char_material.normal_texture = next_normal


func _sync_ground_attachments() -> void:
	var on_carpet: bool = absf(position.x) < 1.32
	var shadow_world_y: float = 0.036 if on_carpet else 0.015
	var inv_scale_y: float = 1.0 / maxf(0.01, scale.y)
	if _contact_shadow != null:
		_contact_shadow.position.y = (shadow_world_y - position.y) * inv_scale_y
	if _floor_reflection != null and _floor_reflection.visible:
		var refl_world_y: float = 0.032 if on_carpet else 0.010
		_floor_reflection.position.y = (refl_world_y - position.y) * inv_scale_y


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

	_click_shape = CollisionShape3D.new()
	_click_shape.name = "ClickShape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.25, 2.25, 0.70)
	_click_shape.shape = box
	_click_shape.position = Vector3(0.0, 1.08, 0.0)
	_click_area.add_child(_click_shape)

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
	_bubble_sprite.position = Vector3(0.0, _bubble_base_y, 0.0)
	_bubble_sprite.scale = Vector3(
		1.0,
		1.0 / PixelSpriteFactory.DEFAULT_VERTICAL_COMPENSATION,
		1.0
	)
	_bubble_sprite.visible = false
	add_child(_bubble_sprite)


func _on_mouse_entered() -> void:
	if not _interaction_enabled:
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
	if not _interaction_enabled:
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			clicked.emit(self)
