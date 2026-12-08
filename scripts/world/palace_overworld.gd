class_name PalaceOverworld
extends Node3D

## 移轴镜头微缩皇宫沙盘控制器：动态构建紫禁城 8 大地标、巡逻禁军，处理镜头平移缩放与建筑悬停/点击交互。

signal building_hovered(building_id: String, display_name: String, subtitle: String)
signal building_unhovered
signal building_clicked(building_id: String)

const CAMERA_BACK_DIR: Vector3 = Vector3(0.0, 0.601815, 0.798636)
const DEFAULT_FOCUS: Vector3 = Vector3(0.0, 0.0, 2.5)
const DEFAULT_ZOOM_DISTANCE: float = 98.0
const MIN_ZOOM_DISTANCE: float = 56.0
const MAX_ZOOM_DISTANCE: float = 120.0
const ZOOM_STEP: float = 7.5
const PAN_LIMIT_X: float = 20.0
const PAN_LIMIT_Z: float = 18.0
const PAN_SENSITIVITY: float = 0.055
const CAMERA_SMOOTH_SPEED: float = 10.0

const GUARD_PIXEL_SIZE: float = 0.055
const GUARD_SPEED: float = 1.45

const TEX_ROOF_GOLD: String = "res://assets/textures/roof_gold_glazed.png"
const TEX_ROOF_GOLD_NORMAL: String = "res://assets/textures/roof_gold_glazed_normal.png"
const TEX_ROOF_GRAY: String = "res://assets/textures/roof_gray_slate.png"
const TEX_ROOF_GRAY_NORMAL: String = "res://assets/textures/roof_gray_slate_normal.png"
const TEX_WALL_CRIMSON: String = "res://assets/textures/wall_crimson_palace.png"
const TEX_WALL_CRIMSON_NORMAL: String = "res://assets/textures/wall_crimson_palace_normal.png"
const TEX_COURTYARD_STONE: String = "res://assets/textures/courtyard_stone_paver.png"
const TEX_COURTYARD_STONE_NORMAL: String = "res://assets/textures/courtyard_stone_paver_normal.png"


class BuildingEntry extends RefCounted:
	var id: String = ""
	var display_name: String = ""
	var subtitle: String = ""
	var visuals: Array[GeometryInstance3D] = []


class GuardPatrolData extends RefCounted:
	var sprite: Sprite3D
	var material: StandardMaterial3D
	var contact_shadow: MeshInstance3D
	var x_pos: float = 0.0
	var z_min: float = 6.5
	var z_max: float = 14.5
	var direction: float = 1.0
	var speed: float = 1.4
	var phase: float = 0.0
	var frame_timer: float = 0.0
	var frame_interval: float = 0.72
	var frame_index: int = 0


@onready var overworld_sun: DirectionalLight3D = %OverworldSunLight
@onready var overworld_camera: Camera3D = %OverworldCamera
@onready var diorama_root: Node3D = %DioramaRoot
@onready var tilt_shift_layer: CanvasLayer = %TiltShiftLayer

var _is_active: bool = false
var _interaction_enabled: bool = true
var _is_dragging: bool = false
var _elapsed_time: float = 0.0

var _current_zoom: float = DEFAULT_ZOOM_DISTANCE
var _target_zoom: float = DEFAULT_ZOOM_DISTANCE
var _current_focus: Vector3 = DEFAULT_FOCUS
var _target_focus: Vector3 = DEFAULT_FOCUS

var _buildings: Dictionary[String, BuildingEntry] = {}
var _hovered_building_id: String = ""
var _guard_frame_set: HD2DCharacterBuilder.CharacterFrameSet
var _guards: Array[GuardPatrolData] = []

var _hover_overlay_mat: StandardMaterial3D
var _gold_roof_mat: StandardMaterial3D
var _gray_roof_mat: StandardMaterial3D
var _green_roof_mat: StandardMaterial3D
var _palace_wall_mat: StandardMaterial3D
var _marble_mat: StandardMaterial3D
var _marble_plaza_mat: StandardMaterial3D
var _yellow_earth_mat: StandardMaterial3D
var _dark_wood_mat: StandardMaterial3D
var _gold_trim_mat: StandardMaterial3D
var _water_mat: StandardMaterial3D
var _grass_mat: StandardMaterial3D
var _tree_dark_mat: StandardMaterial3D
var _tree_mid_mat: StandardMaterial3D
var _tree_light_mat: StandardMaterial3D
var _flag_red_mat: StandardMaterial3D
var _iron_mat: StandardMaterial3D
var _outer_ground_mat: StandardMaterial3D
var _outer_plaza_mat: StandardMaterial3D


func _ready() -> void:
	_init_materials()
	_build_palace_diorama()
	_build_patrolling_guards()
	_update_camera_transform()
	set_active(false)


func set_active(active: bool) -> void:
	_is_active = active
	visible = active
	overworld_sun.visible = active
	tilt_shift_layer.visible = active
	if active:
		overworld_camera.current = true
		_update_camera_transform()
	else:
		_is_dragging = false
		_clear_hover_state()


func set_interaction_enabled(enabled: bool) -> void:
	_interaction_enabled = enabled
	if not enabled:
		_is_dragging = false
		_clear_hover_state()


func reset_camera() -> void:
	_target_focus = DEFAULT_FOCUS
	_target_zoom = DEFAULT_ZOOM_DISTANCE


func _unhandled_input(event: InputEvent) -> void:
	if not _is_active or not _interaction_enabled:
		return

	if event is InputEventMouseButton:
		var mouse_btn: InputEventMouseButton = event
		if mouse_btn.button_index == MOUSE_BUTTON_RIGHT or mouse_btn.button_index == MOUSE_BUTTON_MIDDLE:
			_is_dragging = mouse_btn.pressed
		elif mouse_btn.pressed and mouse_btn.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_zoom = clampf(_target_zoom - ZOOM_STEP, MIN_ZOOM_DISTANCE, MAX_ZOOM_DISTANCE)
		elif mouse_btn.pressed and mouse_btn.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_zoom = clampf(_target_zoom + ZOOM_STEP, MIN_ZOOM_DISTANCE, MAX_ZOOM_DISTANCE)
	elif event is InputEventMouseMotion and _is_dragging:
		var motion: InputEventMouseMotion = event
		var pan_scale: float = (_current_zoom / DEFAULT_ZOOM_DISTANCE) * PAN_SENSITIVITY
		_target_focus.x = clampf(_target_focus.x - motion.relative.x * pan_scale, -PAN_LIMIT_X, PAN_LIMIT_X)
		_target_focus.z = clampf(_target_focus.z - motion.relative.y * pan_scale * 1.25, -PAN_LIMIT_Z, PAN_LIMIT_Z)


func _process(delta: float) -> void:
	if not _is_active:
		return

	_elapsed_time += delta
	var smooth_t: float = minf(1.0, delta * CAMERA_SMOOTH_SPEED)
	_current_zoom = lerpf(_current_zoom, _target_zoom, smooth_t)
	_current_focus = _current_focus.lerp(_target_focus, smooth_t)
	_update_camera_transform()
	_update_guard_patrols(delta)


func _update_camera_transform() -> void:
	if overworld_camera == null:
		return
	overworld_camera.position = _current_focus + CAMERA_BACK_DIR * _current_zoom


func _update_guard_patrols(delta: float) -> void:
	for g: GuardPatrolData in _guards:
		var next_z: float = g.sprite.position.z + g.direction * g.speed * delta
		if next_z >= g.z_max:
			next_z = g.z_max
			g.direction = -1.0
		elif next_z <= g.z_min:
			next_z = g.z_min
			g.direction = 1.0
		var step_bob: float = absf(sin(_elapsed_time * 7.0 + g.phase)) * 0.055
		var guard_y: float = 0.16 + step_bob
		g.sprite.position = Vector3(g.x_pos, guard_y, next_z)

		# 将微缩禁军的接触阴影牢牢贴合在太和广场顶面（y = 0.15）上方 0.015 处，避免踏步悬空或闪烁
		if g.contact_shadow != null:
			g.contact_shadow.position.y = (0.165 - guard_y) / maxf(0.01, g.sprite.scale.y)

		# 2 帧错峰像素微动（同步更新 albedo 与圆柱法线图）
		if _guard_frame_set != null and _guard_frame_set.get_frame_count() > 1 and g.material != null:
			g.frame_timer += delta
			if g.frame_timer >= g.frame_interval:
				g.frame_timer -= g.frame_interval
				g.frame_index = (g.frame_index + 1) % _guard_frame_set.get_frame_count()
				var next_albedo: ImageTexture = _guard_frame_set.albedo_textures[g.frame_index]
				var next_normal: ImageTexture = _guard_frame_set.normal_textures[g.frame_index]
				g.sprite.texture = next_albedo
				g.material.albedo_texture = next_albedo
				g.material.normal_texture = next_normal


func _init_materials() -> void:
	_hover_overlay_mat = StandardMaterial3D.new()
	_hover_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hover_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hover_overlay_mat.albedo_color = Color(1.0, 0.90, 0.56, 0.22)

	# 琉璃瓦顶（优先加载 128x128 琥珀金琉璃瓦 + Sobel 法线图，缺失时回退程序化贴图）
	_gold_roof_mat = _create_textured_mat(
		_create_amber_roof_tile_texture(),
		Vector3(0.45, 0.45, 0.45),
		0.72,
		0.10
	)
	if HD2DCharacterBuilder.apply_external_surface_textures(
		_gold_roof_mat,
		TEX_ROOF_GOLD,
		TEX_ROOF_GOLD_NORMAL,
		0.52
	):
		_gold_roof_mat.uv1_scale = Vector3(0.32, 0.32, 0.32)
		_gold_roof_mat.albedo_color = Color(0.95, 0.93, 0.90, 1.0)

	# 东西六部灰瓦（优先加载 128x128 青灰筒瓦 + Sobel 法线图）
	_gray_roof_mat = _create_textured_mat(
		_create_slate_roof_tile_texture(),
		Vector3(0.45, 0.45, 0.45),
		0.84,
		0.04
	)
	if HD2DCharacterBuilder.apply_external_surface_textures(
		_gray_roof_mat,
		TEX_ROOF_GRAY,
		TEX_ROOF_GRAY_NORMAL,
		0.48
	):
		_gray_roof_mat.uv1_scale = Vector3(0.32, 0.32, 0.32)

	# 文华殿沉稳青绿琉璃瓦
	_green_roof_mat = _create_textured_mat(
		_create_jade_roof_tile_texture(),
		Vector3(0.45, 0.45, 0.45),
		0.76,
		0.06
	)

	# 宫墙与殿柱（优先加载 128x128 故宫红墙 + Sobel 法线图）
	_palace_wall_mat = _create_textured_mat(
		_create_crimson_wall_texture(),
		Vector3(0.35, 0.35, 0.35),
		0.90,
		0.0
	)
	if HD2DCharacterBuilder.apply_external_surface_textures(
		_palace_wall_mat,
		TEX_WALL_CRIMSON,
		TEX_WALL_CRIMSON_NORMAL,
		0.46
	):
		_palace_wall_mat.uv1_scale = Vector3(0.28, 0.28, 0.28)
		_palace_wall_mat.albedo_color = Color(0.92, 0.90, 0.88, 1.0)

	# 大广场青石板地面（优先加载 128x128 青石板 + Sobel 法线图，大气尺度不细碎）
	_marble_plaza_mat = _create_textured_mat(
		_create_plaza_stone_texture(),
		Vector3(0.24, 0.24, 0.24),
		0.90,
		0.0
	)
	if HD2DCharacterBuilder.apply_external_surface_textures(
		_marble_plaza_mat,
		TEX_COURTYARD_STONE,
		TEX_COURTYARD_STONE_NORMAL,
		0.42
	):
		_marble_plaza_mat.uv1_scale = Vector3(0.16, 0.16, 0.16)
		_marble_plaza_mat.albedo_color = Color(0.94, 0.93, 0.91, 1.0)
	# 汉白玉须弥座、御阶与栏杆（沉稳暖灰石色，不发白刺眼）
	_marble_mat = _create_plain_mat(Color(0.643, 0.616, 0.569, 1.0), 0.90, 0.0)

	# 演武校场黄土
	_yellow_earth_mat = _create_textured_mat(
		PixelSpriteFactory.create_yellow_earth_texture(),
		Vector3(0.32, 0.32, 0.32),
		0.94,
		0.0
	)
	_yellow_earth_mat.albedo_color = Color(0.88, 0.85, 0.78, 1.0)

	_dark_wood_mat = _create_plain_mat(Color(0.24, 0.12, 0.09, 1.0), 0.84, 0.02)
	_gold_trim_mat = _create_plain_mat(Color(0.702, 0.510, 0.157, 1.0), 0.54, 0.34)

	# 护城河与御花园水池（深沉黛蓝/碧玉色 #2B5663，低粗糙度反射清晨天光）
	_water_mat = _create_plain_mat(Color(0.169, 0.337, 0.388, 1.0), 0.21, 0.16)
	_water_mat.metallic_specular = 0.72

	_grass_mat = _create_plain_mat(Color(0.28, 0.39, 0.25, 1.0), 0.92, 0.0)
	_tree_dark_mat = _create_plain_mat(Color(0.16, 0.28, 0.18, 1.0), 0.90, 0.0)
	_tree_mid_mat = _create_plain_mat(Color(0.22, 0.37, 0.22, 1.0), 0.88, 0.0)
	_tree_light_mat = _create_plain_mat(Color(0.29, 0.45, 0.27, 1.0), 0.88, 0.0)
	_flag_red_mat = _create_plain_mat(Color(0.54, 0.13, 0.13, 1.0), 0.88, 0.0)
	_iron_mat = _create_plain_mat(Color(0.34, 0.37, 0.41, 1.0), 0.52, 0.55)

	# 宫墙外围深青灰石板/暗土落地铺装（消除拖拽与缩放边缘黑边）
	_outer_ground_mat = _create_textured_mat(
		_create_outer_slate_texture(),
		Vector3(0.18, 0.18, 0.18),
		0.94,
		0.0
	)
	_outer_plaza_mat = _create_plain_mat(Color(0.33, 0.35, 0.37, 1.0), 0.92, 0.0)


func _build_palace_diorama() -> void:
	# 大范围外围深青灰石板/暗土地面 + 宫墙外侧过渡石坪（确保任意拖拽缩放无黑边虚空）
	_add_box(diorama_root, "OuterApron", Vector3(240.0, 0.6, 220.0), Vector3(0.0, -0.45, -4.0), _outer_ground_mat)
	_add_box(diorama_root, "OuterWallTerrace", Vector3(68.0, 0.28, 60.0), Vector3(0.0, -0.14, -2.0), _outer_plaza_mat)
	_add_box(diorama_root, "InnerPalaceGround", Vector3(54.0, 0.3, 46.0), Vector3(0.0, 0.0, -1.5), _marble_plaza_mat)

	# 紫禁城四周红墙与四角角楼（非交互背景构架）
	_build_perimeter_walls()

	# 1. 太和殿（正中核心 + 大广场）
	_build_taihe_hall()
	# 2. 东公署 · 吏户礼
	_build_ministry_wing("east_ministries", "东公署 · 吏户礼", "六部东司署 · 待扩建", 14.5)
	# 3. 西公署 · 兵刑工
	_build_ministry_wing("west_ministries", "西公署 · 兵刑工", "六部西司署 · 待扩建", -14.5)
	# 4. 文华殿 · 贡院（东翼中段 + 青松）
	_build_wenhua_hall()
	# 5. 演武校场（西翼中段 + 黄土广场 + 红旗兵器架）
	_build_training_ground()
	# 6. 御书房 · 养心殿（太和殿正北 + 暖色宫灯）
	_build_imperial_study()
	# 7. 御花园（最北侧绿树 + 浅蓝水池 + 石桥凉亭）
	_build_imperial_garden()
	# 8. 午门与护城河（最南端凹字形城楼 + 金水桥）
	_build_wumen_gate()


func _build_perimeter_walls() -> void:
	var walls_root: Node3D = Node3D.new()
	walls_root.name = "PerimeterWalls"
	diorama_root.add_child(walls_root)

	# 东西北三面紫禁城宫墙（南面由午门承接）
	_add_box(walls_root, "NorthWall", Vector3(54.0, 2.2, 1.2), Vector3(0.0, 1.1, -24.8), _palace_wall_mat)
	_add_box(walls_root, "NorthWallCap", Vector3(54.4, 0.28, 1.5), Vector3(0.0, 2.3, -24.8), _gold_roof_mat)

	for side: float in [-1.0, 1.0]:
		var suffix: String = "West" if side < 0.0 else "East"
		_add_box(walls_root, "%sWall" % suffix, Vector3(1.2, 2.2, 44.5), Vector3(side * 26.5, 1.1, -2.8), _palace_wall_mat)
		_add_box(walls_root, "%sWallCap" % suffix, Vector3(1.5, 0.28, 44.8), Vector3(side * 26.5, 2.3, -2.8), _gold_roof_mat)

	# 四隅角楼剪影
	var corner_coords: Array[Vector3] = [
		Vector3(-26.5, 0.0, -24.8),
		Vector3(26.5, 0.0, -24.8),
		Vector3(-26.5, 0.0, 18.8),
		Vector3(26.5, 0.0, 18.8),
	]
	for i: int in range(corner_coords.size()):
		var pos: Vector3 = corner_coords[i]
		_add_box(walls_root, "CornerBase_%d" % i, Vector3(2.8, 2.5, 2.8), Vector3(pos.x, 1.25, pos.z), _palace_wall_mat)
		_add_box(walls_root, "CornerRoom_%d" % i, Vector3(2.1, 1.1, 2.1), Vector3(pos.x, 3.0, pos.z), _palace_wall_mat)
		_add_box(walls_root, "CornerEave_%d" % i, Vector3(3.0, 0.35, 3.0), Vector3(pos.x, 3.65, pos.z), _gold_roof_mat)
		_add_pitched_roof(walls_root, "CornerRoof_%d" % i, Vector3(2.3, 1.0, 2.3), Vector3(pos.x, 4.3, pos.z), _gold_roof_mat)


func _build_taihe_hall() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Landmark_TaiheHall"
	diorama_root.add_child(root)
	var visuals: Array[GeometryInstance3D] = []

	# 殿前太和广场中轴御道（非高亮底面放 diorama_root，主体建筑纳入 visuals）
	_add_box(diorama_root, "TaiheImperialWalkway", Vector3(3.4, 0.06, 12.2), Vector3(0.0, 0.17, 10.6), _flag_red_mat)
	for side: float in [-1.0, 1.0]:
		_add_box(diorama_root, "WalkwayGoldTrim_%s" % ("L" if side < 0.0 else "R"), Vector3(0.24, 0.07, 12.2), Vector3(side * 1.82, 0.17, 10.6), _gold_trim_mat)

	# 三层汉白玉须弥座（最高最大）
	visuals.append(_add_box(root, "Tier1", Vector3(15.0, 0.72, 9.4), Vector3(0.0, 0.50, 0.5), _marble_mat))
	visuals.append(_add_box(root, "Tier2", Vector3(13.4, 0.68, 7.8), Vector3(0.0, 1.20, 0.5), _marble_mat))
	visuals.append(_add_box(root, "Tier3", Vector3(11.8, 0.64, 6.4), Vector3(0.0, 1.86, 0.5), _marble_mat))

	# 三出陛汉白玉御阶与丹陛石雕
	visuals.append(_add_box(root, "CenterStairs", Vector3(3.6, 1.7, 2.6), Vector3(0.0, 1.0, 4.8), _marble_mat))
	visuals.append(_add_box(root, "CenterDanbi", Vector3(1.5, 1.75, 2.7), Vector3(0.0, 1.02, 4.82), _gold_trim_mat))
	for sx: float in [-3.8, 3.8]:
		visuals.append(_add_box(root, "SideStairs_%s" % ("L" if sx < 0.0 else "R"), Vector3(1.6, 1.5, 2.2), Vector3(sx, 0.9, 4.7), _marble_mat))

	# 太和殿主体红墙与廊柱
	visuals.append(_add_box(root, "HallBody", Vector3(9.8, 2.5, 4.6), Vector3(0.0, 3.43, 0.5), _palace_wall_mat))
	for px: float in [-4.4, -2.6, -1.0, 1.0, 2.6, 4.4]:
		visuals.append(_add_cylinder(root, "Pillar_%d" % int(px * 10), 0.18, 2.5, Vector3(px, 3.43, 2.86), _palace_wall_mat))

	# 金字匾额
	visuals.append(_add_box(root, "TaihePlaque", Vector3(1.7, 0.62, 0.18), Vector3(0.0, 4.25, 2.95), _gold_trim_mat))

	# 重檐庑殿顶（下檐 + 斗拱平坐 + 上檐大坡顶 + 鎏金正脊）
	visuals.append(_add_box(root, "LowerEave", Vector3(12.2, 0.45, 6.8), Vector3(0.0, 4.82, 0.5), _gold_roof_mat))
	visuals.append(_add_box(root, "UpperClerestory", Vector3(8.6, 0.95, 3.8), Vector3(0.0, 5.48, 0.5), _dark_wood_mat))
	visuals.append(_add_box(root, "UpperEave", Vector3(11.0, 0.40, 5.8), Vector3(0.0, 6.12, 0.5), _gold_roof_mat))
	visuals.append(_add_pitched_roof(root, "MainRoofPrism", Vector3(10.2, 1.85, 5.1), Vector3(0.0, 7.22, 0.5), _gold_roof_mat))
	visuals.append(_add_box(root, "MainRidge", Vector3(9.4, 0.28, 0.36), Vector3(0.0, 8.20, 0.5), _gold_trim_mat))

	_register_building(
		"taihe_hall",
		"太和殿",
		"点击上朝理政",
		root,
		visuals,
		Vector3(0.0, 4.2, 0.8),
		Vector3(15.6, 8.6, 10.8)
	)


func _build_ministry_wing(
	building_id: String,
	display_name: String,
	subtitle: String,
	center_x: float
) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Landmark_%s" % building_id
	diorama_root.add_child(root)
	var visuals: Array[GeometryInstance3D] = []

	var z_center: float = 10.5
	# 长廊石台基 + 红墙 + 灰瓦坡顶
	visuals.append(_add_box(root, "Terrace", Vector3(8.6, 0.45, 10.6), Vector3(center_x, 0.36, z_center), _marble_mat))
	visuals.append(_add_box(root, "LongHallWall", Vector3(3.4, 1.85, 9.6), Vector3(center_x + (1.8 if center_x > 0.0 else -1.8), 1.50, z_center), _palace_wall_mat))
	visuals.append(_add_pitched_roof(root, "LongHallRoof", Vector3(4.3, 1.15, 10.4), Vector3(center_x + (1.8 if center_x > 0.0 else -1.8), 2.98, z_center), _gray_roof_mat, true))

	# 面向中轴广场的南北小配厢
	var inner_x: float = center_x + (-1.6 if center_x > 0.0 else 1.6)
	for dz: float in [-3.4, 3.4]:
		visuals.append(_add_box(root, "WingBox_%d" % int(dz), Vector3(3.2, 1.45, 2.6), Vector3(inner_x, 1.30, z_center + dz), _palace_wall_mat))
		visuals.append(_add_pitched_roof(root, "WingRoof_%d" % int(dz), Vector3(3.9, 0.90, 3.2), Vector3(inner_x, 2.45, z_center + dz), _gray_roof_mat))

	_register_building(
		building_id,
		display_name,
		subtitle,
		root,
		visuals,
		Vector3(center_x, 2.0, z_center),
		Vector3(9.4, 4.4, 11.2)
	)


func _build_wenhua_hall() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Landmark_WenhuaHall"
	diorama_root.add_child(root)
	var visuals: Array[GeometryInstance3D] = []

	var cx: float = 16.5
	var cz: float = -1.5

	# 院落石台与矮围墙
	visuals.append(_add_box(root, "CourtBase", Vector3(11.4, 0.42, 10.2), Vector3(cx, 0.35, cz), _marble_mat))
	visuals.append(_add_box(root, "SouthWall", Vector3(11.2, 1.0, 0.45), Vector3(cx, 1.05, cz + 4.8), _palace_wall_mat))
	visuals.append(_add_box(root, "GateRoof", Vector3(3.0, 0.55, 1.2), Vector3(cx, 1.85, cz + 4.8), _green_roof_mat))

	# 文华殿歇山顶主殿（青绿琉璃瓦 + 金脊，与太和殿明显区分）
	visuals.append(_add_box(root, "MainBody", Vector3(7.4, 2.1, 4.2), Vector3(cx, 1.60, cz - 1.4), _palace_wall_mat))
	visuals.append(_add_box(root, "MainEave", Vector3(8.8, 0.36, 5.4), Vector3(cx, 2.80, cz - 1.4), _green_roof_mat))
	visuals.append(_add_pitched_roof(root, "MainRoof", Vector3(8.0, 1.45, 4.6), Vector3(cx, 3.70, cz - 1.4), _green_roof_mat))
	visuals.append(_add_box(root, "MainRidge", Vector3(7.2, 0.22, 0.28), Vector3(cx, 4.48, cz - 1.4), _gold_trim_mat))

	# 院内 3 棵方块像素青松
	_add_pixel_pine(root, visuals, Vector3(cx - 3.6, 0.56, cz + 2.4), 1.05)
	_add_pixel_pine(root, visuals, Vector3(cx + 3.6, 0.56, cz + 2.2), 0.95)
	_add_pixel_pine(root, visuals, Vector3(cx + 4.0, 0.56, cz - 3.2), 1.15)

	_register_building(
		"wenhua_hall",
		"文华殿 · 贡院",
		"经筵科考院落 · 待扩建",
		root,
		visuals,
		Vector3(cx, 2.4, cz),
		Vector3(12.0, 5.2, 10.8)
	)


func _build_training_ground() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Landmark_TrainingGround"
	diorama_root.add_child(root)
	var visuals: Array[GeometryInstance3D] = []

	var cx: float = -16.5
	var cz: float = -1.5

	# 醒目黄土平地校场（无大屋顶，特征鲜明）
	visuals.append(_add_box(root, "YellowEarthYard", Vector3(11.8, 0.26, 10.8), Vector3(cx, 0.25, cz), _yellow_earth_mat))

	# 木质低矮围栏
	visuals.append(_add_box(root, "FenceWest", Vector3(0.28, 0.72, 10.6), Vector3(cx - 5.7, 0.72, cz), _dark_wood_mat))
	visuals.append(_add_box(root, "FenceSouth", Vector3(11.6, 0.72, 0.28), Vector3(cx, 0.72, cz + 5.2), _dark_wood_mat))
	visuals.append(_add_box(root, "FenceNorth", Vector3(11.6, 0.72, 0.28), Vector3(cx, 0.72, cz - 5.2), _dark_wood_mat))

	# 北侧点将台
	visuals.append(_add_box(root, "CommandStage", Vector3(5.2, 0.85, 2.4), Vector3(cx, 0.80, cz - 3.4), _marble_mat))
	visuals.append(_add_box(root, "WarDrum", Vector3(0.8, 0.75, 0.8), Vector3(cx - 1.6, 1.58, cz - 3.4), _flag_red_mat))

	# 4 面飘扬红旗
	var flag_coords: Array[Vector3] = [
		Vector3(cx - 4.6, 0.38, cz - 4.2),
		Vector3(cx + 4.6, 0.38, cz - 4.2),
		Vector3(cx - 4.6, 0.38, cz + 4.2),
		Vector3(cx + 4.6, 0.38, cz + 4.2),
	]
	for i: int in range(flag_coords.size()):
		var fpos: Vector3 = flag_coords[i]
		visuals.append(_add_cylinder(root, "FlagPole_%d" % i, 0.08, 3.2, Vector3(fpos.x, fpos.y + 1.6, fpos.z), _dark_wood_mat))
		visuals.append(_add_box(root, "FlagCloth_%d" % i, Vector3(1.15, 0.72, 0.10), Vector3(fpos.x + 0.58, fpos.y + 2.75, fpos.z), _flag_red_mat))

	# 2 座兵器架与刀枪白模
	for rx: float in [cx - 2.6, cx + 2.6]:
		visuals.append(_add_box(root, "WeaponRackFrame_%d" % int(rx), Vector3(2.2, 1.1, 0.36), Vector3(rx, 0.92, cz + 1.6), _dark_wood_mat))
		for sp: float in [-0.7, 0.0, 0.7]:
			visuals.append(_add_cylinder(root, "Spear_%d_%d" % [int(rx), int(sp * 10)], 0.05, 1.9, Vector3(rx + sp, 1.32, cz + 1.6), _iron_mat))

	_register_building(
		"training_ground",
		"演武校场",
		"禁军操演之地 · 待扩建",
		root,
		visuals,
		Vector3(cx, 1.9, cz),
		Vector3(12.4, 4.4, 11.4)
	)


func _build_imperial_study() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Landmark_ImperialStudy"
	diorama_root.add_child(root)
	var visuals: Array[GeometryInstance3D] = []

	var cz: float = -11.5
	visuals.append(_add_box(root, "StudyBase", Vector3(12.4, 0.65, 7.6), Vector3(0.0, 0.45, cz), _marble_mat))
	visuals.append(_add_box(root, "StudyMainHall", Vector3(7.2, 2.0, 3.8), Vector3(0.0, 1.78, cz - 0.8), _palace_wall_mat))
	visuals.append(_add_box(root, "StudyEave", Vector3(8.6, 0.35, 4.9), Vector3(0.0, 2.92, cz - 0.8), _gold_roof_mat))
	visuals.append(_add_pitched_roof(root, "StudyRoof", Vector3(7.9, 1.35, 4.2), Vector3(0.0, 3.76, cz - 0.8), _gold_roof_mat))
	visuals.append(_add_box(root, "StudyRidge", Vector3(7.0, 0.20, 0.28), Vector3(0.0, 4.48, cz - 0.8), _gold_trim_mat))

	# 东西小耳房
	for sx: float in [-4.8, 4.8]:
		visuals.append(_add_box(root, "SideStudy_%s" % ("L" if sx < 0.0 else "R"), Vector3(2.2, 1.4, 3.0), Vector3(sx, 1.48, cz + 1.0), _palace_wall_mat))
		visuals.append(_add_pitched_roof(root, "SideStudyRoof_%s" % ("L" if sx < 0.0 else "R"), Vector3(2.7, 0.85, 3.5), Vector3(sx, 2.58, cz + 1.0), _gray_roof_mat))

	# 两盏微缩暖色宫灯（柔和自发光点缀）
	var lantern_mat: StandardMaterial3D = StandardMaterial3D.new()
	lantern_mat.albedo_color = Color(1.0, 0.78, 0.40, 1.0)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color(1.0, 0.64, 0.24, 1.0)
	lantern_mat.emission_energy_multiplier = 1.6

	for lx: float in [-2.2, 2.2]:
		visuals.append(_add_cylinder(root, "LanternPost_%d" % int(lx), 0.06, 1.4, Vector3(lx, 1.48, cz + 2.5), _dark_wood_mat))
		visuals.append(_add_box(root, "LanternGlow_%d" % int(lx), Vector3(0.38, 0.46, 0.38), Vector3(lx, 2.22, cz + 2.5), lantern_mat))

	var warm_light: OmniLight3D = OmniLight3D.new()
	warm_light.name = "StudyWarmLight"
	warm_light.position = Vector3(0.0, 3.2, cz + 2.2)
	warm_light.light_color = Color(1.0, 0.80, 0.46, 1.0)
	warm_light.light_energy = 0.55
	warm_light.omni_range = 8.0
	warm_light.shadow_enabled = false
	root.add_child(warm_light)

	_register_building(
		"imperial_study",
		"御书房 · 养心殿",
		"批阅密折静思之所 · 待扩建",
		root,
		visuals,
		Vector3(0.0, 2.4, cz),
		Vector3(12.8, 5.2, 8.2)
	)


func _build_imperial_garden() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Landmark_ImperialGarden"
	diorama_root.add_child(root)
	var visuals: Array[GeometryInstance3D] = []

	var cz: float = -20.0
	# 大片翠绿草坪打破红黄单调
	visuals.append(_add_box(root, "GardenLawn", Vector3(34.0, 0.26, 7.8), Vector3(0.0, 0.26, cz), _grass_mat))

	# 浅蓝色水池与汉白玉池岸
	visuals.append(_add_box(root, "PondRim", Vector3(11.4, 0.32, 4.8), Vector3(-2.0, 0.32, cz), _marble_mat))
	visuals.append(_add_box(root, "PondWater", Vector3(10.6, 0.36, 4.0), Vector3(-2.0, 0.34, cz), _water_mat))

	# 跨池小石桥
	visuals.append(_add_box(root, "BridgeDeck", Vector3(1.8, 0.45, 4.6), Vector3(-2.0, 0.66, cz), _marble_mat))
	visuals.append(_add_box(root, "BridgeArch", Vector3(1.8, 0.28, 2.2), Vector3(-2.0, 0.96, cz), _marble_mat))

	# 池畔四角凉亭（万春亭）
	var px: float = 7.2
	visuals.append(_add_box(root, "PavilionBase", Vector3(3.4, 0.45, 3.4), Vector3(px, 0.56, cz), _marble_mat))
	for cx_off: float in [-1.1, 1.1]:
		for cz_off: float in [-1.1, 1.1]:
			visuals.append(_add_cylinder(root, "PavPillar_%d_%d" % [int(cx_off * 10), int(cz_off * 10)], 0.12, 1.75, Vector3(px + cx_off, 1.65, cz + cz_off), _palace_wall_mat))
	visuals.append(_add_box(root, "PavEave", Vector3(4.0, 0.32, 4.0), Vector3(px, 2.66, cz), _gold_roof_mat))
	visuals.append(_add_pitched_roof(root, "PavTop", Vector3(3.0, 1.25, 3.0), Vector3(px, 3.44, cz), _gold_roof_mat))
	visuals.append(_add_cylinder(root, "PavFinial", 0.14, 0.45, Vector3(px, 4.22, cz), _gold_trim_mat))

	# 10 棵层次错落的微缩绿树青松
	var tree_positions: Array[Vector3] = [
		Vector3(-14.5, 0.38, cz - 1.8),
		Vector3(-12.2, 0.38, cz + 1.6),
		Vector3(-9.6, 0.38, cz - 2.1),
		Vector3(-8.8, 0.38, cz + 2.0),
		Vector3(-5.0, 0.38, cz - 2.6),
		Vector3(2.8, 0.38, cz - 2.4),
		Vector3(4.2, 0.38, cz + 2.2),
		Vector3(10.8, 0.38, cz - 1.8),
		Vector3(12.6, 0.38, cz + 1.6),
		Vector3(15.0, 0.38, cz - 0.6),
	]
	for i: int in range(tree_positions.size()):
		var scale_factor: float = 0.85 + float(i % 4) * 0.15
		_add_pixel_pine(root, visuals, tree_positions[i], scale_factor)

	_register_building(
		"imperial_garden",
		"御花园",
		"皇家园林憩息之所 · 待扩建",
		root,
		visuals,
		Vector3(0.0, 2.2, cz),
		Vector3(34.0, 4.8, 8.2)
	)


func _build_wumen_gate() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Landmark_WumenGate"
	diorama_root.add_child(root)
	var visuals: Array[GeometryInstance3D] = []

	# 南侧护城河向东西两侧自然延展 + 石质驳岸（黛蓝碧玉水面反射清晨天光）
	_add_box(diorama_root, "SouthMoat", Vector3(236.0, 0.28, 4.8), Vector3(0.0, -0.02, 23.6), _water_mat)
	_add_box(diorama_root, "MoatNorthBank", Vector3(236.0, 0.32, 0.75), Vector3(0.0, 0.02, 21.05), _outer_plaza_mat)
	_add_box(diorama_root, "MoatSouthBank", Vector3(236.0, 0.32, 0.75), Vector3(0.0, 0.02, 26.15), _outer_plaza_mat)
	for side: float in [-1.0, 1.0]:
		_add_box(diorama_root, "SouthOuterWall_%s" % ("W" if side < 0.0 else "E"), Vector3(17.0, 2.2, 1.2), Vector3(side * 18.0, 1.1, 18.8), _palace_wall_mat)
		_add_box(diorama_root, "SouthOuterCap_%s" % ("W" if side < 0.0 else "E"), Vector3(17.4, 0.28, 1.5), Vector3(side * 18.0, 2.3, 18.8), _gold_roof_mat)

	# 凹字形午门墩台（主台 + 左右探出雁翅楼）
	visuals.append(_add_box(root, "WumenCenterBastion", Vector3(15.6, 2.8, 3.6), Vector3(0.0, 1.4, 18.8), _palace_wall_mat))
	visuals.append(_add_box(root, "WumenGateTunnel", Vector3(2.8, 1.9, 3.75), Vector3(0.0, 0.95, 18.8), _dark_wood_mat))

	# 午门正楼重檐顶
	visuals.append(_add_box(root, "WumenMainBody", Vector3(10.4, 1.75, 2.6), Vector3(0.0, 3.68, 18.8), _palace_wall_mat))
	visuals.append(_add_box(root, "WumenEave", Vector3(11.8, 0.34, 3.6), Vector3(0.0, 4.65, 18.8), _gold_roof_mat))
	visuals.append(_add_pitched_roof(root, "WumenRoof", Vector3(11.0, 1.35, 3.1), Vector3(0.0, 5.48, 18.8), _gold_roof_mat))

	# 左右前伸雁翅墩台与亭楼（构成典型凹字形）
	for sx: float in [-8.4, 8.4]:
		var side_tag: String = "L" if sx < 0.0 else "R"
		visuals.append(_add_box(root, "WingBastion_%s" % side_tag, Vector3(2.8, 2.6, 5.2), Vector3(sx, 1.3, 20.3), _palace_wall_mat))
		visuals.append(_add_box(root, "WingPavilion_%s" % side_tag, Vector3(2.2, 1.25, 2.2), Vector3(sx, 3.22, 22.0), _palace_wall_mat))
		visuals.append(_add_pitched_roof(root, "WingPavRoof_%s" % side_tag, Vector3(2.9, 0.95, 2.9), Vector3(sx, 4.30, 22.0), _gold_roof_mat))

	# 三座汉白玉金水桥横跨护城河
	for bx: float in [-4.0, 0.0, 4.0]:
		visuals.append(_add_box(root, "MoatBridge_%d" % int(bx), Vector3(1.9, 0.42, 4.8), Vector3(bx, 0.24, 23.6), _marble_mat))

	_register_building(
		"wumen_gate",
		"午门与护城河",
		"紫禁城正门 · 待扩建",
		root,
		visuals,
		Vector3(0.0, 3.0, 20.4),
		Vector3(21.6, 6.4, 9.2)
	)


func _build_patrolling_guards() -> void:
	var guards_root: Node3D = Node3D.new()
	guards_root.name = "PlazaGuards"
	diorama_root.add_child(guards_root)

	_guard_frame_set = PixelSpriteFactory.create_mini_guard_frame_set()
	var x_lanes: Array[float] = [-2.6, 2.6, -5.0, 5.0]
	var start_zs: Array[float] = [7.4, 13.4, 11.2, 8.6]
	var dirs: Array[float] = [1.0, -1.0, 1.0, -1.0]

	for i: int in range(x_lanes.size()):
		var sp: Sprite3D = Sprite3D.new()
		sp.name = "MiniGuard_%d" % (i + 1)
		sp.texture = _guard_frame_set.albedo_textures[0]
		sp.pixel_size = GUARD_PIXEL_SIZE
		sp.offset = Vector2(0.0, 10.0)
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.shaded = true
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.scale = Vector3(1.0, 1.25, 1.0)
		sp.position = Vector3(x_lanes[i], 0.16, start_zs[i])

		var guard_mat: StandardMaterial3D = HD2DCharacterBuilder.create_character_material(
			_guard_frame_set.albedo_textures[0],
			_guard_frame_set.normal_textures[0]
		)
		sp.material_override = guard_mat

		var shadow: MeshInstance3D = HD2DCharacterBuilder.create_contact_shadow(0.20, 0.13)
		shadow.position = Vector3(0.0, (0.165 - sp.position.y) / maxf(0.01, sp.scale.y), 0.0)
		sp.add_child(shadow)
		guards_root.add_child(sp)

		var gdata: GuardPatrolData = GuardPatrolData.new()
		gdata.sprite = sp
		gdata.material = guard_mat
		gdata.contact_shadow = shadow
		gdata.x_pos = x_lanes[i]
		gdata.z_min = 6.6
		gdata.z_max = 14.8
		gdata.direction = dirs[i]
		gdata.speed = GUARD_SPEED + float(i % 2) * 0.25
		gdata.phase = float(i) * 1.4
		gdata.frame_interval = 0.66 + float(i) * 0.07
		gdata.frame_timer = float(i) * 0.19
		gdata.frame_index = 0
		_guards.append(gdata)


func _add_pixel_pine(
	parent: Node3D,
	visuals: Array[GeometryInstance3D],
	base_pos: Vector3,
	tree_scale: float
) -> void:
	var trunk_h: float = 0.9 * tree_scale
	visuals.append(_add_cylinder(parent, "Trunk", 0.14 * tree_scale, trunk_h, Vector3(base_pos.x, base_pos.y + trunk_h * 0.5, base_pos.z), _dark_wood_mat))
	visuals.append(_add_box(parent, "CanopyLow", Vector3(1.55, 0.72, 1.55) * tree_scale, Vector3(base_pos.x, base_pos.y + trunk_h + 0.25 * tree_scale, base_pos.z), _tree_dark_mat))
	visuals.append(_add_box(parent, "CanopyMid", Vector3(1.15, 0.65, 1.15) * tree_scale, Vector3(base_pos.x, base_pos.y + trunk_h + 0.85 * tree_scale, base_pos.z), _tree_mid_mat))
	visuals.append(_add_box(parent, "CanopyTop", Vector3(0.68, 0.52, 0.68) * tree_scale, Vector3(base_pos.x, base_pos.y + trunk_h + 1.38 * tree_scale, base_pos.z), _tree_light_mat))


func _register_building(
	building_id: String,
	display_name: String,
	subtitle: String,
	root: Node3D,
	visuals: Array[GeometryInstance3D],
	hitbox_center: Vector3,
	hitbox_size: Vector3
) -> void:
	var entry: BuildingEntry = BuildingEntry.new()
	entry.id = building_id
	entry.display_name = display_name
	entry.subtitle = subtitle
	entry.visuals = visuals
	_buildings[building_id] = entry

	var area: Area3D = Area3D.new()
	area.name = "ClickArea_%s" % building_id
	area.input_ray_pickable = true
	area.monitoring = false
	area.monitorable = true
	area.collision_layer = 1
	area.collision_mask = 0

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = hitbox_size
	shape_node.shape = box
	shape_node.position = hitbox_center
	area.add_child(shape_node)

	area.mouse_entered.connect(_on_building_mouse_entered.bind(building_id))
	area.mouse_exited.connect(_on_building_mouse_exited.bind(building_id))
	area.input_event.connect(_on_building_input_event.bind(building_id))
	root.add_child(area)


func _on_building_mouse_entered(building_id: String) -> void:
	if not _is_active or not _interaction_enabled or not _buildings.has(building_id):
		return
	if _hovered_building_id == building_id:
		return

	_clear_hover_state()
	_hovered_building_id = building_id
	var entry: BuildingEntry = _buildings[building_id]
	for mesh: GeometryInstance3D in entry.visuals:
		if is_instance_valid(mesh):
			mesh.material_overlay = _hover_overlay_mat
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	building_hovered.emit(entry.id, entry.display_name, entry.subtitle)


func _on_building_mouse_exited(building_id: String) -> void:
	if _hovered_building_id == building_id:
		_clear_hover_state()


func _on_building_input_event(
	_camera: Node,
	event: InputEvent,
	_event_position: Vector3,
	_normal: Vector3,
	_shape_idx: int,
	building_id: String
) -> void:
	if not _is_active or not _interaction_enabled:
		return
	if event is InputEventMouseButton:
		var mouse_btn: InputEventMouseButton = event
		if mouse_btn.button_index == MOUSE_BUTTON_LEFT and mouse_btn.pressed:
			building_clicked.emit(building_id)


func _clear_hover_state() -> void:
	if not _hovered_building_id.is_empty() and _buildings.has(_hovered_building_id):
		var prev_entry: BuildingEntry = _buildings[_hovered_building_id]
		for mesh: GeometryInstance3D in prev_entry.visuals:
			if is_instance_valid(mesh):
				mesh.material_overlay = null
		_hovered_building_id = ""
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		building_unhovered.emit()


func _add_box(
	parent: Node3D,
	node_name: String,
	box_size: Vector3,
	pos: Vector3,
	mat: StandardMaterial3D
) -> CSGBox3D:
	var box: CSGBox3D = CSGBox3D.new()
	box.name = node_name
	box.size = box_size
	box.position = pos
	box.material = mat
	parent.add_child(box)
	return box


func _add_cylinder(
	parent: Node3D,
	node_name: String,
	radius_val: float,
	height_val: float,
	pos: Vector3,
	mat: StandardMaterial3D
) -> CSGCylinder3D:
	var cyl: CSGCylinder3D = CSGCylinder3D.new()
	cyl.name = node_name
	cyl.radius = radius_val
	cyl.height = height_val
	cyl.sides = 12
	cyl.position = pos
	cyl.material = mat
	parent.add_child(cyl)
	return cyl


func _add_pitched_roof(
	parent: Node3D,
	node_name: String,
	roof_size: Vector3,
	pos: Vector3,
	mat: StandardMaterial3D,
	ridge_along_z: bool = false
) -> CSGMesh3D:
	var roof_node: CSGMesh3D = CSGMesh3D.new()
	roof_node.name = node_name
	var prism: PrismMesh = PrismMesh.new()
	prism.left_to_right = 0.5
	if ridge_along_z:
		# 屋脊沿 Z 轴（用于南北向东西公署长廊）
		prism.size = Vector3(roof_size.x, roof_size.y, roof_size.z)
		roof_node.rotation = Vector3.ZERO
	else:
		# 屋脊沿 X 轴（用于坐北朝南的正殿）
		prism.size = Vector3(roof_size.z, roof_size.y, roof_size.x)
		roof_node.rotation = Vector3(0.0, PI * 0.5, 0.0)
	roof_node.mesh = prism
	roof_node.position = pos
	roof_node.material = mat
	parent.add_child(roof_node)
	return roof_node


func _create_textured_mat(
	tex: ImageTexture,
	uv_scale: Vector3,
	roughness_val: float,
	metallic_val: float
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = uv_scale
	mat.roughness = roughness_val
	mat.metallic = metallic_val
	return mat


func _create_plain_mat(
	col: Color,
	roughness_val: float,
	metallic_val: float
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness_val
	mat.metallic = metallic_val
	return mat


func _create_amber_roof_tile_texture() -> ImageTexture:
	return _build_ribbed_roof_texture(
		Color(0.753, 0.561, 0.200, 1.0),
		Color(0.702, 0.510, 0.157, 1.0),
		Color(0.592, 0.416, 0.118, 1.0),
		Color(0.490, 0.337, 0.094, 1.0)
	)


func _create_slate_roof_tile_texture() -> ImageTexture:
	return _build_ribbed_roof_texture(
		Color(0.353, 0.384, 0.431, 1.0),
		Color(0.302, 0.329, 0.369, 1.0),
		Color(0.247, 0.271, 0.306, 1.0),
		Color(0.204, 0.224, 0.255, 1.0)
	)


func _create_jade_roof_tile_texture() -> ImageTexture:
	return _build_ribbed_roof_texture(
		Color(0.294, 0.443, 0.384, 1.0),
		Color(0.247, 0.384, 0.329, 1.0),
		Color(0.196, 0.314, 0.267, 1.0),
		Color(0.161, 0.259, 0.220, 1.0)
	)


func _build_ribbed_roof_texture(
	col_highlight: Color,
	col_mid: Color,
	col_valley: Color,
	col_seam: Color
) -> ImageTexture:
	var img: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y: int in range(16):
		var is_lap_seam: bool = (y % 4 == 3)
		for x: int in range(16):
			var col: Color = col_mid
			var rib: int = x % 4
			if rib == 0:
				col = col_valley
			elif rib == 1:
				col = col_highlight
			if is_lap_seam:
				col = col.lerp(col_seam, 0.55)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _create_crimson_wall_texture() -> ImageTexture:
	var img: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	var base_col: Color = Color(0.431, 0.118, 0.118, 1.0)
	var light_col: Color = Color(0.467, 0.137, 0.133, 1.0)
	var dark_col: Color = Color(0.388, 0.102, 0.102, 1.0)
	var mortar_col: Color = Color(0.341, 0.086, 0.086, 1.0)
	for y: int in range(16):
		var row_idx: int = y >> 2
		var x_offset: int = 4 if (row_idx % 2 == 1) else 0
		for x: int in range(16):
			var is_h_mortar: bool = (y % 4 == 3)
			var is_v_mortar: bool = ((x + x_offset) % 8 == 7)
			if is_h_mortar or is_v_mortar:
				img.set_pixel(x, y, mortar_col)
			else:
				var brick_hash: int = (row_idx * 7 + ((x + x_offset) >> 3) * 13) % 5
				if brick_hash == 0:
					img.set_pixel(x, y, light_col)
				elif brick_hash == 3:
					img.set_pixel(x, y, dark_col)
				else:
					img.set_pixel(x, y, base_col)
	return ImageTexture.create_from_image(img)


func _create_plaza_stone_texture() -> ImageTexture:
	var img: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 47201

	# 4x4 块暖灰青石砖（#9E978B - #A8A195），极低对比砖缝 + 轻微石块色差
	var slab_offsets: Array[float] = []
	for _i: int in range(16):
		slab_offsets.append(rng.randf_range(-0.018, 0.018))

	var base_stone: Color = Color(0.639, 0.612, 0.565, 1.0)
	var grout_stone: Color = Color(0.580, 0.553, 0.510, 1.0)

	for y: int in range(32):
		var sy: int = y >> 3
		var is_h_seam: bool = (y % 8 == 7)
		for x: int in range(32):
			var sx: int = x >> 3
			var is_v_seam: bool = (x % 8 == 7)
			var slab_delta: float = slab_offsets[sy * 4 + sx]
			var micro_grain: float = rng.randf_range(-0.009, 0.009)
			if is_h_seam or is_v_seam:
				var g_col: Color = Color(
					clampf(grout_stone.r + micro_grain, 0.0, 1.0),
					clampf(grout_stone.g + micro_grain, 0.0, 1.0),
					clampf(grout_stone.b + micro_grain, 0.0, 1.0),
					1.0
				)
				img.set_pixel(x, y, g_col)
			else:
				var shift: float = slab_delta + micro_grain
				var s_col: Color = Color(
					clampf(base_stone.r + shift, 0.58, 0.68),
					clampf(base_stone.g + shift, 0.55, 0.65),
					clampf(base_stone.b + shift, 0.51, 0.60),
					1.0
				)
				img.set_pixel(x, y, s_col)
	return ImageTexture.create_from_image(img)


func _create_outer_slate_texture() -> ImageTexture:
	var img: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 88419

	var slab_offsets: Array[float] = []
	for _i: int in range(16):
		slab_offsets.append(rng.randf_range(-0.022, 0.022))

	var base_col: Color = Color(0.243, 0.263, 0.286, 1.0)
	var seam_col: Color = Color(0.204, 0.220, 0.243, 1.0)

	for y: int in range(32):
		var sy: int = y >> 3
		var is_h_seam: bool = (y % 8 == 7)
		for x: int in range(32):
			var sx: int = x >> 3
			var is_v_seam: bool = (x % 8 == 7)
			var grain: float = rng.randf_range(-0.012, 0.012)
			if is_h_seam or is_v_seam:
				img.set_pixel(x, y, Color(
					clampf(seam_col.r + grain, 0.0, 1.0),
					clampf(seam_col.g + grain, 0.0, 1.0),
					clampf(seam_col.b + grain, 0.0, 1.0),
					1.0
				))
			else:
				var shift: float = slab_offsets[sy * 4 + sx] + grain
				img.set_pixel(x, y, Color(
					clampf(base_col.r + shift, 0.18, 0.30),
					clampf(base_col.g + shift, 0.20, 0.32),
					clampf(base_col.b + shift, 0.22, 0.35),
					1.0
				))
	return ImageTexture.create_from_image(img)
