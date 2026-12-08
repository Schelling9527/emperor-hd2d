class_name ThroneHallBuilder
extends RefCounted

## 金銮殿 HD-2D 清晨早朝箱庭构建器：殿墙横梁、盘龙柱、屏风、龙椅御案、
## 汉白玉栏杆、御道地毯、三足香炉青烟、仪仗掌扇立幡、宫灯、百官与像素石砖地面。


class LanternFlickerData extends RefCounted:
	var light: OmniLight3D
	var glow_material: StandardMaterial3D
	var base_energy: float = 0.50
	var base_emission_energy: float = 1.65
	var phase: float = 0.0
	var speed: float = 2.6
	var amplitude: float = 0.08


class CharacterIdleData extends RefCounted:
	var sprite: Sprite3D
	var base_scale: Vector3 = Vector3.ONE
	var phase: float = 0.0
	var speed: float = 1.9
	var scale_y_amplitude: float = 0.020
	var scale_x_amplitude: float = 0.007


class BuildResult extends RefCounted:
	var lanterns: Array[LanternFlickerData] = []
	var civil_officials: Array[CourtOfficial] = []
	var military_officials: Array[CourtOfficial] = []
	var dust_particles: GPUParticles3D


static func build_diorama(
	throne_hall_root: Node3D,
	officials_parent: Node3D
) -> BuildResult:
	var result: BuildResult = BuildResult.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()

	var stone_mat: StandardMaterial3D = _create_material(
		Color(0.29, 0.28, 0.28, 1.0), 0.88, 0.02
	)
	var stone_cap_mat: StandardMaterial3D = _create_material(
		Color(0.36, 0.34, 0.33, 1.0), 0.86, 0.02
	)
	var pillar_red_mat: StandardMaterial3D = _create_material(
		Color(0.541, 0.141, 0.141, 1.0), 0.68, 0.02
	)
	var dark_gold_mat: StandardMaterial3D = _create_material(
		Color(0.549, 0.427, 0.196, 1.0), 0.54, 0.42
	)
	var dark_wood_mat: StandardMaterial3D = _create_material(
		Color(0.22, 0.11, 0.08, 1.0), 0.76, 0.02
	)
	var redwood_wall_mat: StandardMaterial3D = _create_material(
		Color(0.30, 0.12, 0.10, 1.0), 0.82, 0.02
	)
	# 金銮殿室内红墙接入 128x128 故宫红墙像素贴图与轻度法线，压暗整体明度避免抢人物视觉焦点
	if HD2DCharacterBuilder.apply_external_surface_textures(
		redwood_wall_mat,
		"res://assets/textures/wall_crimson_palace.png",
		"res://assets/textures/wall_crimson_palace_normal.png",
		0.42
	):
		redwood_wall_mat.albedo_color = Color(0.56, 0.46, 0.44, 1.0)
		redwood_wall_mat.uv1_triplanar = true
		redwood_wall_mat.uv1_world_triplanar = true
		redwood_wall_mat.uv1_scale = Vector3(0.22, 0.22, 0.22)
		redwood_wall_mat.roughness = 0.88
	var blue_brick_mat: StandardMaterial3D = _create_material(
		Color(0.25, 0.27, 0.30, 1.0), 0.90, 0.01
	)
	var crimson_tassel_mat: StandardMaterial3D = _create_material(
		Color(0.541, 0.141, 0.141, 1.0), 0.86, 0.01
	)
	var imperial_yellow_mat: StandardMaterial3D = _create_material(
		Color(0.690, 0.545, 0.251, 1.0), 0.86, 0.04
	)
	var marble_mat: StandardMaterial3D = _create_material(
		Color(0.710, 0.678, 0.627, 1.0), 0.88, 0.0
	)
	var marble_cap_mat: StandardMaterial3D = _create_material(
		Color(0.660, 0.627, 0.576, 1.0), 0.86, 0.0
	)
	var carpet_red_mat: StandardMaterial3D = _create_material(
		Color(0.478, 0.122, 0.122, 1.0), 0.95, 0.0
	)
	var bronze_mat: StandardMaterial3D = _create_material(
		Color(0.34, 0.27, 0.17, 1.0), 0.58, 0.52
	)
	var jade_mat: StandardMaterial3D = _create_material(
		Color(0.48, 0.64, 0.56, 1.0), 0.48, 0.06
	)

	_apply_stone_tile_floor(throne_hall_root)
	_build_hall_architecture(
		throne_hall_root,
		blue_brick_mat,
		redwood_wall_mat,
		dark_wood_mat,
		dark_gold_mat,
		stone_cap_mat
	)
	_build_pillars(
		throne_hall_root,
		stone_mat,
		stone_cap_mat,
		pillar_red_mat,
		dark_gold_mat
	)
	_build_imperial_screen(
		throne_hall_root,
		dark_wood_mat,
		dark_gold_mat
	)
	_build_imperial_core_furnishings(
		throne_hall_root,
		dark_wood_mat,
		dark_gold_mat,
		pillar_red_mat,
		imperial_yellow_mat,
		jade_mat
	)
	_build_central_ceremonial_axis(
		throne_hall_root,
		marble_mat,
		marble_cap_mat,
		carpet_red_mat,
		dark_gold_mat
	)
	_build_censers_and_regalia(
		throne_hall_root,
		stone_mat,
		bronze_mat,
		dark_gold_mat,
		pillar_red_mat,
		crimson_tassel_mat,
		jade_mat
	)
	result.lanterns = _build_palace_lanterns(
		throne_hall_root,
		dark_wood_mat,
		dark_gold_mat,
		crimson_tassel_mat,
		rng
	)
	_build_throne_spotlight(throne_hall_root)
	_build_officials(officials_parent, rng, result)
	result.dust_particles = _build_golden_dust_particles(throne_hall_root)

	return result


static func _apply_stone_tile_floor(throne_hall_root: Node3D) -> void:
	var floor_node: CSGBox3D = throne_hall_root.get_node_or_null("HallFloor") as CSGBox3D
	if floor_node == null:
		return

	var tile_mat: StandardMaterial3D = StandardMaterial3D.new()
	tile_mat.albedo_texture = PixelSpriteFactory.create_stone_brick_floor_texture()
	tile_mat.albedo_color = Color(0.84, 0.81, 0.77, 1.0)
	tile_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	tile_mat.uv1_triplanar = true
	tile_mat.uv1_world_triplanar = true
	tile_mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	tile_mat.roughness = 0.90
	tile_mat.metallic = 0.0
	floor_node.material = tile_mat


static func _build_hall_architecture(
	parent: Node3D,
	blue_brick_mat: StandardMaterial3D,
	redwood_wall_mat: StandardMaterial3D,
	dark_wood_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D,
	stone_ledge_mat: StandardMaterial3D
) -> void:
	var arch_root: Node3D = Node3D.new()
	arch_root.name = "HallArchitecture"
	parent.add_child(arch_root)

	# 后墙下段：暗青砖墙裙
	var lower_wall: CSGBox3D = CSGBox3D.new()
	lower_wall.name = "LowerBlueBrickWall"
	lower_wall.size = Vector3(28.0, 2.5, 0.45)
	lower_wall.position = Vector3(0.0, 1.25, -9.45)
	lower_wall.material = blue_brick_mat
	arch_root.add_child(lower_wall)

	var dado_ledge: CSGBox3D = CSGBox3D.new()
	dado_ledge.name = "WallDadoLedge"
	dado_ledge.size = Vector3(28.0, 0.22, 0.56)
	dado_ledge.position = Vector3(0.0, 2.55, -9.42)
	dado_ledge.material = stone_ledge_mat
	arch_root.add_child(dado_ledge)

	# 后墙上段：加高深红木宫墙，彻底封住低俯角顶部视野
	var upper_wall: CSGBox3D = CSGBox3D.new()
	upper_wall.name = "UpperRedwoodWall"
	upper_wall.size = Vector3(30.0, 10.6, 0.45)
	upper_wall.position = Vector3(0.0, 7.90, -9.45)
	upper_wall.material = redwood_wall_mat
	arch_root.add_child(upper_wall)

	# 后墙装饰性立柱与横梁（加高延展，增强古建纵深与层次）
	var beam_heights: Array[float] = [4.65, 6.20, 7.75, 9.30]
	for i: int in range(beam_heights.size()):
		var y_beam: float = beam_heights[i]
		var beam: CSGBox3D = CSGBox3D.new()
		beam.name = "BackHorizontalBeam_%d" % (i + 1)
		beam.size = Vector3(30.0, 0.34, 0.62)
		beam.position = Vector3(0.0, y_beam, -9.32)
		beam.material = dark_wood_mat
		arch_root.add_child(beam)

		var gold_line: CSGBox3D = CSGBox3D.new()
		gold_line.name = "BackBeamGoldTrim_%d" % (i + 1)
		gold_line.size = Vector3(30.0, 0.07, 0.66)
		gold_line.position = Vector3(0.0, y_beam - 0.14, -9.30)
		gold_line.material = dark_gold_mat
		arch_root.add_child(gold_line)

	var pilaster_xs: Array[float] = [-10.2, -6.8, -3.4, 3.4, 6.8, 10.2]
	for i: int in range(pilaster_xs.size()):
		var pilaster: CSGBox3D = CSGBox3D.new()
		pilaster.name = "WallPilaster_%d" % (i + 1)
		pilaster.size = Vector3(0.42, 10.6, 0.56)
		pilaster.position = Vector3(pilaster_xs[i], 7.85, -9.34)
		pilaster.material = dark_wood_mat
		arch_root.add_child(pilaster)

	# 殿顶大梁与封闭藻井顶板（低视角下彻底消除顶部纯黑虚空）
	var ceiling_deck: CSGBox3D = CSGBox3D.new()
	ceiling_deck.name = "HallCeilingDeck"
	ceiling_deck.size = Vector3(26.0, 0.40, 22.0)
	ceiling_deck.position = Vector3(0.0, 8.35, -1.5)
	ceiling_deck.material = dark_wood_mat
	arch_root.add_child(ceiling_deck)

	var overhead_zs: Array[float] = [-6.6, -3.0, 0.6]
	for i: int in range(overhead_zs.size()):
		var cross_beam: CSGBox3D = CSGBox3D.new()
		cross_beam.name = "OverheadCrossBeam_%d" % (i + 1)
		cross_beam.size = Vector3(16.0, 0.48, 0.48)
		cross_beam.position = Vector3(0.0, 6.85, overhead_zs[i])
		cross_beam.material = dark_wood_mat
		arch_root.add_child(cross_beam)

		var beam_gold: CSGBox3D = CSGBox3D.new()
		beam_gold.name = "OverheadBeamTrim_%d" % (i + 1)
		beam_gold.size = Vector3(16.0, 0.08, 0.52)
		beam_gold.position = Vector3(0.0, 6.62, overhead_zs[i])
		beam_gold.material = dark_gold_mat
		arch_root.add_child(beam_gold)

	# 屏幕顶部前景雕花横梁与深红金边宫廷垂幔（封顶边框，营造画框纵深感）
	var front_cornice: CSGBox3D = CSGBox3D.new()
	front_cornice.name = "ForegroundTopBeam"
	front_cornice.size = Vector3(19.0, 0.58, 0.56)
	front_cornice.position = Vector3(0.0, 6.32, 3.80)
	front_cornice.material = dark_wood_mat
	arch_root.add_child(front_cornice)

	var valance_cloth: CSGBox3D = CSGBox3D.new()
	valance_cloth.name = "ForegroundImperialValance"
	valance_cloth.size = Vector3(18.6, 0.34, 0.16)
	valance_cloth.position = Vector3(0.0, 5.90, 3.92)
	valance_cloth.material = redwood_wall_mat
	arch_root.add_child(valance_cloth)

	var valance_trim: CSGBox3D = CSGBox3D.new()
	valance_trim.name = "ForegroundValanceGoldTrim"
	valance_trim.size = Vector3(18.6, 0.07, 0.20)
	valance_trim.position = Vector3(0.0, 5.73, 3.94)
	valance_trim.material = dark_gold_mat
	arch_root.add_child(valance_trim)

	# 左右两侧加高宫殿远墙，防止低俯角长焦两侧露黑
	var side_xs: Array[float] = [-11.6, 11.6]
	for i: int in range(side_xs.size()):
		var side_x: float = side_xs[i]
		var side_lower: CSGBox3D = CSGBox3D.new()
		side_lower.name = "SideBrickWall_%d" % (i + 1)
		side_lower.size = Vector3(0.45, 2.5, 24.0)
		side_lower.position = Vector3(side_x, 1.25, 0.5)
		side_lower.material = blue_brick_mat
		arch_root.add_child(side_lower)

		var side_upper: CSGBox3D = CSGBox3D.new()
		side_upper.name = "SideRedwoodWall_%d" % (i + 1)
		side_upper.size = Vector3(0.45, 10.6, 24.0)
		side_upper.position = Vector3(side_x, 7.80, 0.5)
		side_upper.material = redwood_wall_mat
		arch_root.add_child(side_upper)


static func _build_pillars(
	parent: Node3D,
	stone_mat: StandardMaterial3D,
	stone_cap_mat: StandardMaterial3D,
	pillar_red_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D
) -> void:
	var pillars_root: Node3D = Node3D.new()
	pillars_root.name = "DragonPillars"
	parent.add_child(pillars_root)

	var z_positions: Array[float] = [-6.6, -3.0, 0.6, 4.2]
	var x_sides: Array[float] = [-6.8, 6.8]

	var index: int = 0
	for z_pos: float in z_positions:
		for x_pos: float in x_sides:
			index += 1
			var pillar: Node3D = Node3D.new()
			pillar.name = "DragonPillar_%d" % index
			pillar.position = Vector3(x_pos, 0.0, z_pos)
			pillars_root.add_child(pillar)

			var plinth: CSGBox3D = CSGBox3D.new()
			plinth.name = "StonePlinth"
			plinth.size = Vector3(1.04, 0.46, 1.04)
			plinth.position = Vector3(0.0, 0.23, 0.0)
			plinth.material = stone_mat
			pillar.add_child(plinth)

			var plinth_cap: CSGBox3D = CSGBox3D.new()
			plinth_cap.name = "StonePlinthCap"
			plinth_cap.size = Vector3(0.86, 0.14, 0.86)
			plinth_cap.position = Vector3(0.0, 0.53, 0.0)
			plinth_cap.material = stone_cap_mat
			pillar.add_child(plinth_cap)

			var shaft: CSGCylinder3D = CSGCylinder3D.new()
			shaft.name = "PillarShaft"
			shaft.radius = 0.34
			shaft.height = 8.2
			shaft.sides = 20
			shaft.position = Vector3(0.0, 4.70, 0.0)
			shaft.material = pillar_red_mat
			pillar.add_child(shaft)

			var lower_ring: CSGCylinder3D = CSGCylinder3D.new()
			lower_ring.name = "LowerGoldRing"
			lower_ring.radius = 0.385
			lower_ring.height = 0.22
			lower_ring.sides = 20
			lower_ring.position = Vector3(0.0, 0.82, 0.0)
			lower_ring.material = dark_gold_mat
			pillar.add_child(lower_ring)

			var upper_ring: CSGCylinder3D = CSGCylinder3D.new()
			upper_ring.name = "UpperGoldRing"
			upper_ring.radius = 0.385
			upper_ring.height = 0.24
			upper_ring.sides = 20
			upper_ring.position = Vector3(0.0, 5.45, 0.0)
			upper_ring.material = dark_gold_mat
			pillar.add_child(upper_ring)


static func _build_imperial_screen(
	parent: Node3D,
	dark_wood_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D
) -> void:
	var screen_root: Node3D = Node3D.new()
	screen_root.name = "ImperialScreen"
	parent.add_child(screen_root)

	# 屏风木质底座（位于第三层高台 y = 1.2 上）
	var screen_base: CSGBox3D = CSGBox3D.new()
	screen_base.name = "ScreenBase"
	screen_base.size = Vector3(6.8, 0.16, 1.1)
	screen_base.position = Vector3(0.0, 1.28, -7.05)
	screen_base.material = dark_wood_mat
	screen_root.add_child(screen_base)

	# 五扇折屏加高，低俯角下完整承托龙椅与顶部庄严背景
	_add_screen_panel(
		screen_root, "CenterPanel",
		Vector3(0.0, 1.36, -7.28), 0.0,
		2.5, 3.65, true,
		dark_wood_mat, dark_gold_mat
	)
	_add_screen_panel(
		screen_root, "LeftInnerPanel",
		Vector3(-1.98, 1.36, -7.04), deg_to_rad(16.0),
		1.60, 3.20, false,
		dark_wood_mat, dark_gold_mat
	)
	_add_screen_panel(
		screen_root, "RightInnerPanel",
		Vector3(1.98, 1.36, -7.04), deg_to_rad(-16.0),
		1.60, 3.20, false,
		dark_wood_mat, dark_gold_mat
	)
	_add_screen_panel(
		screen_root, "LeftOuterPanel",
		Vector3(-3.26, 1.36, -6.50), deg_to_rad(32.0),
		1.30, 2.75, false,
		dark_wood_mat, dark_gold_mat
	)
	_add_screen_panel(
		screen_root, "RightOuterPanel",
		Vector3(3.26, 1.36, -6.50), deg_to_rad(-32.0),
		1.30, 2.75, false,
		dark_wood_mat, dark_gold_mat
	)


static func _add_screen_panel(
	parent: Node3D,
	panel_name: String,
	base_pos: Vector3,
	yaw_rad: float,
	width: float,
	height: float,
	has_medallion: bool,
	wood_mat: StandardMaterial3D,
	gold_mat: StandardMaterial3D
) -> void:
	var panel_node: Node3D = Node3D.new()
	panel_node.name = panel_name
	panel_node.position = Vector3(base_pos.x, base_pos.y + height * 0.5, base_pos.z)
	panel_node.rotation = Vector3(0.0, yaw_rad, 0.0)
	parent.add_child(panel_node)

	var board: CSGBox3D = CSGBox3D.new()
	board.name = "WoodBoard"
	board.size = Vector3(width, height, 0.12)
	board.material = wood_mat
	panel_node.add_child(board)

	var trim_thickness: float = 0.09
	var trim_depth: float = 0.16

	var top_trim: CSGBox3D = CSGBox3D.new()
	top_trim.name = "TopGoldTrim"
	top_trim.size = Vector3(width + trim_thickness, trim_thickness, trim_depth)
	top_trim.position = Vector3(0.0, height * 0.5, 0.0)
	top_trim.material = gold_mat
	panel_node.add_child(top_trim)

	var bottom_trim: CSGBox3D = CSGBox3D.new()
	bottom_trim.name = "BottomGoldTrim"
	bottom_trim.size = Vector3(width + trim_thickness, trim_thickness, trim_depth)
	bottom_trim.position = Vector3(0.0, -height * 0.5, 0.0)
	bottom_trim.material = gold_mat
	panel_node.add_child(bottom_trim)

	var left_trim: CSGBox3D = CSGBox3D.new()
	left_trim.name = "LeftGoldTrim"
	left_trim.size = Vector3(trim_thickness, height, trim_depth)
	left_trim.position = Vector3(-width * 0.5, 0.0, 0.0)
	left_trim.material = gold_mat
	panel_node.add_child(left_trim)

	var right_trim: CSGBox3D = CSGBox3D.new()
	right_trim.name = "RightGoldTrim"
	right_trim.size = Vector3(trim_thickness, height, trim_depth)
	right_trim.position = Vector3(width * 0.5, 0.0, 0.0)
	right_trim.material = gold_mat
	panel_node.add_child(right_trim)

	if has_medallion:
		var inner_frame: CSGBox3D = CSGBox3D.new()
		inner_frame.name = "GoldEmblemFrame"
		inner_frame.size = Vector3(width * 0.52, height * 0.42, 0.145)
		inner_frame.position = Vector3(0.0, height * 0.08, 0.0)
		inner_frame.material = gold_mat
		panel_node.add_child(inner_frame)

		var inner_core: CSGBox3D = CSGBox3D.new()
		inner_core.name = "GoldEmblemCore"
		inner_core.size = Vector3(width * 0.42, height * 0.34, 0.155)
		inner_core.position = Vector3(0.0, height * 0.08, 0.0)
		inner_core.material = wood_mat
		panel_node.add_child(inner_core)


static func _build_imperial_core_furnishings(
	parent: Node3D,
	dark_wood_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D,
	crimson_mat: StandardMaterial3D,
	imperial_yellow_mat: StandardMaterial3D,
	jade_mat: StandardMaterial3D
) -> void:
	var core_root: Node3D = Node3D.new()
	core_root.name = "ImperialCoreFurnishings"
	parent.add_child(core_root)

	# 1. 龙椅须弥垫座 + 暗金雕花龙椅（垫高至 y = 1.38，确保 20° 低俯角下皇帝上半身与面部完全高出御案）
	var throne_plinth: CSGBox3D = CSGBox3D.new()
	throne_plinth.name = "DragonThronePlinth"
	throne_plinth.size = Vector3(2.45, 0.18, 1.85)
	throne_plinth.position = Vector3(0.0, 1.30, -5.65)
	throne_plinth.material = dark_wood_mat
	core_root.add_child(throne_plinth)

	var throne_plinth_trim: CSGBox3D = CSGBox3D.new()
	throne_plinth_trim.name = "DragonThronePlinthTrim"
	throne_plinth_trim.size = Vector3(2.50, 0.05, 1.90)
	throne_plinth_trim.position = Vector3(0.0, 1.38, -5.65)
	throne_plinth_trim.material = dark_gold_mat
	core_root.add_child(throne_plinth_trim)

	var throne: Node3D = Node3D.new()
	throne.name = "DragonThrone"
	throne.position = Vector3(0.0, 1.38, -5.95)
	core_root.add_child(throne)

	var throne_base: CSGBox3D = CSGBox3D.new()
	throne_base.name = "ThroneSeatBase"
	throne_base.size = Vector3(1.88, 0.42, 1.12)
	throne_base.position = Vector3(0.0, 0.21, 0.0)
	throne_base.material = dark_gold_mat
	throne.add_child(throne_base)

	var throne_recess: CSGBox3D = CSGBox3D.new()
	throne_recess.name = "ThroneBaseInset"
	throne_recess.size = Vector3(1.62, 0.24, 1.16)
	throne_recess.position = Vector3(0.0, 0.21, 0.0)
	throne_recess.material = dark_wood_mat
	throne.add_child(throne_recess)

	var throne_cushion: CSGBox3D = CSGBox3D.new()
	throne_cushion.name = "ThroneCushion"
	throne_cushion.size = Vector3(1.52, 0.12, 0.90)
	throne_cushion.position = Vector3(0.0, 0.48, 0.04)
	throne_cushion.material = imperial_yellow_mat
	throne.add_child(throne_cushion)

	var backrest_frame: CSGBox3D = CSGBox3D.new()
	backrest_frame.name = "ThroneBackrestFrame"
	backrest_frame.size = Vector3(1.88, 1.95, 0.16)
	backrest_frame.position = Vector3(0.0, 1.38, -0.48)
	backrest_frame.material = dark_gold_mat
	throne.add_child(backrest_frame)

	var backrest_panel: CSGBox3D = CSGBox3D.new()
	backrest_panel.name = "ThroneBackrestPanel"
	backrest_panel.size = Vector3(1.54, 1.62, 0.19)
	backrest_panel.position = Vector3(0.0, 1.38, -0.47)
	backrest_panel.material = crimson_mat
	throne.add_child(backrest_panel)

	var crest_lower: CSGBox3D = CSGBox3D.new()
	crest_lower.name = "DragonCrestLower"
	crest_lower.size = Vector3(1.26, 0.22, 0.20)
	crest_lower.position = Vector3(0.0, 2.45, -0.48)
	crest_lower.material = dark_gold_mat
	throne.add_child(crest_lower)

	var crest_peak: CSGBox3D = CSGBox3D.new()
	crest_peak.name = "DragonCrestPeak"
	crest_peak.size = Vector3(0.64, 0.24, 0.22)
	crest_peak.position = Vector3(0.0, 2.66, -0.48)
	crest_peak.material = dark_gold_mat
	throne.add_child(crest_peak)

	var arm_xs: PackedFloat32Array = PackedFloat32Array([-0.86, 0.86])
	for i: int in range(arm_xs.size()):
		var arm_x: float = arm_xs[i]
		var arm_post: CSGBox3D = CSGBox3D.new()
		arm_post.name = "ThroneArmrest_%d" % (i + 1)
		arm_post.size = Vector3(0.18, 0.68, 0.96)
		arm_post.position = Vector3(arm_x, 0.76, -0.02)
		arm_post.material = dark_gold_mat
		throne.add_child(arm_post)

		var arm_inlay: CSGBox3D = CSGBox3D.new()
		arm_inlay.name = "ThroneArmInlay_%d" % (i + 1)
		arm_inlay.size = Vector3(0.21, 0.42, 0.70)
		arm_inlay.position = Vector3(arm_x, 0.74, 0.0)
		arm_inlay.material = crimson_mat
		throne.add_child(arm_inlay)

	# 2. 明黄桌布御案（低俯角补偿：适度调低至 0.54m 并微前移至 z = -4.22，绝不遮挡皇帝胸口与面部）
	var desk: Node3D = Node3D.new()
	desk.name = "ImperialDesk"
	desk.position = Vector3(0.0, 1.2, -4.22)
	core_root.add_child(desk)

	var desk_body: CSGBox3D = CSGBox3D.new()
	desk_body.name = "DeskWoodBody"
	desk_body.size = Vector3(1.76, 0.50, 0.54)
	desk_body.position = Vector3(0.0, 0.25, 0.0)
	desk_body.material = dark_wood_mat
	desk.add_child(desk_body)

	var cloth_top: CSGBox3D = CSGBox3D.new()
	cloth_top.name = "YellowTableclothTop"
	cloth_top.size = Vector3(1.86, 0.07, 0.62)
	cloth_top.position = Vector3(0.0, 0.525, 0.0)
	cloth_top.material = imperial_yellow_mat
	desk.add_child(cloth_top)

	var cloth_front_drape: CSGBox3D = CSGBox3D.new()
	cloth_front_drape.name = "YellowTableclothDrape"
	cloth_front_drape.size = Vector3(1.84, 0.44, 0.05)
	cloth_front_drape.position = Vector3(0.0, 0.30, 0.30)
	cloth_front_drape.material = imperial_yellow_mat
	desk.add_child(cloth_front_drape)

	var cloth_gold_hem: CSGBox3D = CSGBox3D.new()
	cloth_gold_hem.name = "TableclothGoldHem"
	cloth_gold_hem.size = Vector3(1.86, 0.07, 0.07)
	cloth_gold_hem.position = Vector3(0.0, 0.09, 0.30)
	cloth_gold_hem.material = dark_gold_mat
	desk.add_child(cloth_gold_hem)

	var cloth_center_stripe: CSGBox3D = CSGBox3D.new()
	cloth_center_stripe.name = "TableclothCenterEmblem"
	cloth_center_stripe.size = Vector3(0.44, 0.30, 0.065)
	cloth_center_stripe.position = Vector3(0.0, 0.31, 0.305)
	cloth_center_stripe.material = crimson_mat
	desk.add_child(cloth_center_stripe)

	# 御案缩微奏折堆（左侧两叠 + 中央摊开御批奏折）
	var memorial_paper_mat: StandardMaterial3D = _create_material(
		Color(0.95, 0.90, 0.76, 1.0), 0.78, 0.0
	)
	var memorial_cover_mat: StandardMaterial3D = _create_material(
		Color(0.76, 0.20, 0.16, 1.0), 0.70, 0.02
	)
	_add_memorial_fold(desk, "MemorialFold_1", Vector3(-0.58, 0.58, 0.02), 0.08, memorial_cover_mat)
	_add_memorial_fold(desk, "MemorialFold_2", Vector3(-0.57, 0.62, 0.01), -0.06, imperial_yellow_mat)
	_add_memorial_fold(desk, "MemorialFold_3", Vector3(-0.59, 0.66, 0.02), 0.12, memorial_cover_mat)
	_add_memorial_fold(desk, "MemorialFold_4", Vector3(-0.28, 0.58, -0.08), -0.14, memorial_cover_mat)
	_add_memorial_fold(desk, "MemorialFold_5", Vector3(-0.27, 0.62, -0.07), 0.05, imperial_yellow_mat)

	var open_memorial: CSGBox3D = CSGBox3D.new()
	open_memorial.name = "OpenMemorialScroll"
	open_memorial.size = Vector3(0.36, 0.022, 0.22)
	open_memorial.position = Vector3(0.04, 0.572, 0.04)
	open_memorial.material = memorial_paper_mat
	desk.add_child(open_memorial)

	# 传国玉玺（案头右侧：红锦玺垫 + 青白玉玺座 + 金龙纽）
	var seal_pad: CSGBox3D = CSGBox3D.new()
	seal_pad.name = "JadeSealPad"
	seal_pad.size = Vector3(0.22, 0.025, 0.22)
	seal_pad.position = Vector3(0.56, 0.573, 0.02)
	seal_pad.material = crimson_mat
	desk.add_child(seal_pad)

	var seal_base: CSGBox3D = CSGBox3D.new()
	seal_base.name = "JadeSealBase"
	seal_base.size = Vector3(0.15, 0.09, 0.15)
	seal_base.position = Vector3(0.56, 0.630, 0.02)
	seal_base.material = jade_mat
	desk.add_child(seal_base)

	var seal_knob: CSGBox3D = CSGBox3D.new()
	seal_knob.name = "JadeSealDragonKnob"
	seal_knob.size = Vector3(0.085, 0.085, 0.085)
	seal_knob.position = Vector3(0.56, 0.715, 0.02)
	seal_knob.material = dark_gold_mat
	desk.add_child(seal_knob)


static func _add_memorial_fold(
	parent: Node3D,
	fold_name: String,
	pos: Vector3,
	yaw: float,
	mat: StandardMaterial3D
) -> void:
	var memorial: CSGBox3D = CSGBox3D.new()
	memorial.name = fold_name
	memorial.size = Vector3(0.24, 0.042, 0.16)
	memorial.position = pos
	memorial.rotation = Vector3(0.0, yaw, 0.0)
	memorial.material = mat
	parent.add_child(memorial)


static func _build_central_ceremonial_axis(
	parent: Node3D,
	marble_mat: StandardMaterial3D,
	marble_cap_mat: StandardMaterial3D,
	carpet_red_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D
) -> void:
	var axis_root: Node3D = Node3D.new()
	axis_root.name = "CentralCeremonialAxis"
	parent.add_child(axis_root)

	# 1. 三层御阶汉白玉栏杆与望柱（中央留出御道地毯通道 x ∈ [-1.75, 1.75]）
	var balustrades_root: Node3D = Node3D.new()
	balustrades_root.name = "MarbleBalustrades"
	axis_root.add_child(balustrades_root)

	# 第一层前缘（y = 0.4, z = -0.10）
	_add_balustrade_segment(
		balustrades_root, "Step1LeftRail",
		Vector3(-5.85, 0.4, -0.10), Vector3(-1.75, 0.4, -0.10),
		3, marble_mat, marble_cap_mat
	)
	_add_balustrade_segment(
		balustrades_root, "Step1RightRail",
		Vector3(1.75, 0.4, -0.10), Vector3(5.85, 0.4, -0.10),
		3, marble_mat, marble_cap_mat
	)
	# 第一层左右侧缘回栏
	_add_balustrade_segment(
		balustrades_root, "Step1LeftSideRail",
		Vector3(-5.85, 0.4, -0.10), Vector3(-5.85, 0.4, -7.80),
		4, marble_mat, marble_cap_mat
	)
	_add_balustrade_segment(
		balustrades_root, "Step1RightSideRail",
		Vector3(5.85, 0.4, -0.10), Vector3(5.85, 0.4, -7.80),
		4, marble_mat, marble_cap_mat
	)
	# 第二层前缘（y = 0.8, z = -2.10）
	_add_balustrade_segment(
		balustrades_root, "Step2LeftRail",
		Vector3(-4.88, 0.8, -2.10), Vector3(-1.75, 0.8, -2.10),
		3, marble_mat, marble_cap_mat
	)
	_add_balustrade_segment(
		balustrades_root, "Step2RightRail",
		Vector3(1.75, 0.8, -2.10), Vector3(4.88, 0.8, -2.10),
		3, marble_mat, marble_cap_mat
	)
	# 第三层前缘（y = 1.2, z = -4.08）
	_add_balustrade_segment(
		balustrades_root, "Step3LeftRail",
		Vector3(-3.88, 1.2, -4.08), Vector3(-1.75, 1.2, -4.08),
		2, marble_mat, marble_cap_mat
	)
	_add_balustrade_segment(
		balustrades_root, "Step3RightRail",
		Vector3(1.75, 1.2, -4.08), Vector3(3.88, 1.2, -4.08),
		2, marble_mat, marble_cap_mat
	)

	# 2. 深红镶金边御道地毯（从三层高台沿御阶铺下，直通百官队列中央）
	var carpet_root: Node3D = Node3D.new()
	carpet_root.name = "ImperialCarpet"
	axis_root.add_child(carpet_root)

	# 三层台面铺毯
	_add_carpet_flat_strip(carpet_root, "CarpetStep3", 1.215, -6.6, -3.99, carpet_red_mat, dark_gold_mat)
	_add_carpet_riser(carpet_root, "CarpetRiser3to2", 0.80, 1.22, -3.99, carpet_red_mat, dark_gold_mat)
	_add_carpet_flat_strip(carpet_root, "CarpetStep2", 0.815, -4.01, -1.99, carpet_red_mat, dark_gold_mat)
	_add_carpet_riser(carpet_root, "CarpetRiser2to1", 0.40, 0.82, -1.99, carpet_red_mat, dark_gold_mat)
	_add_carpet_flat_strip(carpet_root, "CarpetStep1", 0.415, -2.01, 0.01, carpet_red_mat, dark_gold_mat)
	_add_carpet_riser(carpet_root, "CarpetRiser1toFloor", 0.00, 0.42, 0.01, carpet_red_mat, dark_gold_mat)
	# 大殿中轴御道地毯（贯穿外八字百官队列中央并自然延展至前景）
	_add_carpet_flat_strip(carpet_root, "CarpetHallAisle", 0.015, 0.00, 6.20, carpet_red_mat, dark_gold_mat)


static func _add_balustrade_segment(
	parent: Node3D,
	seg_name: String,
	start_pos: Vector3,
	end_pos: Vector3,
	post_count: int,
	marble_mat: StandardMaterial3D,
	marble_cap_mat: StandardMaterial3D
) -> void:
	var seg_node: Node3D = Node3D.new()
	seg_node.name = seg_name
	parent.add_child(seg_node)

	var delta: Vector3 = end_pos - start_pos
	var length: float = delta.length()
	var mid_pos: Vector3 = (start_pos + end_pos) * 0.5
	var is_z_aligned: bool = absf(delta.z) > absf(delta.x)

	# 汉白玉下槛、栏板、上扶手
	var rail_size_upper: Vector3 = Vector3(0.14, 0.10, length) if is_z_aligned else Vector3(length, 0.10, 0.14)
	var rail_size_panel: Vector3 = Vector3(0.08, 0.38, length) if is_z_aligned else Vector3(length, 0.38, 0.08)
	var rail_size_lower: Vector3 = Vector3(0.16, 0.10, length) if is_z_aligned else Vector3(length, 0.10, 0.16)

	var lower_bar: CSGBox3D = CSGBox3D.new()
	lower_bar.name = "LowerRail"
	lower_bar.size = rail_size_lower
	lower_bar.position = Vector3(mid_pos.x, start_pos.y + 0.06, mid_pos.z)
	lower_bar.material = marble_mat
	seg_node.add_child(lower_bar)

	var mid_panel: CSGBox3D = CSGBox3D.new()
	mid_panel.name = "CarvedPanel"
	mid_panel.size = rail_size_panel
	mid_panel.position = Vector3(mid_pos.x, start_pos.y + 0.30, mid_pos.z)
	mid_panel.material = marble_mat
	seg_node.add_child(mid_panel)

	var upper_bar: CSGBox3D = CSGBox3D.new()
	upper_bar.name = "UpperHandrail"
	upper_bar.size = rail_size_upper
	upper_bar.position = Vector3(mid_pos.x, start_pos.y + 0.54, mid_pos.z)
	upper_bar.material = marble_cap_mat
	seg_node.add_child(upper_bar)

	# 望柱与柱头莲花宝顶
	var actual_posts: int = maxi(2, post_count)
	for i: int in range(actual_posts):
		var t: float = float(i) / float(actual_posts - 1)
		var post_base: Vector3 = start_pos.lerp(end_pos, t)

		var post: CSGBox3D = CSGBox3D.new()
		post.name = "NewelPost_%d" % (i + 1)
		post.size = Vector3(0.20, 0.72, 0.20)
		post.position = Vector3(post_base.x, post_base.y + 0.36, post_base.z)
		post.material = marble_mat
		seg_node.add_child(post)

		var finial: CSGBox3D = CSGBox3D.new()
		finial.name = "NewelFinial_%d" % (i + 1)
		finial.size = Vector3(0.26, 0.11, 0.26)
		finial.position = Vector3(post_base.x, post_base.y + 0.76, post_base.z)
		finial.material = marble_cap_mat
		seg_node.add_child(finial)


static func _add_carpet_flat_strip(
	parent: Node3D,
	strip_name: String,
	top_y: float,
	z_start: float,
	z_end: float,
	carpet_red_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D
) -> void:
	var length: float = absf(z_end - z_start)
	var center_z: float = (z_start + z_end) * 0.5

	var red_runner: CSGBox3D = CSGBox3D.new()
	red_runner.name = strip_name
	red_runner.size = Vector3(2.16, 0.03, length)
	red_runner.position = Vector3(0.0, top_y, center_z)
	red_runner.material = carpet_red_mat
	parent.add_child(red_runner)

	var trim_xs: PackedFloat32Array = PackedFloat32Array([-1.16, 1.16])
	for i: int in range(trim_xs.size()):
		var trim: CSGBox3D = CSGBox3D.new()
		trim.name = "%s_GoldTrim_%d" % [strip_name, i + 1]
		trim.size = Vector3(0.16, 0.032, length)
		trim.position = Vector3(trim_xs[i], top_y, center_z)
		trim.material = dark_gold_mat
		parent.add_child(trim)


static func _add_carpet_riser(
	parent: Node3D,
	riser_name: String,
	y_bottom: float,
	y_top: float,
	z_pos: float,
	carpet_red_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D
) -> void:
	var height: float = absf(y_top - y_bottom)
	var center_y: float = (y_bottom + y_top) * 0.5

	var riser: CSGBox3D = CSGBox3D.new()
	riser.name = riser_name
	riser.size = Vector3(2.16, height, 0.03)
	riser.position = Vector3(0.0, center_y, z_pos)
	riser.material = carpet_red_mat
	parent.add_child(riser)

	var trim_xs: PackedFloat32Array = PackedFloat32Array([-1.16, 1.16])
	for i: int in range(trim_xs.size()):
		var trim: CSGBox3D = CSGBox3D.new()
		trim.name = "%s_GoldTrim_%d" % [riser_name, i + 1]
		trim.size = Vector3(0.16, height, 0.032)
		trim.position = Vector3(trim_xs[i], center_y, z_pos)
		trim.material = dark_gold_mat
		parent.add_child(trim)


static func _build_censers_and_regalia(
	parent: Node3D,
	stone_mat: StandardMaterial3D,
	bronze_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D,
	crimson_mat: StandardMaterial3D,
	tassel_mat: StandardMaterial3D,
	jade_mat: StandardMaterial3D
) -> void:
	var props_root: Node3D = Node3D.new()
	props_root.name = "CensersAndRegalia"
	parent.add_child(props_root)

	# 1. 第一级台阶两侧对称放置两尊青铜/暗金三足香炉（配白色檀香青烟）
	var smoke_texture: ImageTexture = PixelSpriteFactory.create_incense_puff_texture()
	var censer_positions: Array[Vector3] = [
		Vector3(-4.65, 0.4, -0.95),
		Vector3(4.65, 0.4, -0.95),
	]
	for i: int in range(censer_positions.size()):
		_add_bronze_censer(
			props_root,
			"BronzeCenser_%d" % (i + 1),
			censer_positions[i],
			stone_mat,
			bronze_mat,
			dark_gold_mat,
			smoke_texture
		)

	# 2. 屏风两侧仪仗掌扇（内侧一对）与宫廷立幡（外侧一对）
	var fan_xs: PackedFloat32Array = PackedFloat32Array([-2.62, 2.62])
	for i: int in range(fan_xs.size()):
		_add_ceremonial_fan(
			props_root,
			"CeremonialFan_%d" % (i + 1),
			Vector3(fan_xs[i], 1.2, -6.10),
			crimson_mat,
			dark_gold_mat,
			jade_mat
		)

	var banner_xs: PackedFloat32Array = PackedFloat32Array([-3.55, 3.55])
	for i: int in range(banner_xs.size()):
		_add_imperial_banner(
			props_root,
			"ImperialBanner_%d" % (i + 1),
			Vector3(banner_xs[i], 1.2, -5.40),
			stone_mat,
			crimson_mat,
			dark_gold_mat,
			tassel_mat
		)


static func _add_bronze_censer(
	parent: Node3D,
	censer_name: String,
	base_pos: Vector3,
	stone_mat: StandardMaterial3D,
	bronze_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D,
	smoke_texture: ImageTexture
) -> void:
	var censer: Node3D = Node3D.new()
	censer.name = censer_name
	censer.position = base_pos
	parent.add_child(censer)

	var pad: CSGCylinder3D = CSGCylinder3D.new()
	pad.name = "StonePad"
	pad.radius = 0.48
	pad.height = 0.12
	pad.sides = 16
	pad.position = Vector3(0.0, 0.06, 0.0)
	pad.material = stone_mat
	censer.add_child(pad)

	# 三足鼎脚（120 度对称）
	for leg_idx: int in range(3):
		var angle: float = deg_to_rad(30.0 + float(leg_idx) * 120.0)
		var leg: CSGCylinder3D = CSGCylinder3D.new()
		leg.name = "TripodLeg_%d" % (leg_idx + 1)
		leg.radius = 0.065
		leg.height = 0.44
		leg.sides = 10
		leg.position = Vector3(cos(angle) * 0.24, 0.30, sin(angle) * 0.24)
		leg.material = bronze_mat
		censer.add_child(leg)

	var bowl: CSGCylinder3D = CSGCylinder3D.new()
	bowl.name = "CenserBowl"
	bowl.radius = 0.37
	bowl.height = 0.38
	bowl.sides = 18
	bowl.position = Vector3(0.0, 0.64, 0.0)
	bowl.material = bronze_mat
	censer.add_child(bowl)

	var rim: CSGCylinder3D = CSGCylinder3D.new()
	rim.name = "CenserGoldRim"
	rim.radius = 0.43
	rim.height = 0.08
	rim.sides = 18
	rim.position = Vector3(0.0, 0.84, 0.0)
	rim.material = dark_gold_mat
	censer.add_child(rim)

	var ear_xs: PackedFloat32Array = PackedFloat32Array([-0.41, 0.41])
	for ear_idx: int in range(ear_xs.size()):
		var ear: CSGBox3D = CSGBox3D.new()
		ear.name = "CenserEar_%d" % (ear_idx + 1)
		ear.size = Vector3(0.08, 0.22, 0.12)
		ear.position = Vector3(ear_xs[ear_idx], 0.92, 0.0)
		ear.material = dark_gold_mat
		censer.add_child(ear)

	# 淡淡的白色檀香青烟（轻量 GPUParticles3D）
	var smoke: GPUParticles3D = GPUParticles3D.new()
	smoke.name = "IncenseSmokeParticles"
	smoke.position = Vector3(0.0, 0.92, 0.0)
	smoke.amount = 22
	smoke.lifetime = 4.2
	smoke.preprocess = 2.0
	smoke.emitting = true
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3.0, 4.5, 3.0))

	var smoke_process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	smoke_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	smoke_process.emission_sphere_radius = 0.14
	smoke_process.gravity = Vector3(0.0, 0.08, 0.0)
	smoke_process.direction = Vector3(0.0, 1.0, 0.0)
	smoke_process.spread = 14.0
	smoke_process.initial_velocity_min = 0.20
	smoke_process.initial_velocity_max = 0.34
	smoke_process.turbulence_enabled = true
	smoke_process.turbulence_noise_strength = 0.24
	smoke_process.turbulence_noise_scale = 2.2
	smoke_process.turbulence_influence_min = 0.06
	smoke_process.turbulence_influence_max = 0.14

	var scale_curve: Curve = Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.45))
	scale_curve.add_point(Vector2(0.5, 0.95))
	scale_curve.add_point(Vector2(1.0, 1.60))
	var scale_curve_tex: CurveTexture = CurveTexture.new()
	scale_curve_tex.curve = scale_curve
	smoke_process.scale_curve = scale_curve_tex

	var smoke_grad: Gradient = Gradient.new()
	smoke_grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	smoke_grad.colors = PackedColorArray([
		Color(0.92, 0.95, 0.98, 0.0),
		Color(0.92, 0.95, 0.98, 0.42),
		Color(0.90, 0.94, 0.97, 0.24),
		Color(0.90, 0.94, 0.97, 0.0),
	])
	var smoke_grad_tex: GradientTexture1D = GradientTexture1D.new()
	smoke_grad_tex.gradient = smoke_grad
	smoke_process.color_ramp = smoke_grad_tex
	smoke.process_material = smoke_process

	var smoke_quad: QuadMesh = QuadMesh.new()
	smoke_quad.size = Vector2(0.32, 0.32)
	var smoke_mat: StandardMaterial3D = StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.billboard_keep_scale = true
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.albedo_texture = smoke_texture
	smoke_mat.albedo_color = Color(0.95, 0.97, 1.0, 0.75)
	smoke_quad.material = smoke_mat
	smoke.draw_pass_1 = smoke_quad

	censer.add_child(smoke)


static func _add_ceremonial_fan(
	parent: Node3D,
	fan_name: String,
	base_pos: Vector3,
	crimson_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D,
	jade_mat: StandardMaterial3D
) -> void:
	var fan: Node3D = Node3D.new()
	fan.name = fan_name
	fan.position = base_pos
	parent.add_child(fan)

	var stand: CSGCylinder3D = CSGCylinder3D.new()
	stand.name = "FanStand"
	stand.radius = 0.16
	stand.height = 0.16
	stand.sides = 12
	stand.position = Vector3(0.0, 0.08, 0.0)
	stand.material = dark_gold_mat
	fan.add_child(stand)

	var pole: CSGCylinder3D = CSGCylinder3D.new()
	pole.name = "FanPole"
	pole.radius = 0.035
	pole.height = 2.65
	pole.sides = 10
	pole.position = Vector3(0.0, 1.40, 0.0)
	pole.material = crimson_mat
	fan.add_child(pole)

	var fan_outer: CSGBox3D = CSGBox3D.new()
	fan_outer.name = "FanGoldFrame"
	fan_outer.size = Vector3(0.66, 0.78, 0.06)
	fan_outer.position = Vector3(0.0, 2.75, 0.0)
	fan_outer.material = dark_gold_mat
	fan.add_child(fan_outer)

	var fan_inner: CSGBox3D = CSGBox3D.new()
	fan_inner.name = "FanSilkBody"
	fan_inner.size = Vector3(0.54, 0.64, 0.08)
	fan_inner.position = Vector3(0.0, 2.75, 0.0)
	fan_inner.material = crimson_mat
	fan.add_child(fan_inner)

	var fan_jewel: CSGBox3D = CSGBox3D.new()
	fan_jewel.name = "FanCenterEmblem"
	fan_jewel.size = Vector3(0.24, 0.30, 0.10)
	fan_jewel.position = Vector3(0.0, 2.76, 0.0)
	fan_jewel.material = jade_mat
	fan.add_child(fan_jewel)


static func _add_imperial_banner(
	parent: Node3D,
	banner_name: String,
	base_pos: Vector3,
	stone_mat: StandardMaterial3D,
	crimson_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D,
	tassel_mat: StandardMaterial3D
) -> void:
	var banner: Node3D = Node3D.new()
	banner.name = banner_name
	banner.position = base_pos
	parent.add_child(banner)

	var base: CSGBox3D = CSGBox3D.new()
	base.name = "BannerBase"
	base.size = Vector3(0.36, 0.18, 0.36)
	base.position = Vector3(0.0, 0.09, 0.0)
	base.material = stone_mat
	banner.add_child(base)

	var pole: CSGCylinder3D = CSGCylinder3D.new()
	pole.name = "BannerPole"
	pole.radius = 0.04
	pole.height = 3.25
	pole.sides = 10
	pole.position = Vector3(0.0, 1.72, 0.0)
	pole.material = dark_gold_mat
	banner.add_child(pole)

	var crossbar: CSGBox3D = CSGBox3D.new()
	crossbar.name = "BannerCrossbar"
	crossbar.size = Vector3(0.56, 0.07, 0.07)
	crossbar.position = Vector3(0.0, 3.16, 0.0)
	crossbar.material = dark_gold_mat
	banner.add_child(crossbar)

	var cloth_border: CSGBox3D = CSGBox3D.new()
	cloth_border.name = "BannerGoldBorder"
	cloth_border.size = Vector3(0.46, 1.88, 0.04)
	cloth_border.position = Vector3(0.0, 2.18, 0.04)
	cloth_border.material = dark_gold_mat
	banner.add_child(cloth_border)

	var cloth_core: CSGBox3D = CSGBox3D.new()
	cloth_core.name = "BannerSilkCore"
	cloth_core.size = Vector3(0.34, 1.72, 0.055)
	cloth_core.position = Vector3(0.0, 2.18, 0.04)
	cloth_core.material = crimson_mat
	banner.add_child(cloth_core)

	var bottom_tassel: CSGBox3D = CSGBox3D.new()
	bottom_tassel.name = "BannerTassel"
	bottom_tassel.size = Vector3(0.14, 0.28, 0.05)
	bottom_tassel.position = Vector3(0.0, 1.12, 0.04)
	bottom_tassel.material = tassel_mat
	banner.add_child(bottom_tassel)


static func _build_palace_lanterns(
	parent: Node3D,
	dark_wood_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D,
	tassel_mat: StandardMaterial3D,
	rng: RandomNumberGenerator
) -> Array[LanternFlickerData]:
	var lanterns_root: Node3D = Node3D.new()
	lanterns_root.name = "PalaceLanterns"
	parent.add_child(lanterns_root)

	var flicker_list: Array[LanternFlickerData] = []
	var lantern_coords: Array[Vector3] = [
		Vector3(-5.55, 3.80, -3.0),
		Vector3(5.55, 3.80, -3.0),
		Vector3(-5.55, 3.60, 0.6),
		Vector3(5.55, 3.60, 0.6),
	]

	for i: int in range(lantern_coords.size()):
		var lantern_pos: Vector3 = lantern_coords[i]
		var side_sign: float = -1.0 if lantern_pos.x < 0.0 else 1.0

		var lantern_node: Node3D = Node3D.new()
		lantern_node.name = "PalaceLantern_%d" % (i + 1)
		lantern_node.position = lantern_pos
		lanterns_root.add_child(lantern_node)

		var bracket_arm: CSGBox3D = CSGBox3D.new()
		bracket_arm.name = "BracketArm"
		bracket_arm.size = Vector3(1.15, 0.09, 0.09)
		bracket_arm.position = Vector3(side_sign * 0.56, 0.72, 0.0)
		bracket_arm.material = dark_wood_mat
		lantern_node.add_child(bracket_arm)

		var hanger: CSGBox3D = CSGBox3D.new()
		hanger.name = "HangerRod"
		hanger.size = Vector3(0.05, 0.42, 0.05)
		hanger.position = Vector3(0.0, 0.50, 0.0)
		hanger.material = dark_gold_mat
		lantern_node.add_child(hanger)

		var top_cap: CSGBox3D = CSGBox3D.new()
		top_cap.name = "TopCap"
		top_cap.size = Vector3(0.54, 0.09, 0.54)
		top_cap.position = Vector3(0.0, 0.32, 0.0)
		top_cap.material = dark_gold_mat
		lantern_node.add_child(top_cap)

		# 宫灯保留局部暖光点缀，只照亮立柱与台阶局部，避免地面死白
		var glow_mat: StandardMaterial3D = StandardMaterial3D.new()
		glow_mat.albedo_color = Color(0.95, 0.72, 0.36, 1.0)
		glow_mat.roughness = 0.55
		glow_mat.emission_enabled = true
		glow_mat.emission = Color(1.0, 0.62, 0.22, 1.0)
		glow_mat.emission_energy_multiplier = 1.65

		var core: CSGBox3D = CSGBox3D.new()
		core.name = "LanternCore"
		core.size = Vector3(0.42, 0.56, 0.42)
		core.position = Vector3(0.0, 0.0, 0.0)
		core.material = glow_mat
		lantern_node.add_child(core)

		var bottom_cap: CSGBox3D = CSGBox3D.new()
		bottom_cap.name = "BottomCap"
		bottom_cap.size = Vector3(0.48, 0.08, 0.48)
		bottom_cap.position = Vector3(0.0, -0.32, 0.0)
		bottom_cap.material = dark_gold_mat
		lantern_node.add_child(bottom_cap)

		var tassel: CSGBox3D = CSGBox3D.new()
		tassel.name = "Tassel"
		tassel.size = Vector3(0.08, 0.26, 0.08)
		tassel.position = Vector3(0.0, -0.49, 0.0)
		tassel.material = tassel_mat
		lantern_node.add_child(tassel)

		var is_mid_row: bool = lantern_pos.z > 0.0
		var is_right_wing: bool = lantern_pos.x > 0.0
		var target_energy: float = 0.52
		var target_range: float = 7.8
		var target_color: Color = Color(1.0, 0.78, 0.44, 1.0)
		if is_mid_row and is_right_wing:
			# 重点照顾右班铁甲红披风武官受光，使其面部与盔甲高光与左班文官持平
			target_energy = 0.78
			target_range = 8.4
			target_color = Color(1.0, 0.84, 0.56, 1.0)
		elif is_mid_row:
			target_energy = 0.62
			target_range = 8.2
			target_color = Color(1.0, 0.80, 0.48, 1.0)
		elif is_right_wing:
			target_energy = 0.62
			target_range = 8.0
			target_color = Color(1.0, 0.82, 0.52, 1.0)

		var omni_light: OmniLight3D = OmniLight3D.new()
		omni_light.name = "LanternOmniLight"
		omni_light.position = Vector3(0.0, -0.45, 0.0)
		omni_light.light_color = target_color
		omni_light.light_energy = target_energy
		omni_light.omni_range = target_range
		omni_light.omni_attenuation = 1.35
		omni_light.shadow_enabled = false
		lantern_node.add_child(omni_light)

		var flicker_data: LanternFlickerData = LanternFlickerData.new()
		flicker_data.light = omni_light
		flicker_data.glow_material = glow_mat
		flicker_data.base_energy = target_energy
		flicker_data.base_emission_energy = 1.65
		flicker_data.phase = rng.randf_range(0.0, TAU)
		flicker_data.speed = rng.randf_range(2.2, 3.3)
		flicker_data.amplitude = 0.08
		flicker_list.append(flicker_data)

	return flicker_list


static func _build_throne_spotlight(parent: Node3D) -> void:
	## “御前天光”主角聚光灯：自藻井斜前上方垂落，柔光照亮龙椅上的皇帝、冠冕金饰、御案与红毯顶端。
	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "ThroneSpotLight"
	spot.position = Vector3(0.0, 6.20, -2.60)
	spot.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
	spot.light_color = Color(1.0, 0.894, 0.710, 1.0) # #FFE4B5 暖金白
	spot.light_energy = 2.7
	spot.spot_range = 10.5
	spot.spot_attenuation = 1.25
	spot.spot_angle = 31.0
	spot.spot_angle_attenuation = 1.75
	# 关闭聚光灯投影，由主定向光统一负责柔和阴影，避免御案在皇帝面部投下硬黑影
	spot.shadow_enabled = false
	parent.add_child(spot)


static func _build_officials(
	parent: Node3D,
	rng: RandomNumberGenerator,
	result: BuildResult
) -> void:
	var officials_root: Node3D = Node3D.new()
	officials_root.name = "CourtOfficials"
	parent.add_child(officials_root)

	var bubble_texture: ImageTexture = PixelSpriteFactory.create_memorial_icon_texture()
	var civil_frame_sets: Array[HD2DCharacterBuilder.CharacterFrameSet] = [
		PixelSpriteFactory.create_civil_official_frame_set(0),
		PixelSpriteFactory.create_civil_official_frame_set(1),
	]
	var military_frame_sets: Array[HD2DCharacterBuilder.CharacterFrameSet] = [
		PixelSpriteFactory.create_military_official_frame_set(0),
		PixelSpriteFactory.create_military_official_frame_set(1),
	]

	# “外八字”错落站班（后排靠内、前排靠外且拉大 Z 距，确保 19.5° 低视角下 8 位大臣人人露全脸、气泡不重叠）
	var civil_positions: Array[Vector3] = [
		Vector3(-2.10, 0.0, 0.15),
		Vector3(-3.65, 0.0, 1.00),
		Vector3(-2.65, 0.0, 2.05),
		Vector3(-4.30, 0.0, 2.95),
	]
	var military_positions: Array[Vector3] = [
		Vector3(2.10, 0.0, 0.15),
		Vector3(3.65, 0.0, 1.00),
		Vector3(2.65, 0.0, 2.05),
		Vector3(4.30, 0.0, 2.95),
	]

	var civil_depts: Array[String] = ["personnel", "revenue", "rites", "works"]
	var civil_roster_positions: Array[String] = ["personnel", "revenue", "rites", "works"]
	var civil_fallbacks: Array[String] = ["civil_mid", "civil_young", "civil_old", "civil_mid"]

	var military_depts: Array[String] = ["war", "war", "war", "justice"]
	var military_roster_positions: Array[String] = ["war", "local_liangguang", "", "justice"]
	var military_fallbacks: Array[String] = ["military_old", "military_mid", "military_young", "civil_mid"]

	for i: int in range(civil_positions.size()):
		var official: CourtOfficial = CourtOfficial.new()
		official.name = "CivilOfficial_%d" % (i + 1)
		official.setup(
			"civil",
			civil_positions[i],
			civil_frame_sets[i % civil_frame_sets.size()],
			bubble_texture,
			rng.randf_range(0.0, TAU),
			rng.randf_range(0.65, 0.90),
			civil_depts[i],
			civil_roster_positions[i],
			civil_fallbacks[i]
		)
		officials_root.add_child(official)
		result.civil_officials.append(official)

	for i: int in range(military_positions.size()):
		var official: CourtOfficial = CourtOfficial.new()
		official.name = "MilitaryOfficial_%d" % (i + 1)
		official.setup(
			"military",
			military_positions[i],
			military_frame_sets[i % military_frame_sets.size()],
			bubble_texture,
			rng.randf_range(0.0, TAU),
			rng.randf_range(0.65, 0.90),
			military_depts[i],
			military_roster_positions[i],
			military_fallbacks[i]
		)
		officials_root.add_child(official)
		result.military_officials.append(official)


static func _build_golden_dust_particles(parent: Node3D) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.name = "GoldenDustParticles"
	particles.position = Vector3(0.0, 3.0, -2.0)
	particles.amount = 56
	particles.lifetime = 8.0
	particles.preprocess = 4.0
	particles.emitting = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-8.0, -3.5, -7.0), Vector3(16.0, 7.0, 14.0))

	var process_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_mat.emission_box_extents = Vector3(6.5, 2.5, 5.5)
	process_mat.gravity = Vector3(0.0, 0.04, 0.0)
	process_mat.direction = Vector3(0.0, 1.0, 0.0)
	process_mat.spread = 45.0
	process_mat.initial_velocity_min = 0.03
	process_mat.initial_velocity_max = 0.10
	process_mat.turbulence_enabled = true
	process_mat.turbulence_noise_strength = 0.28
	process_mat.turbulence_noise_scale = 2.4
	process_mat.turbulence_influence_min = 0.05
	process_mat.turbulence_influence_max = 0.14
	process_mat.scale_min = 0.50
	process_mat.scale_max = 1.15
	process_mat.color = Color(1.0, 0.93, 0.68, 0.72)

	var alpha_gradient: Gradient = Gradient.new()
	alpha_gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	alpha_gradient.colors = PackedColorArray([
		Color(1.0, 0.93, 0.68, 0.0),
		Color(1.0, 0.94, 0.72, 0.72),
		Color(1.0, 0.91, 0.64, 0.64),
		Color(1.0, 0.88, 0.56, 0.0),
	])
	var gradient_texture: GradientTexture1D = GradientTexture1D.new()
	gradient_texture.gradient = alpha_gradient
	process_mat.color_ramp = gradient_texture
	particles.process_material = process_mat

	var quad_mesh: QuadMesh = QuadMesh.new()
	quad_mesh.size = Vector2(0.05, 0.05)
	var particle_mat: StandardMaterial3D = StandardMaterial3D.new()
	particle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	particle_mat.billboard_keep_scale = true
	particle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_mat.vertex_color_use_as_albedo = true
	particle_mat.albedo_color = Color(1.45, 1.32, 0.92, 1.0)
	quad_mesh.material = particle_mat
	particles.draw_pass_1 = quad_mesh

	parent.add_child(particles)
	return particles


static func _create_material(
	albedo: Color,
	roughness_value: float,
	metallic_value: float
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness_value
	mat.metallic = metallic_value
	return mat
