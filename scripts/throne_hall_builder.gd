class_name ThroneHallBuilder
extends RefCounted

## 金銮殿 HD-2D 箱庭场景构建器：动态生成盘龙柱、屏风、摇曳宫灯、文武百官与金色浮尘。


class LanternFlickerData extends RefCounted:
	var light: OmniLight3D
	var glow_material: StandardMaterial3D
	var base_energy: float = 2.5
	var base_emission_energy: float = 2.2
	var phase: float = 0.0
	var speed: float = 2.6
	var amplitude: float = 0.26


class CharacterIdleData extends RefCounted:
	var sprite: Sprite3D
	var base_scale: Vector3 = Vector3.ONE
	var phase: float = 0.0
	var speed: float = 1.9
	var scale_y_amplitude: float = 0.022
	var scale_x_amplitude: float = 0.008


class BuildResult extends RefCounted:
	var lanterns: Array[LanternFlickerData] = []
	var officials: Array[CharacterIdleData] = []
	var dust_particles: GPUParticles3D


static func build_diorama(
	throne_hall_root: Node3D,
	officials_parent: Node3D
) -> BuildResult:
	var result: BuildResult = BuildResult.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()

	var stone_mat: StandardMaterial3D = _create_material(
		Color(0.22, 0.22, 0.24, 1.0), 0.85, 0.05
	)
	var stone_cap_mat: StandardMaterial3D = _create_material(
		Color(0.29, 0.28, 0.30, 1.0), 0.80, 0.05
	)
	var pillar_red_mat: StandardMaterial3D = _create_material(
		Color(0.56, 0.11, 0.10, 1.0), 0.45, 0.06
	)
	var dark_gold_mat: StandardMaterial3D = _create_material(
		Color(0.76, 0.58, 0.20, 1.0), 0.34, 0.65
	)
	var dark_wood_mat: StandardMaterial3D = _create_material(
		Color(0.17, 0.09, 0.06, 1.0), 0.64, 0.04
	)
	var crimson_tassel_mat: StandardMaterial3D = _create_material(
		Color(0.68, 0.12, 0.12, 1.0), 0.72, 0.02
	)
	var back_wall_mat: StandardMaterial3D = _create_material(
		Color(0.10, 0.07, 0.06, 1.0), 0.90, 0.02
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
		dark_gold_mat,
		back_wall_mat,
		pillar_red_mat
	)
	result.lanterns = _build_palace_lanterns(
		throne_hall_root,
		dark_wood_mat,
		dark_gold_mat,
		crimson_tassel_mat,
		rng
	)
	result.officials = _build_officials(officials_parent, rng)
	result.dust_particles = _build_golden_dust_particles(throne_hall_root)

	return result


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

	var z_positions: PackedFloat32Array = PackedFloat32Array([-6.6, -3.0, 0.6])
	var x_sides: PackedFloat32Array = PackedFloat32Array([-6.8, 6.8])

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
			shaft.height = 6.2
			shaft.sides = 20
			shaft.position = Vector3(0.0, 3.70, 0.0)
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
			upper_ring.position = Vector3(0.0, 4.55, 0.0)
			upper_ring.material = dark_gold_mat
			pillar.add_child(upper_ring)


static func _build_imperial_screen(
	parent: Node3D,
	dark_wood_mat: StandardMaterial3D,
	dark_gold_mat: StandardMaterial3D,
	back_wall_mat: StandardMaterial3D,
	beam_red_mat: StandardMaterial3D
) -> void:
	var screen_root: Node3D = Node3D.new()
	screen_root.name = "ImperialScreen"
	parent.add_child(screen_root)

	# 远端大殿暗木后墙与朱红腰线，打破背后纯黑虚空感
	var back_wall: CSGBox3D = CSGBox3D.new()
	back_wall.name = "HallBackWall"
	back_wall.size = Vector3(24.0, 8.5, 0.4)
	back_wall.position = Vector3(0.0, 4.0, -9.6)
	back_wall.material = back_wall_mat
	screen_root.add_child(back_wall)

	var wall_beam: CSGBox3D = CSGBox3D.new()
	wall_beam.name = "BackWallBeam"
	wall_beam.size = Vector3(24.0, 0.28, 0.48)
	wall_beam.position = Vector3(0.0, 1.85, -9.56)
	wall_beam.material = beam_red_mat
	screen_root.add_child(wall_beam)

	# 屏风木质底座（位于第三层高台 y = 1.2 上）
	var screen_base: CSGBox3D = CSGBox3D.new()
	screen_base.name = "ScreenBase"
	screen_base.size = Vector3(6.8, 0.16, 1.1)
	screen_base.position = Vector3(0.0, 1.28, -7.0)
	screen_base.material = dark_wood_mat
	screen_root.add_child(screen_base)

	# 五扇折屏：中屏 + 左右内屏 + 左右外屏
	_add_screen_panel(
		screen_root, "CenterPanel",
		Vector3(0.0, 1.36, -7.25), 0.0,
		2.4, 3.1, true,
		dark_wood_mat, dark_gold_mat
	)
	_add_screen_panel(
		screen_root, "LeftInnerPanel",
		Vector3(-1.92, 1.36, -7.02), deg_to_rad(16.0),
		1.55, 2.75, false,
		dark_wood_mat, dark_gold_mat
	)
	_add_screen_panel(
		screen_root, "RightInnerPanel",
		Vector3(1.92, 1.36, -7.02), deg_to_rad(-16.0),
		1.55, 2.75, false,
		dark_wood_mat, dark_gold_mat
	)
	_add_screen_panel(
		screen_root, "LeftOuterPanel",
		Vector3(-3.16, 1.36, -6.48), deg_to_rad(32.0),
		1.25, 2.35, false,
		dark_wood_mat, dark_gold_mat
	)
	_add_screen_panel(
		screen_root, "RightOuterPanel",
		Vector3(3.16, 1.36, -6.48), deg_to_rad(-32.0),
		1.25, 2.35, false,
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
		Vector3(-5.65, 3.15, -3.0),
		Vector3(5.65, 3.15, -3.0),
		Vector3(-5.65, 3.15, 0.6),
		Vector3(5.65, 3.15, 0.6),
	]

	for i: int in range(lantern_coords.size()):
		var lantern_pos: Vector3 = lantern_coords[i]
		var side_sign: float = -1.0 if lantern_pos.x < 0.0 else 1.0

		var lantern_node: Node3D = Node3D.new()
		lantern_node.name = "PalaceLantern_%d" % (i + 1)
		lantern_node.position = lantern_pos
		lanterns_root.add_child(lantern_node)

		# 连接相邻盘龙柱（x = ±6.8）的木质挑梁与吊绳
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

		var glow_mat: StandardMaterial3D = StandardMaterial3D.new()
		glow_mat.albedo_color = Color(1.0, 0.76, 0.38, 1.0)
		glow_mat.roughness = 0.40
		glow_mat.emission_enabled = true
		glow_mat.emission = Color(1.0, 0.60, 0.18, 1.0)
		glow_mat.emission_energy_multiplier = 2.2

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

		var omni_light: OmniLight3D = OmniLight3D.new()
		omni_light.name = "LanternOmniLight"
		omni_light.position = Vector3(0.0, -0.45, 0.0)
		omni_light.light_color = Color(1.0, 0.78, 0.42, 1.0)
		omni_light.light_energy = 2.5
		omni_light.omni_range = 11.5
		omni_light.omni_attenuation = 1.45
		omni_light.shadow_enabled = true
		omni_light.shadow_bias = 0.08
		lantern_node.add_child(omni_light)

		var flicker_data: LanternFlickerData = LanternFlickerData.new()
		flicker_data.light = omni_light
		flicker_data.glow_material = glow_mat
		flicker_data.base_energy = 2.5
		flicker_data.base_emission_energy = 2.2
		flicker_data.phase = rng.randf_range(0.0, TAU)
		flicker_data.speed = rng.randf_range(2.2, 3.3)
		flicker_data.amplitude = 0.26
		flicker_list.append(flicker_data)

	return flicker_list


static func _build_officials(
	parent: Node3D,
	rng: RandomNumberGenerator
) -> Array[CharacterIdleData]:
	var officials_root: Node3D = Node3D.new()
	officials_root.name = "CourtOfficials"
	parent.add_child(officials_root)

	var idle_list: Array[CharacterIdleData] = []

	var civil_textures: Array[ImageTexture] = [
		PixelSpriteFactory.create_civil_official_texture(0),
		PixelSpriteFactory.create_civil_official_texture(1),
	]
	var military_textures: Array[ImageTexture] = [
		PixelSpriteFactory.create_military_official_texture(0),
		PixelSpriteFactory.create_military_official_texture(1),
	]

	var civil_positions: Array[Vector3] = [
		Vector3(-2.2, 0.0, 0.7),
		Vector3(-3.5, 0.0, 1.1),
		Vector3(-2.7, 0.0, 2.2),
		Vector3(-4.1, 0.0, 2.6),
	]
	var military_positions: Array[Vector3] = [
		Vector3(2.2, 0.0, 0.7),
		Vector3(3.5, 0.0, 1.1),
		Vector3(2.7, 0.0, 2.2),
		Vector3(4.1, 0.0, 2.6),
	]

	for i: int in range(civil_positions.size()):
		var sprite: Sprite3D = Sprite3D.new()
		sprite.name = "CivilOfficial_%d" % (i + 1)
		sprite.position = civil_positions[i]
		PixelSpriteFactory.configure_hd2d_sprite(sprite, civil_textures[i % civil_textures.size()])
		officials_root.add_child(sprite)
		idle_list.append(_create_idle_data(sprite, rng))

	for i: int in range(military_positions.size()):
		var sprite: Sprite3D = Sprite3D.new()
		sprite.name = "MilitaryOfficial_%d" % (i + 1)
		sprite.position = military_positions[i]
		PixelSpriteFactory.configure_hd2d_sprite(
			sprite,
			military_textures[i % military_textures.size()]
		)
		officials_root.add_child(sprite)
		idle_list.append(_create_idle_data(sprite, rng))

	return idle_list


static func _create_idle_data(
	sprite: Sprite3D,
	rng: RandomNumberGenerator
) -> CharacterIdleData:
	var data: CharacterIdleData = CharacterIdleData.new()
	data.sprite = sprite
	data.base_scale = sprite.scale
	data.phase = rng.randf_range(0.0, TAU)
	data.speed = rng.randf_range(1.7, 2.25)
	data.scale_y_amplitude = 0.022
	data.scale_x_amplitude = 0.008
	return data


static func _build_golden_dust_particles(parent: Node3D) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.name = "GoldenDustParticles"
	particles.position = Vector3(0.0, 2.8, -2.2)
	particles.amount = 64
	particles.lifetime = 8.0
	particles.preprocess = 4.0
	particles.emitting = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-8.0, -3.5, -7.0), Vector3(16.0, 7.0, 14.0))

	var process_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_mat.emission_box_extents = Vector3(6.5, 2.4, 5.5)
	process_mat.gravity = Vector3(0.0, 0.05, 0.0)
	process_mat.direction = Vector3(0.0, 1.0, 0.0)
	process_mat.spread = 45.0
	process_mat.initial_velocity_min = 0.03
	process_mat.initial_velocity_max = 0.11
	process_mat.turbulence_enabled = true
	process_mat.turbulence_noise_strength = 0.30
	process_mat.turbulence_noise_scale = 2.4
	process_mat.turbulence_influence_min = 0.05
	process_mat.turbulence_influence_max = 0.15
	process_mat.scale_min = 0.55
	process_mat.scale_max = 1.25
	process_mat.color = Color(1.0, 0.88, 0.52, 0.85)

	var alpha_gradient: Gradient = Gradient.new()
	alpha_gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	alpha_gradient.colors = PackedColorArray([
		Color(1.0, 0.88, 0.52, 0.0),
		Color(1.0, 0.90, 0.56, 0.82),
		Color(1.0, 0.86, 0.48, 0.75),
		Color(1.0, 0.82, 0.42, 0.0),
	])
	var gradient_texture: GradientTexture1D = GradientTexture1D.new()
	gradient_texture.gradient = alpha_gradient
	process_mat.color_ramp = gradient_texture
	particles.process_material = process_mat

	var quad_mesh: QuadMesh = QuadMesh.new()
	quad_mesh.size = Vector2(0.055, 0.055)
	var particle_mat: StandardMaterial3D = StandardMaterial3D.new()
	particle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	particle_mat.billboard_keep_scale = true
	particle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_mat.vertex_color_use_as_albedo = true
	particle_mat.albedo_color = Color(1.55, 1.35, 0.75, 1.0)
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
