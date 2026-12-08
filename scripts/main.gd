extends Node3D

## HD-2D 主场景总控：管理“移轴微缩皇宫沙盘”与“金銮殿早朝”无缝切换，并串联奏折、六部理政、殿试与结局闭环。

enum ViewMode {
	OVERWORLD,
	THRONE_HALL,
}

const EMPEROR_CENTER_HEIGHT_OFFSET: float = 0.95
const DOF_BLUR_AMOUNT: float = 0.06
const DOF_NEAR_CLEAR_MARGIN: float = 1.15
const DOF_FAR_CLEAR_MARGIN: float = 1.05
const DOF_NEAR_TRANSITION: float = 3.5
const DOF_FAR_TRANSITION: float = 4.5

const OVERWORLD_WORLD_OFFSET: Vector3 = Vector3(0.0, 0.0, -240.0)
const MEMORIALS_PER_TURN: int = 2
const EXAM_CANDIDATE_COUNT: int = 10
const EMPEROR_BREATH_INTERVAL: float = 0.80
const EMPEROR_IDLE_STRIP_INTERVAL: float = 0.28
const EMPEROR_TARGET_HEIGHT: float = 1.88
const EMPEROR_VERTICAL_COMPENSATION: float = 1.06
const EMPEROR_SIT_TEXTURE_PATH: String = "res://assets/sprites/emperor/actions/sit.png"
const EMPEROR_IDLE_TEXTURE_PATH: String = "res://assets/sprites/emperor/emperor_idle.png"

const PALACE_OVERWORLD_SCENE: PackedScene = preload("res://scenes/world/palace_overworld.tscn")
const MEMORIAL_POPUP_SCENE: PackedScene = preload("res://scenes/ui/memorial_popup.tscn")
const COURT_ACTION_PANEL_SCENE: PackedScene = preload("res://scenes/ui/court_action_panel.tscn")
const COURT_ROSTER_POPUP_SCENE: PackedScene = preload("res://scenes/ui/court_roster_popup.tscn")
const EXAM_POPUP_SCENE: PackedScene = preload("res://scenes/ui/exam_popup.tscn")
const ENDING_POPUP_SCENE: PackedScene = preload("res://scenes/ui/ending_popup.tscn")

const UNOPENED_BUILDING_HINTS: Dictionary[String, String] = {
	"east_ministries": "【东公署 · 吏户礼】诸官正整理案卷，请步入太和殿借六部司署颁政，建筑内景敬请期待后续更新。",
	"west_ministries": "【西公署 · 兵刑工】匠作军簿尚在整饬，请步入太和殿借六部司署颁政，建筑内景敬请期待后续更新。",
	"wenhua_hall": "【文华殿 · 贡院】经筵与贡院景致尚未整备，开科殿试可暂由太和殿礼部开启，敬请期待后续更新。",
	"training_ground": "【演武校场】禁军阅武演练系统尚未整备，敬请期待后续更新。",
	"imperial_study": "【御书房 · 养心殿】密折召对与后寝修身系统尚未整备，敬请期待后续更新。",
	"imperial_garden": "【御花园】园中亭台游赏与奇遇尚未整备，敬请期待后续更新。",
	"wumen_gate": "【午门与护城河】出宫微服与宫门仪仗尚未整备，敬请期待后续更新。",
}

@onready var main_camera: Camera3D = $Camera3D
@onready var morning_sun_light: DirectionalLight3D = $MorningSunLight
@onready var palace_lantern_light: OmniLight3D = $PalaceLanternLight
@onready var throne_hall: Node3D = $ThroneHall
@onready var emperor_sprite: Sprite3D = $EmperorSprite
@onready var hud_layer: CanvasLayer = $HUD
@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var next_turn_button: Button = $HUD/NextTurnButton

var _view_mode: ViewMode = ViewMode.OVERWORLD
var _palace_overworld: PalaceOverworld
var _officials_root: Node3D

var _elapsed_time: float = 0.0
var _lanterns: Array[ThroneHallBuilder.LanternFlickerData] = []
var _emperor_frames: HD2DCharacterBuilder.CharacterFrameSet
var _emperor_material: StandardMaterial3D
var _emperor_contact_shadow: MeshInstance3D
var _emperor_floor_reflection: Sprite3D
var _emperor_uses_external_sit: bool = false
var _emperor_uses_idle_strip: bool = false
var _current_emperor_age_tier: String = ""
var _emperor_frame_timer: float = 0.0
var _emperor_frame_index: int = 0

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
var _court_action_panel: CourtActionPanel
var _court_roster_popup: CourtRosterPopup
var _exam_popup: ExamPopup
var _ending_popup: EndingPopup
var _feedback_overlay: HudFeedbackOverlay

var _view_switch_button: Button
var _overworld_nameplate_panel: PanelContainer
var _overworld_nameplate_label: Label
var _overworld_hint_panel: PanelContainer

var _review_memorials_button: Button
var _ministry_dock: PanelContainer
var _ministry_buttons: Dictionary[String, Button] = {}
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
	_setup_palace_overworld()

	_memorial_manager = MemorialManager.new()
	_setup_court_ui()

	next_turn_button.pressed.connect(_on_next_turn_button_pressed)
	GameState.state_changed.connect(_on_game_state_changed)
	GameState.deltas_applied.connect(_on_game_state_deltas_applied)
	GameState.ending_triggered.connect(_on_game_ending_triggered)

	_refresh_hud()
	_draw_memorials_for_current_turn()
	_switch_view_mode(ViewMode.OVERWORLD)


func _exit_tree() -> void:
	if not is_instance_valid(GameState):
		return
	if GameState.state_changed.is_connected(_on_game_state_changed):
		GameState.state_changed.disconnect(_on_game_state_changed)
	if GameState.deltas_applied.is_connected(_on_game_state_deltas_applied):
		GameState.deltas_applied.disconnect(_on_game_state_deltas_applied)
	if GameState.ending_triggered.is_connected(_on_game_ending_triggered):
		GameState.ending_triggered.disconnect(_on_game_ending_triggered)


func _process(delta: float) -> void:
	_elapsed_time += delta
	if _view_mode == ViewMode.THRONE_HALL:
		_update_lantern_flicker()
		_update_emperor_idle_breathing(delta)


func _setup_emperor_sprite() -> void:
	_emperor_frame_index = 0
	_emperor_frame_timer = 0.0
	_current_emperor_age_tier = ""
	_refresh_emperor_appearance(true)


func _refresh_emperor_appearance(force: bool = false) -> void:
	var desired_tier: String = HD2DCharacterBuilder.get_emperor_age_tier(GameState.year)
	if not force and desired_tier == _current_emperor_age_tier:
		return
	_current_emperor_age_tier = desired_tier
	_emperor_uses_external_sit = false
	_emperor_uses_idle_strip = false

	# 优先加载新版三朝帝王 sit.png（按登基年数 young/mid/old），缺失时逐级回退旧版或程序化立绘
	var era_sit_path: String = HD2DCharacterBuilder.get_emperor_sprite_path(GameState.year, "sit")
	var sit_tex: Texture2D = HD2DCharacterBuilder.load_character_texture(era_sit_path)
	var active_sit_path: String = era_sit_path
	if sit_tex == null:
		sit_tex = HD2DCharacterBuilder.load_character_texture(EMPEROR_SIT_TEXTURE_PATH)
		active_sit_path = EMPEROR_SIT_TEXTURE_PATH

	var idle_strip_tex: Texture2D = null
	if sit_tex == null:
		idle_strip_tex = HD2DCharacterBuilder.load_character_texture(EMPEROR_IDLE_TEXTURE_PATH)

	if sit_tex != null:
		_emperor_uses_external_sit = true
		var sit_norm: ImageTexture = HD2DCharacterBuilder.get_or_generate_normal_map(sit_tex, active_sit_path)
		_configure_external_emperor_sprite(sit_tex, sit_norm, 1)
	elif idle_strip_tex != null:
		_emperor_uses_idle_strip = true
		var strip_norm: ImageTexture = HD2DCharacterBuilder.get_or_generate_normal_map(idle_strip_tex, EMPEROR_IDLE_TEXTURE_PATH)
		_configure_external_emperor_sprite(idle_strip_tex, strip_norm, 4)
	else:
		_emperor_frames = PixelSpriteFactory.create_emperor_frame_set()
		PixelSpriteFactory.configure_hd2d_sprite(emperor_sprite, _emperor_frames.albedo_textures[0])
		_emperor_material = HD2DCharacterBuilder.create_character_material(
			_emperor_frames.albedo_textures[0],
			_emperor_frames.normal_textures[0],
			false
		)
		_apply_emperor_contour_boost(_emperor_material)
		emperor_sprite.material_override = _emperor_material
		emperor_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

		if _emperor_contact_shadow == null:
			_emperor_contact_shadow = HD2DCharacterBuilder.create_contact_shadow(0.36, 0.21)
			emperor_sprite.add_child(_emperor_contact_shadow)
		var carpet_local_y: float = (1.245 - emperor_sprite.position.y) / maxf(0.01, emperor_sprite.scale.y)
		_emperor_contact_shadow.position = Vector3(0.0, carpet_local_y, 0.0)


func _configure_external_emperor_sprite(
	albedo_tex: Texture2D,
	normal_tex: ImageTexture,
	frame_cols: int
) -> void:
	emperor_sprite.hframes = frame_cols
	emperor_sprite.vframes = 1
	emperor_sprite.frame = 0
	emperor_sprite.texture = albedo_tex

	# 端坐于垫高龙椅须弥座（顶面 y = 1.405）正中、调低御案（z = -4.22）之后，低俯角下完整露出上半身与面部
	emperor_sprite.position = Vector3(0.0, 1.40, -5.50)
	emperor_sprite.scale = Vector3(1.0, EMPEROR_VERTICAL_COMPENSATION, 1.0)

	var tex_h: float = maxf(1.0, float(albedo_tex.get_height()))
	emperor_sprite.pixel_size = EMPEROR_TARGET_HEIGHT / (tex_h * EMPEROR_VERTICAL_COMPENSATION)
	emperor_sprite.offset = Vector2(0.0, tex_h * 0.5 - 2.0)
	emperor_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	emperor_sprite.shaded = true
	emperor_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	emperor_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	emperor_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	_emperor_material = HD2DCharacterBuilder.create_character_material(albedo_tex, normal_tex, true)
	_apply_emperor_contour_boost(_emperor_material)
	emperor_sprite.material_override = _emperor_material

	var inv_scale_y: float = 1.0 / maxf(0.01, emperor_sprite.scale.y)
	if _emperor_contact_shadow == null:
		_emperor_contact_shadow = HD2DCharacterBuilder.create_contact_shadow(0.42, 0.24)
		emperor_sprite.add_child(_emperor_contact_shadow)
	_emperor_contact_shadow.position = Vector3(0.0, (1.418 - emperor_sprite.position.y) * inv_scale_y, 0.0)

	if _emperor_floor_reflection == null:
		_emperor_floor_reflection = HD2DCharacterBuilder.create_floor_reflection(albedo_tex, emperor_sprite.pixel_size)
		emperor_sprite.add_child(_emperor_floor_reflection)
	else:
		_emperor_floor_reflection.texture = albedo_tex
		_emperor_floor_reflection.pixel_size = emperor_sprite.pixel_size
		_emperor_floor_reflection.offset = Vector2(0.0, -tex_h * 0.5)
	_emperor_floor_reflection.hframes = frame_cols
	_emperor_floor_reflection.frame = 0
	_emperor_floor_reflection.position = Vector3(0.0, (1.412 - emperor_sprite.position.y) * inv_scale_y, 0.0)


func _apply_emperor_contour_boost(mat: StandardMaterial3D) -> void:
	## 仅针对龙椅皇帝材质做轮廓分离：强化暖色边缘光 + 极克制自发光补底，避免黑龙袍撞暗红椅背。
	if mat == null:
		return
	mat.rim_enabled = true
	mat.rim = 0.48
	mat.rim_tint = 0.70
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission = Color(1.0, 0.96, 0.90, 1.0)
	mat.emission_texture = mat.albedo_texture
	mat.emission_energy_multiplier = 0.10


func _build_throne_hall_diorama() -> void:
	var build_result: ThroneHallBuilder.BuildResult = ThroneHallBuilder.build_diorama(
		throne_hall,
		self
	)
	_officials_root = get_node_or_null("CourtOfficials") as Node3D
	_lanterns = build_result.lanterns
	_civil_officials = build_result.civil_officials
	_military_officials = build_result.military_officials

	_all_officials.clear()
	_all_officials.append_array(_civil_officials)
	_all_officials.append_array(_military_officials)

	for official: CourtOfficial in _all_officials:
		official.clicked.connect(_on_official_clicked)

	_refresh_hall_officials_appearance()


func _refresh_hall_officials_appearance() -> void:
	if GameState.court_manager == null:
		return
	for official: CourtOfficial in _all_officials:
		if not is_instance_valid(official):
			continue
		var holder: Dictionary = {}
		if not official.roster_position_id.is_empty():
			holder = GameState.court_manager.get_minister(official.roster_position_id)
		official.apply_official_appearance(holder)


func _setup_palace_overworld() -> void:
	_palace_overworld = PALACE_OVERWORLD_SCENE.instantiate() as PalaceOverworld
	_palace_overworld.position = OVERWORLD_WORLD_OFFSET
	add_child(_palace_overworld)
	_palace_overworld.building_hovered.connect(_on_overworld_building_hovered)
	_palace_overworld.building_unhovered.connect(_on_overworld_building_unhovered)
	_palace_overworld.building_clicked.connect(_on_overworld_building_clicked)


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
	var emperor_depth: float = maxf(2.0, -main_camera.to_local(emperor_focus_world).z)

	# 清晰焦段覆盖最前排大臣至龙椅上的皇帝，确保 9 位角色全部绝对锐利
	var nearest_official_depth: float = emperor_depth - 7.0
	for official: CourtOfficial in _all_officials:
		if not is_instance_valid(official):
			continue
		var off_world: Vector3 = official.global_position + Vector3(0.0, 0.9, 0.0)
		var off_depth: float = -main_camera.to_local(off_world).z
		if off_depth > 1.0 and off_depth < nearest_official_depth:
			nearest_official_depth = off_depth

	camera_attrs.dof_blur_far_enabled = true
	camera_attrs.dof_blur_far_distance = emperor_depth + DOF_FAR_CLEAR_MARGIN
	camera_attrs.dof_blur_far_transition = DOF_FAR_TRANSITION
	camera_attrs.dof_blur_near_enabled = true
	camera_attrs.dof_blur_near_distance = maxf(1.0, nearest_official_depth - DOF_NEAR_CLEAR_MARGIN)
	camera_attrs.dof_blur_near_transition = DOF_NEAR_TRANSITION
	camera_attrs.dof_blur_amount = DOF_BLUR_AMOUNT


func _setup_court_ui() -> void:
	# 0. 左上角（顶部栏下方）视图切换按钮：“步入太和殿” / “返回皇宫沙盘”
	_view_switch_button = Button.new()
	_view_switch_button.name = "ViewSwitchButton"
	_view_switch_button.anchor_left = 0.0
	_view_switch_button.anchor_top = 0.0
	_view_switch_button.anchor_right = 0.0
	_view_switch_button.anchor_bottom = 0.0
	_view_switch_button.offset_left = 24.0
	_view_switch_button.offset_top = 68.0
	_view_switch_button.offset_right = 216.0
	_view_switch_button.offset_bottom = 108.0
	_view_switch_button.add_theme_font_size_override("font_size", 16)
	_view_switch_button.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78, 1.0))
	_view_switch_button.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.88, 1.0))
	_view_switch_button.add_theme_color_override("font_disabled_color", Color(0.70, 0.66, 0.60, 0.85))
	_apply_button_styles(
		_view_switch_button,
		Color(0.52, 0.14, 0.12, 0.95),
		Color(0.64, 0.18, 0.14, 1.0),
		Color(0.40, 0.10, 0.09, 1.0),
		Color(0.84, 0.66, 0.28, 1.0)
	)
	_view_switch_button.pressed.connect(_on_view_switch_button_pressed)
	hud_layer.add_child(_view_switch_button)

	# 0b. 皇宫沙盘建筑悬停名牌（底部居中悬浮）
	_overworld_nameplate_panel = PanelContainer.new()
	_overworld_nameplate_panel.name = "OverworldBuildingNameplate"
	_overworld_nameplate_panel.visible = false
	_overworld_nameplate_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overworld_nameplate_panel.anchor_left = 0.5
	_overworld_nameplate_panel.anchor_right = 0.5
	_overworld_nameplate_panel.anchor_top = 1.0
	_overworld_nameplate_panel.anchor_bottom = 1.0
	_overworld_nameplate_panel.offset_left = -220.0
	_overworld_nameplate_panel.offset_right = 220.0
	_overworld_nameplate_panel.offset_top = -112.0
	_overworld_nameplate_panel.offset_bottom = -64.0
	_overworld_nameplate_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var np_style: StyleBoxFlat = StyleBoxFlat.new()
	np_style.bg_color = Color(0.14, 0.09, 0.08, 0.92)
	np_style.border_color = Color(0.84, 0.66, 0.28, 0.95)
	np_style.set_border_width_all(2)
	np_style.set_corner_radius_all(5)
	np_style.content_margin_left = 18.0
	np_style.content_margin_top = 8.0
	np_style.content_margin_right = 18.0
	np_style.content_margin_bottom = 8.0
	_overworld_nameplate_panel.add_theme_stylebox_override("panel", np_style)

	_overworld_nameplate_label = Label.new()
	_overworld_nameplate_label.name = "NameplateLabel"
	_overworld_nameplate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overworld_nameplate_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_overworld_nameplate_label.add_theme_font_size_override("font_size", 17)
	_overworld_nameplate_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.74, 1.0))
	_overworld_nameplate_panel.add_child(_overworld_nameplate_label)
	hud_layer.add_child(_overworld_nameplate_panel)

	# 0c. 皇宫沙盘左下角镜头操作提示
	_overworld_hint_panel = PanelContainer.new()
	_overworld_hint_panel.name = "OverworldHintPanel"
	_overworld_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overworld_hint_panel.anchor_left = 0.0
	_overworld_hint_panel.anchor_top = 1.0
	_overworld_hint_panel.anchor_right = 0.0
	_overworld_hint_panel.anchor_bottom = 1.0
	_overworld_hint_panel.offset_left = 24.0
	_overworld_hint_panel.offset_top = -60.0
	_overworld_hint_panel.offset_right = 432.0
	_overworld_hint_panel.offset_bottom = -22.0
	_overworld_hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var ow_hint_style: StyleBoxFlat = StyleBoxFlat.new()
	ow_hint_style.bg_color = Color(0.12, 0.08, 0.07, 0.82)
	ow_hint_style.border_color = Color(0.76, 0.58, 0.24, 0.72)
	ow_hint_style.set_border_width_all(1)
	ow_hint_style.set_corner_radius_all(4)
	ow_hint_style.content_margin_left = 12.0
	ow_hint_style.content_margin_top = 8.0
	ow_hint_style.content_margin_right = 12.0
	ow_hint_style.content_margin_bottom = 8.0
	_overworld_hint_panel.add_theme_stylebox_override("panel", ow_hint_style)

	var ow_hint_label: Label = Label.new()
	ow_hint_label.text = "右键/中键拖拽平移 · 滚轮缩放 · 点击太和殿上朝理政"
	ow_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ow_hint_label.add_theme_font_size_override("font_size", 13)
	ow_hint_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.72, 0.95))
	_overworld_hint_panel.add_child(ow_hint_label)
	hud_layer.add_child(_overworld_hint_panel)

	# 1. 底部左侧：金銮殿专属古风六部独立职能栏【吏】【户】【礼】【兵】【刑】【工】
	_build_six_ministries_dock()

	# 2. 底部右侧：金銮殿专属“批阅奏折”按钮（位于“下一回合”左侧）
	_review_memorials_button = Button.new()
	_review_memorials_button.name = "ReviewMemorialsButton"
	_review_memorials_button.anchor_left = 1.0
	_review_memorials_button.anchor_top = 1.0
	_review_memorials_button.anchor_right = 1.0
	_review_memorials_button.anchor_bottom = 1.0
	_review_memorials_button.offset_left = -376.0
	_review_memorials_button.offset_top = -72.0
	_review_memorials_button.offset_right = -184.0
	_review_memorials_button.offset_bottom = -24.0
	_review_memorials_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_review_memorials_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_review_memorials_button.add_theme_font_size_override("font_size", 18)
	_review_memorials_button.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78, 1.0))
	_review_memorials_button.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.86, 1.0))
	_review_memorials_button.add_theme_color_override("font_disabled_color", Color(0.72, 0.68, 0.62, 0.85))
	_apply_button_styles(
		_review_memorials_button,
		Color(0.54, 0.14, 0.12, 0.96),
		Color(0.66, 0.18, 0.14, 1.0),
		Color(0.42, 0.10, 0.09, 1.0),
		Color(0.84, 0.66, 0.28, 1.0)
	)
	_review_memorials_button.pressed.connect(_on_review_memorials_button_pressed)
	hud_layer.add_child(_review_memorials_button)

	# 3. 金銮殿专属操作提示条（本月奏折批完或切回沙盘时隐藏）
	_hint_panel = PanelContainer.new()
	_hint_panel.name = "CourtHintPanel"
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.anchor_left = 0.0
	_hint_panel.anchor_top = 1.0
	_hint_panel.anchor_right = 0.0
	_hint_panel.anchor_bottom = 1.0
	_hint_panel.offset_left = 24.0
	_hint_panel.offset_top = -118.0
	_hint_panel.offset_right = 456.0
	_hint_panel.offset_bottom = -84.0
	_hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var hint_style: StyleBoxFlat = StyleBoxFlat.new()
	hint_style.bg_color = Color(0.12, 0.08, 0.07, 0.80)
	hint_style.border_color = Color(0.76, 0.58, 0.24, 0.72)
	hint_style.set_border_width_all(1)
	hint_style.set_corner_radius_all(4)
	hint_style.content_margin_left = 12.0
	hint_style.content_margin_top = 6.0
	hint_style.content_margin_right = 12.0
	hint_style.content_margin_bottom = 6.0
	_hint_panel.add_theme_stylebox_override("panel", hint_style)

	var hint_label: Label = Label.new()
	hint_label.name = "HintLabel"
	hint_label.text = "点击带标记的大臣出列上奏；点其余大臣或下方六部可入衙理政"
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", 13)
	hint_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.72, 0.94))
	_hint_panel.add_child(hint_label)
	hud_layer.add_child(_hint_panel)

	# 4. 顶部下方简短朝堂批复/建筑提示横幅
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "CourtFeedbackToast"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -360.0
	_toast_panel.offset_right = 360.0
	_toast_panel.offset_top = 98.0
	_toast_panel.offset_bottom = 144.0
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

	# 5. 独立奏折审批弹窗子场景
	_memorial_popup = MEMORIAL_POPUP_SCENE.instantiate() as MemorialPopup
	_memorial_popup.option_selected.connect(_on_memorial_option_selected)
	_memorial_popup.closed.connect(_on_memorial_popup_closed)
	_memorial_popup.deferred.connect(_on_memorial_popup_deferred)
	hud_layer.add_child(_memorial_popup)

	# 6. 独立分部司署面板子场景
	_court_action_panel = COURT_ACTION_PANEL_SCENE.instantiate() as CourtActionPanel
	_court_action_panel.action_selected.connect(_on_court_action_selected)
	_court_action_panel.open_roster_requested.connect(_on_open_roster_requested)
	_court_action_panel.closed.connect(_on_court_action_panel_closed)
	hud_layer.add_child(_court_action_panel)

	# 7. 独立官制任免弹窗子场景
	_court_roster_popup = COURT_ROSTER_POPUP_SCENE.instantiate() as CourtRosterPopup
	_court_roster_popup.roster_changed.connect(_on_roster_changed)
	_court_roster_popup.closed.connect(_on_court_roster_closed)
	hud_layer.add_child(_court_roster_popup)

	# 8. 独立礼部殿试放榜弹窗子场景
	_exam_popup = EXAM_POPUP_SCENE.instantiate() as ExamPopup
	_exam_popup.exam_confirmed.connect(_on_exam_confirmed)
	hud_layer.add_child(_exam_popup)

	# 9. 危机预警与数值飘字覆盖层（置于业务弹窗之上）
	_feedback_overlay = HudFeedbackOverlay.new()
	hud_layer.add_child(_feedback_overlay)

	# 10. 独立结局结算弹窗（置于 HUD 最顶层）
	_ending_popup = ENDING_POPUP_SCENE.instantiate() as EndingPopup
	_ending_popup.restart_requested.connect(_on_restart_requested)
	hud_layer.add_child(_ending_popup)


func _build_six_ministries_dock() -> void:
	_ministry_dock = PanelContainer.new()
	_ministry_dock.name = "SixMinistriesDock"
	_ministry_dock.anchor_left = 0.0
	_ministry_dock.anchor_top = 1.0
	_ministry_dock.anchor_right = 0.0
	_ministry_dock.anchor_bottom = 1.0
	_ministry_dock.offset_left = 24.0
	_ministry_dock.offset_top = -80.0
	_ministry_dock.offset_right = 486.0
	_ministry_dock.offset_bottom = -22.0
	_ministry_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var dock_style: StyleBoxFlat = StyleBoxFlat.new()
	dock_style.bg_color = Color(0.14, 0.09, 0.08, 0.90)
	dock_style.border_color = Color(0.78, 0.60, 0.26, 0.90)
	dock_style.set_border_width_all(2)
	dock_style.set_corner_radius_all(5)
	dock_style.content_margin_left = 12.0
	dock_style.content_margin_top = 8.0
	dock_style.content_margin_right = 12.0
	dock_style.content_margin_bottom = 8.0
	_ministry_dock.add_theme_stylebox_override("panel", dock_style)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "MinistriesRow"
	row.add_theme_constant_override("separation", 6)
	_ministry_dock.add_child(row)

	var dock_title: Label = Label.new()
	dock_title.name = "DockTitleLabel"
	dock_title.custom_minimum_size = Vector2(52.0, 40.0)
	dock_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dock_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dock_title.add_theme_font_size_override("font_size", 14)
	dock_title.add_theme_color_override("font_color", Color(0.98, 0.86, 0.50, 1.0))
	dock_title.text = "六部\n司署"
	row.add_child(dock_title)

	var divider: ColorRect = ColorRect.new()
	divider.custom_minimum_size = Vector2(2.0, 34.0)
	divider.color = Color(0.76, 0.58, 0.24, 0.65)
	row.add_child(divider)

	_ministry_buttons.clear()
	for dept_id: String in CourtManager.DEPARTMENT_ORDER:
		var info: Dictionary = GameState.court_manager.get_department_info(dept_id)
		var btn: Button = Button.new()
		btn.name = "MinistryBtn_%s" % dept_id
		btn.custom_minimum_size = Vector2(54.0, 40.0)
		btn.text = "【%s】" % str(info["short"])
		btn.add_theme_font_size_override("font_size", 16)
		btn.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.88, 1.0))
		btn.add_theme_color_override("font_disabled_color", Color(0.66, 0.62, 0.56, 0.80))
		_apply_button_styles(
			btn,
			Color(0.36, 0.22, 0.11, 0.96),
			Color(0.54, 0.24, 0.13, 1.0),
			Color(0.28, 0.16, 0.08, 1.0),
			Color(0.82, 0.64, 0.28, 0.95)
		)
		btn.pressed.connect(_on_ministry_button_pressed.bind(dept_id))
		row.add_child(btn)
		_ministry_buttons[dept_id] = btn

	hud_layer.add_child(_ministry_dock)


func _switch_view_mode(new_mode: ViewMode) -> void:
	_view_mode = new_mode
	var is_overworld: bool = (_view_mode == ViewMode.OVERWORLD)

	# 3D 场景与专属光源/摄像机完全隔离，避免双主光叠加过曝
	throne_hall.visible = not is_overworld
	emperor_sprite.visible = not is_overworld
	morning_sun_light.visible = not is_overworld
	palace_lantern_light.visible = not is_overworld
	if _officials_root != null:
		_officials_root.visible = not is_overworld

	_palace_overworld.set_active(is_overworld)
	if not is_overworld:
		main_camera.current = true
		_overworld_nameplate_panel.visible = false

	# 仅在当前活跃的 3D 视图开启交互，关闭非活跃视图交互
	_set_officials_interaction_enabled((not is_overworld) and (not _is_any_modal_open()) and (not GameState.is_game_ended))
	_palace_overworld.set_interaction_enabled(is_overworld and (not _is_any_modal_open()) and (not GameState.is_game_ended))

	_update_court_controls()


func _refresh_ministry_tooltips() -> void:
	if GameState.court_manager == null:
		return

	for dept_id: String in CourtManager.DEPARTMENT_ORDER:
		if not _ministry_buttons.has(dept_id):
			continue
		var btn: Button = _ministry_buttons[dept_id]
		var info: Dictionary = GameState.court_manager.get_department_info(dept_id)
		var minister: Dictionary = GameState.court_manager.get_minister(dept_id)
		var extra_hint: String = "\n（内含：中央与地方官职任免）" if dept_id == "personnel" else ""

		if minister.is_empty():
			btn.tooltip_text = "%s · 尚书缺员\n%s%s" % [
				str(info["office"]),
				str(info["duty"]),
				extra_hint,
			]
		else:
			var stat_val: int = GameState.court_manager.get_minister_core_stat_value(dept_id)
			var bonus_txt: String = " ★事半功倍" if GameState.court_manager.has_minister_bonus(dept_id) else ""
			btn.tooltip_text = "%s · 尚书：%s（%s %d%s）\n%s%s" % [
				str(info["office"]),
				str(minister["name"]),
				str(info["primary_stat_label"]),
				stat_val,
				bonus_txt,
				str(info["duty"]),
				extra_hint,
			]


func _apply_button_styles(
	btn: Button,
	normal_bg: Color,
	hover_bg: Color,
	pressed_bg: Color,
	border_col: Color
) -> void:
	var normal_style: StyleBoxFlat = StyleBoxFlat.new()
	normal_style.bg_color = normal_bg
	normal_style.border_color = border_col
	normal_style.set_border_width_all(2)
	normal_style.set_corner_radius_all(4)
	normal_style.content_margin_left = 8.0
	normal_style.content_margin_right = 8.0

	var hover_style: StyleBoxFlat = normal_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = hover_bg
	hover_style.border_color = border_col.lightened(0.18)

	var pressed_style: StyleBoxFlat = normal_style.duplicate() as StyleBoxFlat
	pressed_style.bg_color = pressed_bg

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
	_set_officials_interaction_enabled(_view_mode == ViewMode.THRONE_HALL and not GameState.is_game_ended)
	_update_court_controls()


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


func _set_world_interactions_enabled(enabled: bool) -> void:
	if _view_mode == ViewMode.OVERWORLD:
		_set_officials_interaction_enabled(false)
		if _palace_overworld != null:
			_palace_overworld.set_interaction_enabled(enabled)
	else:
		if _palace_overworld != null:
			_palace_overworld.set_interaction_enabled(false)
		_set_officials_interaction_enabled(enabled)


func _is_any_modal_open() -> bool:
	return (
		_memorial_popup.visible
		or _court_action_panel.visible
		or _court_roster_popup.visible
		or _exam_popup.visible
		or _ending_popup.visible
	)


func _update_court_controls() -> void:
	var remaining: int = _get_remaining_memorial_count()
	var is_overworld: bool = (_view_mode == ViewMode.OVERWORLD)
	var is_ended: bool = GameState.is_game_ended or _ending_popup.visible
	var any_modal: bool = _is_any_modal_open()
	var is_busy: bool = _is_official_transitioning or any_modal or is_ended

	# 顶部左侧视图切换按钮
	_view_switch_button.visible = not is_ended
	_view_switch_button.disabled = is_busy
	if is_overworld:
		_view_switch_button.text = "步入太和殿 (%d折) →" % remaining if remaining > 0 else "步入太和殿 →"
		_view_switch_button.tooltip_text = "切换至太和殿金銮殿早朝视图，批阅奏折与颁布六部政务"
	else:
		_view_switch_button.text = "← 返回皇宫沙盘"
		_view_switch_button.tooltip_text = "退朝返回微缩皇宫沙盘俯瞰紫禁城"

	# 皇宫沙盘专属底部提示
	_overworld_hint_panel.visible = is_overworld and (not any_modal) and (not is_ended)
	if not is_overworld or any_modal or is_ended:
		_overworld_nameplate_panel.visible = false

	# 金銮殿专属底部控件（在沙盘模式下隐藏）
	_ministry_dock.visible = not is_overworld
	_review_memorials_button.visible = not is_overworld

	for dept_id: String in _ministry_buttons.keys():
		_ministry_buttons[dept_id].disabled = is_busy

	_refresh_ministry_tooltips()

	if is_ended:
		_review_memorials_button.disabled = true
		next_turn_button.disabled = true
		_hint_panel.visible = false
		return

	if remaining > 0:
		_review_memorials_button.disabled = is_busy
		_review_memorials_button.text = "批阅奏折 (%d)" % remaining
		next_turn_button.disabled = true
		next_turn_button.tooltip_text = "尚有 %d 份奏折待批阅，请步入太和殿批毕再推进下一回合" % remaining
		_hint_panel.visible = (not is_overworld) and (not any_modal)
	else:
		_review_memorials_button.disabled = true
		_review_memorials_button.text = "本月政务已毕"
		next_turn_button.disabled = is_busy
		next_turn_button.tooltip_text = "进入下一月并自动结算税收与粮草"
		_hint_panel.visible = false


func _on_view_switch_button_pressed() -> void:
	if _is_official_transitioning or _is_any_modal_open() or GameState.is_game_ended:
		return
	if _view_mode == ViewMode.OVERWORLD:
		_switch_view_mode(ViewMode.THRONE_HALL)
	else:
		_switch_view_mode(ViewMode.OVERWORLD)


func _on_overworld_building_hovered(
	_building_id: String,
	display_name: String,
	subtitle: String
) -> void:
	if _view_mode != ViewMode.OVERWORLD or _is_any_modal_open() or GameState.is_game_ended:
		return
	_overworld_nameplate_label.text = "【%s】  ·  %s" % [display_name, subtitle]
	_overworld_nameplate_panel.visible = true


func _on_overworld_building_unhovered() -> void:
	_overworld_nameplate_panel.visible = false


func _on_overworld_building_clicked(building_id: String) -> void:
	if _view_mode != ViewMode.OVERWORLD or _is_any_modal_open() or GameState.is_game_ended:
		return
	if building_id == "taihe_hall":
		_switch_view_mode(ViewMode.THRONE_HALL)
		return

	var hint_msg: String = UNOPENED_BUILDING_HINTS.get(
		building_id,
		"该处宫殿尚未整备，敬请期待后续更新。"
	)
	_show_feedback_toast(hint_msg)


func _open_department_office(dept_id: String) -> void:
	if _is_official_transitioning or _is_any_modal_open() or GameState.is_game_ended:
		return
	_set_world_interactions_enabled(false)
	_court_action_panel.open_for_department(dept_id)
	_update_court_controls()


func _begin_official_audience(official: CourtOfficial) -> void:
	if _view_mode != ViewMode.THRONE_HALL or _is_official_transitioning or _is_any_modal_open() or GameState.is_game_ended:
		return
	if official == null or not official.has_memorial():
		return

	_is_official_transitioning = true
	_active_official = official
	_set_world_interactions_enabled(false)
	_update_court_controls()

	var step_out_tween: Tween = official.play_step_out()
	await step_out_tween.finished

	if not is_instance_valid(self) or not is_instance_valid(official) or GameState.is_game_ended:
		return

	_is_official_transitioning = false
	var current_number: int = _completed_memorials_this_turn + 1
	_memorial_popup.open_memorial(
		official.get_memorial(),
		current_number,
		_turn_total_memorials
	)
	_update_court_controls()


func _on_official_clicked(official: CourtOfficial) -> void:
	if _view_mode != ViewMode.THRONE_HALL or _is_official_transitioning or _is_any_modal_open() or GameState.is_game_ended:
		return
	if official.has_memorial():
		_begin_official_audience(official)
	else:
		_open_department_office(official.department_id)


func _on_review_memorials_button_pressed() -> void:
	var next_official: CourtOfficial = _find_first_pending_official()
	if next_official != null:
		_begin_official_audience(next_official)


func _on_ministry_button_pressed(dept_id: String) -> void:
	_open_department_office(dept_id)


func _on_court_action_selected(
	dept_id: String,
	action_id: String,
	action_name: String,
	effects: Dictionary,
	conflict_group: String,
	max_uses_per_turn: int,
	special_type: String,
	feedback_text: String
) -> void:
	var result: Dictionary = GameState.execute_department_action(
		dept_id,
		action_id,
		action_name,
		effects,
		conflict_group,
		max_uses_per_turn,
		special_type,
		feedback_text
	)
	if not bool(result.get("success", false)):
		_court_action_panel.refresh_state()
		return

	_pulse_status_bar()
	if GameState.is_game_ended:
		return

	if bool(result.get("open_exam", false)):
		_court_action_panel.close_panel()
		_set_world_interactions_enabled(false)
		var candidates: Array[Dictionary] = GameState.court_manager.generate_exam_candidates(EXAM_CANDIDATE_COUNT)
		_exam_popup.open_exam(candidates)
		_update_court_controls()
		return

	_court_action_panel.show_action_feedback(str(result.get("feedback", feedback_text)))
	_update_court_controls()


func _on_exam_confirmed(
	candidates: Array[Dictionary],
	admitted_ids: Array[String],
	manual_top_three: Dictionary
) -> void:
	var exam_res: Dictionary = GameState.court_manager.finalize_exam(
		candidates,
		admitted_ids,
		manual_top_three
	)
	if not GameState.is_game_ended and not _ending_popup.visible:
		_set_world_interactions_enabled(true)
	_update_court_controls()
	_show_feedback_toast(str(exam_res.get("summary", "殿试放榜已毕。")))


func _on_open_roster_requested(dept_id: String) -> void:
	if GameState.is_game_ended or _ending_popup.visible:
		return
	_set_world_interactions_enabled(false)
	_court_roster_popup.open_roster(dept_id)
	_update_court_controls()


func _on_roster_changed() -> void:
	_refresh_ministry_tooltips()
	_refresh_hall_officials_appearance()


func _on_court_roster_closed() -> void:
	if not GameState.is_game_ended and not _ending_popup.visible:
		_set_world_interactions_enabled(true)
	_update_court_controls()


func _on_court_action_panel_closed() -> void:
	if not GameState.is_game_ended and not _ending_popup.visible:
		_set_world_interactions_enabled(true)
	_update_court_controls()


func _on_memorial_option_selected(effects: Dictionary, result_text: String) -> void:
	GameState.apply_effects(effects)
	_pulse_status_bar()
	if not GameState.is_game_ended:
		_show_feedback_toast("【朱批】%s" % result_text)


func _on_memorial_popup_closed() -> void:
	if GameState.is_game_ended or _ending_popup.visible:
		return

	_is_official_transitioning = true
	_update_court_controls()

	if is_instance_valid(_active_official):
		var returning_official: CourtOfficial = _active_official
		returning_official.clear_memorial()
		_completed_memorials_this_turn += 1
		_update_court_controls()

		var step_back_tween: Tween = returning_official.play_step_back()
		await step_back_tween.finished

	if not is_instance_valid(self) or GameState.is_game_ended:
		return

	_active_official = null
	_is_official_transitioning = false
	_set_world_interactions_enabled(true)
	_update_court_controls()

	if _get_remaining_memorial_count() == 0:
		_show_feedback_toast("本月奏折已批毕，可继续入六部理政、退朝巡宫或点击「下一回合」。")


func _on_memorial_popup_deferred() -> void:
	if GameState.is_game_ended or _ending_popup.visible:
		return

	_is_official_transitioning = true
	_update_court_controls()

	if is_instance_valid(_active_official):
		var step_back_tween: Tween = _active_official.play_step_back()
		await step_back_tween.finished

	if not is_instance_valid(self) or GameState.is_game_ended:
		return

	_active_official = null
	_is_official_transitioning = false
	_set_world_interactions_enabled(true)
	_update_court_controls()


func _on_next_turn_button_pressed() -> void:
	if _is_official_transitioning or _is_any_modal_open() or GameState.is_game_ended:
		return
	var remaining: int = _get_remaining_memorial_count()
	if remaining > 0:
		_show_feedback_toast("尚有 %d 份奏折未批阅，请先步入太和殿处理本月政务。" % remaining)
		return

	GameState.next_turn()
	if GameState.is_game_ended:
		return

	_draw_memorials_for_current_turn()
	_show_feedback_toast("第 %d 年 %d 月早朝启幕，新呈奏折 %d 份。" % [
		GameState.year,
		GameState.month,
		_get_remaining_memorial_count(),
	])


func _on_game_state_deltas_applied(deltas: Dictionary) -> void:
	if _feedback_overlay != null:
		_feedback_overlay.spawn_floating_deltas(deltas)


func _on_game_ending_triggered(ending_data: Dictionary) -> void:
	_memorial_popup.visible = false
	_court_action_panel.close_panel()
	_court_roster_popup.close_roster()
	_exam_popup.close_exam()
	_overworld_nameplate_panel.visible = false
	_hide_toast()
	_is_official_transitioning = false
	_set_world_interactions_enabled(false)
	_update_court_controls()
	_ending_popup.open_ending(ending_data)


func _on_restart_requested() -> void:
	_ending_popup.close_ending()
	_memorial_popup.visible = false
	_court_action_panel.close_panel()
	_court_roster_popup.close_roster()
	_exam_popup.close_exam()
	_overworld_nameplate_panel.visible = false
	_hide_toast()
	_is_official_transitioning = false
	_active_official = null

	for official: CourtOfficial in _all_officials:
		if is_instance_valid(official):
			official.snap_to_home()

	if _feedback_overlay != null:
		_feedback_overlay.clear_floating_deltas()

	if _palace_overworld != null:
		_palace_overworld.reset_camera()

	GameState.reset_game()
	_refresh_emperor_appearance(true)
	_refresh_hall_officials_appearance()
	_draw_memorials_for_current_turn()
	_switch_view_mode(ViewMode.OVERWORLD)
	_show_feedback_toast("新君登基，第 1 年 1 月皇城启幕！点击太和殿即可上朝。")


func _show_feedback_toast(message: String) -> void:
	_toast_label.text = message
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_toast_panel.visible = true

	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(3.2)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.45)
	_toast_tween.tween_callback(_hide_toast)


func _hide_toast() -> void:
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	if _toast_panel != null:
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


func _update_emperor_idle_breathing(delta: float) -> void:
	if _emperor_uses_external_sit:
		return
	if _emperor_uses_idle_strip:
		_emperor_frame_timer += delta
		if _emperor_frame_timer >= EMPEROR_IDLE_STRIP_INTERVAL:
			_emperor_frame_timer -= EMPEROR_IDLE_STRIP_INTERVAL
			_emperor_frame_index = (_emperor_frame_index + 1) % 4
			emperor_sprite.frame = _emperor_frame_index
			if _emperor_floor_reflection != null:
				_emperor_floor_reflection.frame = _emperor_frame_index
		return
	if _emperor_frames == null or _emperor_material == null or _emperor_frames.get_frame_count() <= 1:
		return
	_emperor_frame_timer += delta
	if _emperor_frame_timer >= EMPEROR_BREATH_INTERVAL:
		_emperor_frame_timer -= EMPEROR_BREATH_INTERVAL
		_emperor_frame_index = (_emperor_frame_index + 1) % _emperor_frames.get_frame_count()
		var next_albedo: ImageTexture = _emperor_frames.albedo_textures[_emperor_frame_index]
		var next_normal: ImageTexture = _emperor_frames.normal_textures[_emperor_frame_index]
		emperor_sprite.texture = next_albedo
		_emperor_material.albedo_texture = next_albedo
		_emperor_material.emission_texture = next_albedo
		_emperor_material.normal_texture = next_normal


func _on_game_state_changed() -> void:
	_refresh_emperor_appearance()
	_refresh_hud()


func _refresh_hud() -> void:
	status_label.text = "第 %d 年 %d 月 | 国库：%d | 粮草：%d | 民心：%d" % [
		GameState.year,
		GameState.month,
		GameState.treasury,
		GameState.grain,
		GameState.popularity,
	]
	if _feedback_overlay != null:
		_feedback_overlay.refresh_crisis_warnings()
	if _court_action_panel != null and _court_action_panel.visible:
		_court_action_panel.refresh_state()
	if _court_roster_popup != null and _court_roster_popup.visible:
		_court_roster_popup.refresh_roster()
