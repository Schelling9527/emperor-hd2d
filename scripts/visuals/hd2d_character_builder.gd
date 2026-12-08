class_name HD2DCharacterBuilder
extends RefCounted

## HD-2D 像素人物立体质感与素材解析工具类：
## 1. 安全外部 PNG 加载（ResourceLoader.exists 兜底 + 缓存）与统一官员素材目录解析
## 2. 程序化圆柱曲面法线贴图生成（兼顾程序化与外部精细像素图）
## 3. 立体人物 StandardMaterial3D 构建（法线 + 暖色边缘光 + 定轴公告板 + 保留悬停 modulate）
## 4. 脚底径向接触阴影与大殿金砖微弱地板倒影生成

const SHADOW_TEXTURE_SIZE: int = 32
const SHADOW_CENTER_COLOR: Color = Color(0.05, 0.03, 0.02, 0.48)
const MAX_CYLINDER_NX: float = 0.72
const ALPHA_OPAQUE_THRESHOLD: float = 0.10

const EMPEROR_SPRITES_DIR: String = "res://assets/sprites/emperor"
const OFFICIALS_SPRITES_ROOT: String = "res://assets/sprites/officials"

const MILITARY_KEYWORDS: Array[String] = [
	"将军", "兵部", "总兵", "提督", "宿将", "骁将", "名将", "水师", "镇北", "京营",
]
const ELDER_KEYWORDS: Array[String] = [
	"宿将", "宗师", "宰相", "首辅", "老", "太师", "阁老",
]


class CharacterFrameSet extends RefCounted:
	var albedo_textures: Array[ImageTexture] = []
	var normal_textures: Array[ImageTexture] = []

	func get_frame_count() -> int:
		return mini(albedo_textures.size(), normal_textures.size())


static var _cached_shadow_texture: ImageTexture = null
static var _texture_cache: Dictionary[String, Texture2D] = {}
static var _normal_cache: Dictionary[String, ImageTexture] = {}


static func load_character_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _texture_cache.has(path):
		return _texture_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var loaded: Resource = ResourceLoader.load(path)
	if loaded is Texture2D:
		var tex: Texture2D = loaded as Texture2D
		_texture_cache[path] = tex
		return tex
	return null


static func get_or_generate_normal_map(
	albedo_tex: Texture2D,
	cache_key: String = ""
) -> ImageTexture:
	if not cache_key.is_empty() and _normal_cache.has(cache_key):
		return _normal_cache[cache_key]
	if albedo_tex == null:
		return _create_neutral_normal_texture()
	var img: Image = albedo_tex.get_image()
	if img == null:
		return _create_neutral_normal_texture()
	var normal_tex: ImageTexture = generate_cylinder_normal_map(img)
	if not cache_key.is_empty():
		_normal_cache[cache_key] = normal_tex
	return normal_tex


static func get_official_sprite_dir(official_data: Dictionary) -> String:
	var explicit_set: String = str(official_data.get("sprite_set", "")).strip_edges()
	if not explicit_set.is_empty():
		return "%s/%s" % [OFFICIALS_SPRITES_ROOT, explicit_set]

	var dept: String = str(official_data.get("department", "")).strip_edges()
	var role_str: String = str(official_data.get("role", "")).strip_edges()
	var trait_str: String = str(official_data.get("trait", ""))
	var sender_str: String = str(official_data.get("sender", ""))
	var title_str: String = str(official_data.get("title", ""))
	var combined_text: String = "%s %s %s" % [trait_str, sender_str, title_str]

	# 1. 判定文武阵营
	var is_military: bool = false
	if role_str == "military" or dept == "war" or dept == "local_liangguang":
		is_military = true
	else:
		for kw: String in MILITARY_KEYWORDS:
			if combined_text.contains(kw):
				is_military = true
				break
		if not is_military and official_data.has("military") and official_data.has("politics"):
			if int(official_data["military"]) > int(official_data["politics"]):
				is_military = true

	# 2. 判定青/中/老年龄段（稳定哈希确保 3D 大殿与所有 UI 始终同脸）
	var age_tier: String = "mid"
	if bool(official_data.get("is_exam_candidate", false)) or official_data.has("exam_score"):
		age_tier = "young"
	elif dept == "chancellor" or dept == "censor" or dept == "war":
		age_tier = "old"
	else:
		var is_elder: bool = false
		for ekw: String in ELDER_KEYWORDS:
			if combined_text.contains(ekw):
				is_elder = true
				break
		if is_elder:
			age_tier = "old"
		else:
			var seed_key: String = str(official_data.get("id", ""))
			if seed_key.is_empty():
				seed_key = str(official_data.get("name", sender_str))
			var h: int = _stable_string_hash(seed_key)
			age_tier = "young" if (h % 2 == 0) else "mid"

	var branch: String = "military" if is_military else "civil"
	return "%s/%s_%s" % [OFFICIALS_SPRITES_ROOT, branch, age_tier]


static func get_official_portrait_texture(
	official_data: Dictionary,
	portrait_index: int = 0
) -> Texture2D:
	var sprite_dir: String = get_official_sprite_dir(official_data)
	var clamped_idx: int = maxi(0, portrait_index)
	var candidate_path: String = "%s/portraits/p_%02d.png" % [sprite_dir, clamped_idx]
	var tex: Texture2D = load_character_texture(candidate_path)
	if tex != null:
		return tex
	return load_character_texture("%s/portraits/p_00.png" % sprite_dir)


static func get_emperor_age_tier(reign_year: int) -> String:
	## 根据登基年数返回帝王年龄档：1-10 年青年、11-25 年中年、26+ 年老年。
	if reign_year >= 26:
		return "old"
	if reign_year >= 11:
		return "mid"
	return "young"


static func get_emperor_sprite_path(reign_year: int, pose: String = "sit") -> String:
	var tier: String = get_emperor_age_tier(reign_year)
	return "%s/%s/%s.png" % [EMPEROR_SPRITES_DIR, tier, pose]


static func get_emperor_portrait_texture(
	emotion: String = "calm",
	reign_year: int = 1
) -> Texture2D:
	var tier: String = get_emperor_age_tier(reign_year)
	var portrait_idx: int = 1 if emotion == "smile" else 0
	var era_path: String = "%s/%s/portraits/p_%02d.png" % [EMPEROR_SPRITES_DIR, tier, portrait_idx]
	var tex: Texture2D = load_character_texture(era_path)
	if tex != null:
		return tex
	var era_default: String = "%s/%s/portraits/p_00.png" % [EMPEROR_SPRITES_DIR, tier]
	tex = load_character_texture(era_default)
	if tex != null:
		return tex
	var legacy_path: String = "%s/portraits/%s.png" % [EMPEROR_SPRITES_DIR, emotion]
	tex = load_character_texture(legacy_path)
	if tex != null:
		return tex
	return load_character_texture("%s/portraits/calm.png" % EMPEROR_SPRITES_DIR)


static func apply_external_surface_textures(
	mat: StandardMaterial3D,
	albedo_path: String,
	normal_path: String = "",
	normal_scale_val: float = 0.50
) -> bool:
	## 为 3D 建筑材质安全挂载外部像素贴图与 Sobel 法线图；若缺失则返回 false 保留程序化兜底。
	if mat == null:
		return false
	var albedo_tex: Texture2D = load_character_texture(albedo_path)
	if albedo_tex == null:
		return false

	mat.albedo_texture = albedo_tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	var norm_tex: Texture2D = load_character_texture(normal_path)
	if norm_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = norm_tex
		mat.normal_scale = normal_scale_val
	return true


static func build_frame_set(albedo_images: Array[Image]) -> CharacterFrameSet:
	var frame_set: CharacterFrameSet = CharacterFrameSet.new()
	for img: Image in albedo_images:
		var albedo_tex: ImageTexture = ImageTexture.create_from_image(img)
		var normal_tex: ImageTexture = generate_cylinder_normal_map(img)
		frame_set.albedo_textures.append(albedo_tex)
		frame_set.normal_textures.append(normal_tex)
	return frame_set


static func generate_cylinder_normal_map(albedo_img: Image) -> ImageTexture:
	var width: int = albedo_img.get_width()
	var height: int = albedo_img.get_height()
	var normal_img: Image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var neutral_normal: Color = Color(0.5, 0.5, 1.0, 1.0)
	normal_img.fill(neutral_normal)

	# 1. 扫描角色整体纵向边界，用于定位头顶与双肩区域
	var min_y: int = height
	var max_y: int = -1
	for y: int in range(height):
		for x: int in range(width):
			if albedo_img.get_pixel(x, y).a > ALPHA_OPAQUE_THRESHOLD:
				if y < min_y:
					min_y = y
				if y > max_y:
					max_y = y

	if max_y < min_y:
		return ImageTexture.create_from_image(normal_img)

	var body_height: float = maxf(1.0, float(max_y - min_y))

	# 2. 按行扫描不透明连通片段，为躯干/双腿/长矛各自生成饱满圆柱曲面法线
	for y: int in range(min_y, max_y + 1):
		var v_norm: float = float(y - min_y) / body_height
		var ny: float = _compute_vertical_normal_tilt(v_norm)

		var x: int = 0
		while x < width:
			while x < width and albedo_img.get_pixel(x, y).a <= ALPHA_OPAQUE_THRESHOLD:
				x += 1
			if x >= width:
				break

			var seg_start: int = x
			while x < width and albedo_img.get_pixel(x, y).a > ALPHA_OPAQUE_THRESHOLD:
				x += 1
			var seg_end: int = x - 1
			var span: int = seg_end - seg_start

			for sx: int in range(seg_start, seg_end + 1):
				var nx: float = 0.0
				if span > 0:
					var t: float = float(sx - seg_start) / float(span)
					nx = (t * 2.0 - 1.0) * MAX_CYLINDER_NX

				var nz_sq: float = maxf(0.08, 1.0 - nx * nx - ny * ny)
				var nz: float = sqrt(nz_sq)
				var n_vec: Vector3 = Vector3(nx, ny, nz).normalized()
				var encoded: Color = Color(
					clampf(n_vec.x * 0.5 + 0.5, 0.0, 1.0),
					clampf(n_vec.y * 0.5 + 0.5, 0.0, 1.0),
					clampf(n_vec.z * 0.5 + 0.5, 0.0, 1.0),
					1.0
				)
				normal_img.set_pixel(sx, y, encoded)

	return ImageTexture.create_from_image(normal_img)


static func create_character_material(
	albedo_tex: Texture2D,
	normal_tex: Texture2D,
	is_external_art: bool = false
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = albedo_tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.normal_scale = 0.50 if is_external_art else 0.85

	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.55 if is_external_art else 0.50
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true

	mat.rim_enabled = true
	mat.rim = 0.25 if is_external_art else 0.35
	mat.rim_tint = 0.6

	mat.roughness = 0.88
	mat.metallic = 0.0
	return mat


static func create_contact_shadow(
	radius_x: float = 0.32,
	radius_z: float = 0.18
) -> MeshInstance3D:
	var shadow_mesh_node: MeshInstance3D = MeshInstance3D.new()
	shadow_mesh_node.name = "ContactShadow"

	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(radius_x * 2.0, radius_z * 2.0)
	shadow_mesh_node.mesh = plane
	shadow_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow_mesh_node.position = Vector3(0.0, 0.015, 0.0)

	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mat.albedo_texture = _get_or_create_shadow_texture()
	shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	shadow_mesh_node.material_override = shadow_mat

	return shadow_mesh_node


static func create_floor_reflection(
	albedo_tex: Texture2D,
	pixel_size: float
) -> Sprite3D:
	## 生成贴地平铺的微弱金砖倒影：垂直翻转并前倾平铺于地面，不穿入不透明地板且无投影。
	var reflection: Sprite3D = Sprite3D.new()
	reflection.name = "FloorReflection"
	reflection.texture = albedo_tex
	reflection.pixel_size = pixel_size
	reflection.flip_v = true
	reflection.shaded = false
	reflection.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	reflection.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	reflection.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	reflection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reflection.modulate = Color(0.85, 0.88, 0.95, 0.15)
	reflection.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	reflection.scale = Vector3(1.0, 0.55, 1.0)
	reflection.position = Vector3(0.0, 0.010, 0.0)
	if albedo_tex != null:
		reflection.offset = Vector2(0.0, -float(albedo_tex.get_height()) * 0.5)
	return reflection


static func _stable_string_hash(text: String) -> int:
	var acc: int = 5381
	for i: int in range(text.length()):
		acc = ((acc * 33) + text.unicode_at(i)) & 0x7fffffff
	return acc


static func _create_neutral_normal_texture() -> ImageTexture:
	var img: Image = Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 1.0, 1.0))
	return ImageTexture.create_from_image(img)


static func _compute_vertical_normal_tilt(v_norm: float) -> float:
	if v_norm < 0.22:
		return lerpf(0.38, 0.06, v_norm / 0.22)
	if v_norm >= 0.33 and v_norm <= 0.46:
		var shoulder_t: float = (v_norm - 0.33) / 0.13
		return 0.22 * sin(shoulder_t * PI)
	if v_norm > 0.86:
		return lerpf(0.0, -0.10, (v_norm - 0.86) / 0.14)
	return 0.04


static func _get_or_create_shadow_texture() -> ImageTexture:
	if _cached_shadow_texture != null:
		return _cached_shadow_texture

	var img: Image = Image.create_empty(
		SHADOW_TEXTURE_SIZE,
		SHADOW_TEXTURE_SIZE,
		false,
		Image.FORMAT_RGBA8
	)
	var center: float = float(SHADOW_TEXTURE_SIZE - 1) * 0.5
	var max_r: float = float(SHADOW_TEXTURE_SIZE) * 0.48

	for y: int in range(SHADOW_TEXTURE_SIZE):
		for x: int in range(SHADOW_TEXTURE_SIZE):
			var dx: float = (float(x) - center) / max_r
			var dy: float = (float(y) - center) / max_r
			var dist: float = sqrt(dx * dx + dy * dy)
			var falloff: float = clampf(1.0 - dist, 0.0, 1.0)
			var alpha: float = falloff * falloff * SHADOW_CENTER_COLOR.a
			img.set_pixel(
				x,
				y,
				Color(
					SHADOW_CENTER_COLOR.r,
					SHADOW_CENTER_COLOR.g,
					SHADOW_CENTER_COLOR.b,
					alpha
				)
			)

	_cached_shadow_texture = ImageTexture.create_from_image(img)
	return _cached_shadow_texture
