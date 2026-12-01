extends Node3D

## HD-2D 金銮殿主场景控制器：挂载箱庭建筑/陈设/百官/宫灯、校准长焦景深并驱动动画与 HUD。

const EMPEROR_CENTER_HEIGHT_OFFSET: float = 1.23
const DOF_BLUR_AMOUNT: float = 0.055
const DOF_NEAR_CLEAR_MARGIN: float = 7.0
const DOF_FAR_CLEAR_MARGIN: float = 1.8
const DOF_NEAR_TRANSITION: float = 4.0
const DOF_FAR_TRANSITION: float = 6.0

@onready var main_camera: Camera3D = $Camera3D
@onready var throne_hall: Node3D = $ThroneHall
@onready var emperor_sprite: Sprite3D = $EmperorSprite
@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var next_turn_button: Button = $HUD/NextTurnButton

var _elapsed_time: float = 0.0
var _lanterns: Array[ThroneHallBuilder.LanternFlickerData] = []
var _idle_characters: Array[ThroneHallBuilder.CharacterIdleData] = []


func _ready() -> void:
	_setup_emperor_sprite()
	_build_throne_hall_diorama()
	_calibrate_camera_dof()

	next_turn_button.pressed.connect(_on_next_turn_button_pressed)
	GameState.state_changed.connect(_on_game_state_changed)
	_refresh_hud()


func _exit_tree() -> void:
	if is_instance_valid(GameState) and GameState.state_changed.is_connected(_on_game_state_changed):
		GameState.state_changed.disconnect(_on_game_state_changed)


func _process(delta: float) -> void:
	_elapsed_time += delta
	_update_lantern_flicker()
	_update_character_idle_breathing()


func _setup_emperor_sprite() -> void:
	var emperor_texture: ImageTexture = PixelSpriteFactory.create_emperor_texture()
	PixelSpriteFactory.configure_hd2d_sprite(emperor_sprite, emperor_texture)

	var emperor_idle: ThroneHallBuilder.CharacterIdleData = ThroneHallBuilder.CharacterIdleData.new()
	emperor_idle.sprite = emperor_sprite
	emperor_idle.base_scale = emperor_sprite.scale
	emperor_idle.phase = 0.0
	emperor_idle.speed = 1.65
	emperor_idle.scale_y_amplitude = 0.016
	emperor_idle.scale_x_amplitude = 0.005
	_idle_characters.append(emperor_idle)


func _build_throne_hall_diorama() -> void:
	var build_result: ThroneHallBuilder.BuildResult = ThroneHallBuilder.build_diorama(
		throne_hall,
		self
	)
	_lanterns = build_result.lanterns
	_idle_characters.append_array(build_result.officials)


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


func _update_character_idle_breathing() -> void:
	for character: ThroneHallBuilder.CharacterIdleData in _idle_characters:
		var breath_wave: float = sin(_elapsed_time * character.speed + character.phase)
		var scale_y: float = character.base_scale.y * (1.0 + breath_wave * character.scale_y_amplitude)
		var scale_x: float = character.base_scale.x * (1.0 - breath_wave * character.scale_x_amplitude)
		character.sprite.scale = Vector3(scale_x, scale_y, character.base_scale.z)


func _on_next_turn_button_pressed() -> void:
	GameState.next_turn()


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
