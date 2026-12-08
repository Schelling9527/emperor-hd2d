class_name PixelSpriteFactory
extends RefCounted

## 动态生成 HD-2D 角色像素立绘（16x32）、石砖像素地砖（32x32）与轻烟贴图，无需外部 PNG。

const SPRITE_WIDTH: int = 16
const SPRITE_HEIGHT: int = 32
const DEFAULT_PIXEL_SIZE: float = 0.06
const DEFAULT_VERTICAL_COMPENSATION: float = 1.28
const FLOOR_TILE_SIZE: int = 32
const SMOKE_PUFF_SIZE: int = 16
const ICON_SIZE: int = 16
const MINI_GUARD_WIDTH: int = 12
const MINI_GUARD_HEIGHT: int = 20
const OVERWORLD_SMALL_TILE: int = 16


static func configure_hd2d_sprite(sprite: Sprite3D, texture: ImageTexture) -> void:
	sprite.texture = texture
	sprite.offset = Vector2(0.0, float(SPRITE_HEIGHT) * 0.5)
	sprite.pixel_size = DEFAULT_PIXEL_SIZE
	sprite.scale = Vector3(1.0, DEFAULT_VERTICAL_COMPENSATION, 1.0)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.shaded = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


static func create_emperor_texture() -> ImageTexture:
	var frame_set: HD2DCharacterBuilder.CharacterFrameSet = create_emperor_frame_set()
	return frame_set.albedo_textures[0]


static func create_emperor_frame_set() -> HD2DCharacterBuilder.CharacterFrameSet:
	# 皇帝：深褐红彩色描边 + 冕冠帽檐投影 + 龙袍两侧/下摆体积压暗 + 玉佩肩纹高光 + 2帧微动
	var palette: Dictionary[String, Color] = {
		"K": Color(0.24, 0.08, 0.06, 1.0), # 深褐红描边（非纯黑）
		"H": Color(0.22, 0.14, 0.12, 1.0), # 乌发/暗靴
		"E": Color(0.24, 0.12, 0.10, 1.0), # 双目
		"L": Color(1.00, 0.90, 0.46, 1.0), # 鎏金高光（冕珠、龙肩、玉带扣）
		"G": Color(0.92, 0.72, 0.22, 1.0), # 皇金
		"R": Color(0.68, 0.14, 0.13, 1.0), # 绛红领缘
		"Y": Color(0.90, 0.65, 0.16, 1.0), # 龙袍受光主色
		"D": Color(0.66, 0.42, 0.10, 1.0), # 龙袍两侧与衣褶阴影
		"U": Color(0.46, 0.27, 0.08, 1.0), # 下摆贴靴深影
		"S": Color(0.94, 0.79, 0.65, 1.0), # 肤色受光
		"T": Color(0.75, 0.58, 0.45, 1.0), # 帽檐下额头阴影
		"J": Color(0.30, 0.80, 0.62, 1.0), # 翠玉佩高光
	}

	var frame_0: Array[String] = [
		"................",
		"....GLLLLLLG....",
		"...GKKKKKKKKG...",
		"....KRRRRRRK....",
		"....KGGLLGGK....",
		"....KHHHHHHK....",
		"....KHTTTTHK....",
		"....KSESSESK....",
		"....KSSSSSSK....",
		"....KSSHHSSK....",
		".....KSSSSK.....",
		"...KKKRRRRKKK...",
		"..KDLYGLLGYLDK..",
		"..KDYYYYYYYYDK..",
		".KDDYDYGGYDYDDK.",
		".KDDYDYYYYDYDDK.",
		".KDDYDYLLYDYDDK.",
		".KDDYDYYYYDYDDK.",
		".KTSDGLLLLGDSTK.",
		"..KKKGGJJGGKKK..",
		"...KDYDGGDYDK...",
		"...KDYDGGDYDK...",
		"...KDYDYYDYDK...",
		"...KDYDGGDYDK...",
		"..KDDYDYYDYDDK..",
		"..KDDYDGGDYDDK..",
		"..KRUUUUUUUURK..",
		"..KDDGGGGGGDDK..",
		"..KKKKKKKKKKKK..",
		"....KHHKKHHK....",
		"....KHHKKHHK....",
		"...KKKKKKKKKK...",
	]

	# frame_1：头冠与双肩整体下移 1 像素，腰带以下下摆与朝靴原地不动
	var frame_1: Array[String] = [
		"................",
		"................",
		"....GLLLLLLG....",
		"...GKKKKKKKKG...",
		"....KRRRRRRK....",
		"....KGGLLGGK....",
		"....KHHHHHHK....",
		"....KHTTTTHK....",
		"....KSESSESK....",
		"....KSSSSSSK....",
		"....KSSHHSSK....",
		".....KSSSSK.....",
		"...KKKRRRRKKK...",
		"..KDLYGLLGYLDK..",
		"..KDYYYYYYYYDK..",
		".KDDYDYGGYDYDDK.",
		".KDDYDYYYYDYDDK.",
		".KDDYDYLLYDYDDK.",
		".KTSDGLLLLGDSTK.",
		"..KKKGGJJGGKKK..",
		"...KDYDGGDYDK...",
		"...KDYDGGDYDK...",
		"...KDYDYYDYDK...",
		"...KDYDGGDYDK...",
		"..KDDYDYYDYDDK..",
		"..KDDYDGGDYDDK..",
		"..KRUUUUUUUURK..",
		"..KDDGGGGGGDDK..",
		"..KKKKKKKKKKKK..",
		"....KHHKKHHK....",
		"....KHHKKHHK....",
		"...KKKKKKKKKK...",
	]

	return HD2DCharacterBuilder.build_frame_set([
		_build_image_from_rows(frame_0, palette, SPRITE_WIDTH, SPRITE_HEIGHT),
		_build_image_from_rows(frame_1, palette, SPRITE_WIDTH, SPRITE_HEIGHT),
	])


static func create_civil_official_texture(variant: int = 0) -> ImageTexture:
	var frame_set: HD2DCharacterBuilder.CharacterFrameSet = create_civil_official_frame_set(variant)
	return frame_set.albedo_textures[0]


static func create_civil_official_frame_set(variant: int = 0) -> HD2DCharacterBuilder.CharacterFrameSet:
	# variant 0: 深青官服（深青靛描边）；variant 1: 绯红官服（深绛靛描边）
	var outline_col: Color = Color(0.07, 0.16, 0.22, 1.0)
	var hat_col: Color = Color(0.14, 0.20, 0.26, 1.0)
	var robe_primary: Color = Color(0.17, 0.41, 0.45, 1.0)
	var robe_shadow: Color = Color(0.10, 0.27, 0.32, 1.0)
	var robe_hem_dark: Color = Color(0.07, 0.19, 0.24, 1.0)
	if variant % 2 == 1:
		outline_col = Color(0.22, 0.08, 0.14, 1.0)
		hat_col = Color(0.18, 0.14, 0.20, 1.0)
		robe_primary = Color(0.62, 0.18, 0.19, 1.0)
		robe_shadow = Color(0.42, 0.11, 0.13, 1.0)
		robe_hem_dark = Color(0.30, 0.08, 0.10, 1.0)

	var palette: Dictionary[String, Color] = {
		"K": outline_col,
		"H": hat_col,
		"E": Color(0.18, 0.13, 0.15, 1.0),
		"S": Color(0.92, 0.77, 0.64, 1.0),
		"T": Color(0.73, 0.56, 0.45, 1.0), # 乌纱帽檐下额影
		"O": robe_primary,
		"P": robe_shadow,                  # 官服两侧外缘压暗
		"U": robe_hem_dark,                # 下摆近靴深影
		"G": Color(0.86, 0.68, 0.24, 1.0),
		"L": Color(0.98, 0.90, 0.56, 1.0), # 玉带/补子高光
		"W": Color(0.90, 0.87, 0.78, 1.0),
	}

	var frame_0: Array[String] = [
		"................",
		".....KKKKKK.....",
		"....KHHHHHHK....",
		".KKKHHHHHHHHKKK.",
		".KHHHHHHHHHHHHK.",
		"....KHHHHHHK....",
		"....KHTTTTHK....",
		"....KSESSESK....",
		"....KSSSSSSK....",
		"....KSSHHSSK....",
		".....KSSSSK.....",
		"...KKKWWWWKKK...",
		"..KPOOWWWWOOPK..",
		"..KPOOKWWKOOPK..",
		".KPPPOKWWKOPPPK.",
		".KPPPOGWWGOPPPK.",
		".KPPPOLWWLOPPPK.",
		".KTSPOKKKKOPSTK.",
		".KTSPOGLLGOPSTK.",
		"..KKKGGLLGGKKK..",
		"...KPPOOOOPPK...",
		"...KPOOPOOPOK...",
		"...KPOOPOOPOK...",
		"...KPOOPOOPOK...",
		"..KPPOOPOOPPPK..",
		"..KPPOOPOOPPPK..",
		"..KUUUPPPPUUUK..",
		"..KPWWWWWWWWPK..",
		"..KKKKKKKKKKKK..",
		"....KHHKKHHK....",
		"....KHHKKHHK....",
		"...KKKKKKKKKK...",
	]

	var frame_1: Array[String] = [
		"................",
		"................",
		".....KKKKKK.....",
		"....KHHHHHHK....",
		".KKKHHHHHHHHKKK.",
		".KHHHHHHHHHHHHK.",
		"....KHHHHHHK....",
		"....KHTTTTHK....",
		"....KSESSESK....",
		"....KSSSSSSK....",
		"....KSSHHSSK....",
		".....KSSSSK.....",
		"...KKKWWWWKKK...",
		"..KPOOWWWWOOPK..",
		"..KPOOKWWKOOPK..",
		".KPPPOKWWKOPPPK.",
		".KPPPOGWWGOPPPK.",
		".KPPPOLWWLOPPPK.",
		".KTSPOGLLGOPSTK.",
		"..KKKGGLLGGKKK..",
		"...KPPOOOOPPK...",
		"...KPOOPOOPOK...",
		"...KPOOPOOPOK...",
		"...KPOOPOOPOK...",
		"..KPPOOPOOPPPK..",
		"..KPPOOPOOPPPK..",
		"..KUUUPPPPUUUK..",
		"..KPWWWWWWWWPK..",
		"..KKKKKKKKKKKK..",
		"....KHHKKHHK....",
		"....KHHKKHHK....",
		"...KKKKKKKKKK...",
	]

	return HD2DCharacterBuilder.build_frame_set([
		_build_image_from_rows(frame_0, palette, SPRITE_WIDTH, SPRITE_HEIGHT),
		_build_image_from_rows(frame_1, palette, SPRITE_WIDTH, SPRITE_HEIGHT),
	])


static func create_military_official_texture(variant: int = 0) -> ImageTexture:
	var frame_set: HD2DCharacterBuilder.CharacterFrameSet = create_military_official_frame_set(variant)
	return frame_set.albedo_textures[0]


static func create_military_official_frame_set(variant: int = 0) -> HD2DCharacterBuilder.CharacterFrameSet:
	# variant 0: 玄铁铠甲（深铁褐描边）；variant 1: 古铜铠甲（深铜褐描边）
	var outline_col: Color = Color(0.16, 0.12, 0.11, 1.0)
	var armor_main: Color = Color(0.34, 0.37, 0.42, 1.0)
	var armor_highlight: Color = Color(0.62, 0.66, 0.72, 1.0)
	var armor_dark: Color = Color(0.20, 0.22, 0.27, 1.0)
	var armor_hem_dark: Color = Color(0.14, 0.16, 0.20, 1.0)
	if variant % 2 == 1:
		outline_col = Color(0.22, 0.14, 0.09, 1.0)
		armor_main = Color(0.55, 0.42, 0.25, 1.0)
		armor_highlight = Color(0.80, 0.65, 0.40, 1.0)
		armor_dark = Color(0.35, 0.25, 0.15, 1.0)
		armor_hem_dark = Color(0.25, 0.17, 0.10, 1.0)

	var palette: Dictionary[String, Color] = {
		"K": outline_col,
		"H": Color(0.22, 0.15, 0.13, 1.0),
		"E": Color(0.20, 0.13, 0.11, 1.0),
		"S": Color(0.89, 0.73, 0.59, 1.0),
		"T": Color(0.70, 0.53, 0.42, 1.0), # 头盔檐下阴影
		"A": armor_main,
		"B": armor_highlight,              # 肩甲/胸甲高光
		"D": armor_dark,                   # 甲片两侧压暗
		"U": armor_hem_dark,               # 下摆贴靴深影
		"R": Color(0.70, 0.15, 0.14, 1.0),
		"C": Color(0.46, 0.09, 0.10, 1.0),
		"G": Color(0.88, 0.70, 0.24, 1.0),
		"L": Color(0.99, 0.90, 0.50, 1.0), # 护心镜与腰带高光
	}

	var frame_0: Array[String] = [
		"......KRRK......",
		".....KRRRRK.....",
		".....KGGLLK.....",
		"....KBBBBBBK....",
		"...KDAAAAAADK...",
		"...KAKKKKKKAK...",
		"...KAHTTTTHAK...",
		"...KASESSESAK...",
		"...KASSSSSSAK...",
		"...KASHHHSHAK...",
		"....KKSSSSKK....",
		"..KKRRRRRRRRKK..",
		".KBBBAAAAAABBBK.",
		".KDBABAAAABABDK.",
		".KCDABGLLGBADCK.",
		".KCDADAGGADADCK.",
		".KCDADAAAADADCK.",
		".KCTSAAAAAASCTK.",
		".KCRKGGLLGGKRCK.",
		".KCKDADGGDADKCK.",
		".KCKDADAAADAKCK.",
		".KCKDADGGDADKCK.",
		".KCKDADAAADAKCK.",
		".KCKDADGGDADKCK.",
		".KCKDBAAAABDKCK.",
		".KCKDGGGGGGDKCK.",
		"..KKUUUUUUUUKK..",
		"...KDAAKKAADK...",
		"...KDBK..KBDK...",
		"...KDAK..KADK...",
		"...KDUK..KUDK...",
		"..KKKKK..KKKKK..",
	]

	# frame_1：头盔与肩甲下移 1 像素，下甲与战靴原地不动
	var frame_1: Array[String] = [
		"................",
		"......KRRK......",
		".....KRRRRK.....",
		".....KGGLLK.....",
		"....KBBBBBBK....",
		"...KDAAAAAADK...",
		"...KAKKKKKKAK...",
		"...KAHTTTTHAK...",
		"...KASESSESAK...",
		"...KASSSSSSAK...",
		"...KASHHHSHAK...",
		"....KKSSSSKK....",
		"..KKRRRRRRRRKK..",
		".KBBBAAAAAABBBK.",
		".KDBABAAAABABDK.",
		".KCDABGLLGBADCK.",
		".KCDADAGGADADCK.",
		".KCTSAAAAAASCTK.",
		".KCRKGGLLGGKRCK.",
		".KCKDADGGDADKCK.",
		".KCKDADAAADAKCK.",
		".KCKDADGGDADKCK.",
		".KCKDADAAADAKCK.",
		".KCKDADGGDADKCK.",
		".KCKDBAAAABDKCK.",
		".KCKDGGGGGGDKCK.",
		"..KKUUUUUUUUKK..",
		"...KDAAKKAADK...",
		"...KDBK..KBDK...",
		"...KDAK..KADK...",
		"...KDUK..KUDK...",
		"..KKKKK..KKKKK..",
	]

	return HD2DCharacterBuilder.build_frame_set([
		_build_image_from_rows(frame_0, palette, SPRITE_WIDTH, SPRITE_HEIGHT),
		_build_image_from_rows(frame_1, palette, SPRITE_WIDTH, SPRITE_HEIGHT),
	])


static func create_stone_brick_floor_texture() -> ImageTexture:
	## 动态生成 32x32 灰褐色大殿石砖像素纹理（带工字拼接缝、边缘倒角与细微石纹噪点）。
	var image: Image = Image.create_empty(
		FLOOR_TILE_SIZE,
		FLOOR_TILE_SIZE,
		false,
		Image.FORMAT_RGBA8
	)

	var grout_color: Color = Color(0.24, 0.21, 0.19, 1.0)
	var stone_base: Color = Color(0.44, 0.40, 0.36, 1.0)
	var stone_light: Color = Color(0.50, 0.46, 0.41, 1.0)
	var stone_dark: Color = Color(0.37, 0.34, 0.31, 1.0)
	var bevel_highlight: Color = Color(0.54, 0.50, 0.45, 1.0)
	var bevel_shadow: Color = Color(0.32, 0.29, 0.26, 1.0)

	for y: int in range(FLOOR_TILE_SIZE):
		var is_upper_course: bool = y < 16
		var local_y: int = y if is_upper_course else y - 16
		var x_offset: int = 0 if is_upper_course else 8

		for x: int in range(FLOOR_TILE_SIZE):
			var shifted_x: int = (x + x_offset) % FLOOR_TILE_SIZE
			var local_x: int = shifted_x % 16

			# 砖块拼接灰缝（宽 1 像素）
			if local_y == 0 or local_x == 0:
				image.set_pixel(x, y, grout_color)
				continue

			# 砖块边缘微弱立体高光/暗边
			if local_y == 1 or local_x == 1:
				image.set_pixel(x, y, bevel_highlight)
				continue
			if local_y == 15 or local_x == 15:
				image.set_pixel(x, y, bevel_shadow)
				continue

			# 按砖块编号与像素坐标做确定性灰褐石纹变化
			var tile_id: int = (0 if is_upper_course else 2) + (0 if shifted_x < 16 else 1)
			var grain_hash: int = (x * 17 + y * 31 + tile_id * 13) % 19
			var pixel_color: Color = stone_base
			if tile_id == 1 or tile_id == 2:
				pixel_color = stone_base.lerp(stone_light, 0.35)
			if grain_hash <= 2:
				pixel_color = stone_dark
			elif grain_hash >= 16:
				pixel_color = stone_light

			image.set_pixel(x, y, pixel_color)

	return ImageTexture.create_from_image(image)


static func create_incense_puff_texture() -> ImageTexture:
	## 动态生成 16x16 柔和檀香轻烟粒子贴图。
	var image: Image = Image.create_empty(
		SMOKE_PUFF_SIZE,
		SMOKE_PUFF_SIZE,
		false,
		Image.FORMAT_RGBA8
	)
	var center: Vector2 = Vector2(float(SMOKE_PUFF_SIZE - 1) * 0.5, float(SMOKE_PUFF_SIZE - 1) * 0.5)
	var max_radius: float = float(SMOKE_PUFF_SIZE) * 0.48

	for y: int in range(SMOKE_PUFF_SIZE):
		for x: int in range(SMOKE_PUFF_SIZE):
			var dist: float = Vector2(float(x), float(y)).distance_to(center)
			var t: float = clampf(1.0 - dist / max_radius, 0.0, 1.0)
			var alpha: float = t * t * 0.85
			image.set_pixel(x, y, Color(0.95, 0.96, 0.98, alpha))

	return ImageTexture.create_from_image(image)


static func create_memorial_icon_texture() -> ImageTexture:
	## 动态生成 16x16 高对比度金色奏折感叹号（!）像素气泡图标。
	var palette: Dictionary[String, Color] = {
		"K": Color(0.14, 0.06, 0.04, 1.0),
		"G": Color(0.98, 0.80, 0.24, 1.0),
		"Y": Color(1.00, 0.94, 0.72, 1.0),
		"R": Color(0.84, 0.12, 0.10, 1.0),
		"W": Color(1.00, 1.00, 0.96, 1.0),
	}

	var icon_rows: Array[String] = [
		"....KKKKKKKK....",
		"..KKGGGGGGGGKK..",
		".KGGYYYYYYYYGGK.",
		".KGYWYYRRYYWYGK.",
		"KGYWYYYRRYYYWYGK",
		"KGYYYYYRRYYYYYGK",
		"KGYYYYYRRYYYYYGK",
		"KGYYYYYRRYYYYYGK",
		"KGYYYYYRRYYYYYGK",
		"KGYYYYYYYYYYYYGK",
		".KGYYYYRRYYYYGK.",
		".KGGYYYRRYYYGGK.",
		"..KKGGGGGGGGKK..",
		"....KKKGGKKK....",
		"......KGGK......",
		".......KK.......",
	]

	var image: Image = Image.create_empty(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))

	var row_count: int = mini(ICON_SIZE, icon_rows.size())
	for y: int in range(row_count):
		var row: String = icon_rows[y]
		var col_count: int = mini(ICON_SIZE, row.length())
		for x: int in range(col_count):
			var pixel_code: String = row.substr(x, 1)
			if palette.has(pixel_code):
				var pixel_color: Color = palette[pixel_code]
				image.set_pixel(x, y, pixel_color)

	return ImageTexture.create_from_image(image)


static func create_roof_tile_texture(is_gold: bool = true) -> ImageTexture:
	## 动态生成 16x16 琉璃瓦/灰瓦像素贴图（带纵向瓦垄与横向滴水缝）。
	var image: Image = Image.create_empty(
		OVERWORLD_SMALL_TILE,
		OVERWORLD_SMALL_TILE,
		false,
		Image.FORMAT_RGBA8
	)
	var base_col: Color = Color(0.710, 0.557, 0.239, 1.0) if is_gold else Color(0.32, 0.35, 0.39, 1.0)
	var light_col: Color = base_col.lightened(0.14)
	var dark_col: Color = base_col.darkened(0.24)
	var seam_col: Color = base_col.darkened(0.36)

	for y: int in range(OVERWORLD_SMALL_TILE):
		var is_row_seam: bool = (y % 8 == 7)
		for x: int in range(OVERWORLD_SMALL_TILE):
			var rib_phase: int = x % 4
			var col: Color = base_col
			if rib_phase == 0:
				col = dark_col
			elif rib_phase == 1:
				col = light_col
			if is_row_seam:
				col = col.lerp(seam_col, 0.55)
			image.set_pixel(x, y, col)

	return ImageTexture.create_from_image(image)


static func create_palace_wall_texture() -> ImageTexture:
	## 动态生成 16x16 故宫绛红砖墙像素贴图（#7A2222 沉稳基调）。
	var image: Image = Image.create_empty(
		OVERWORLD_SMALL_TILE,
		OVERWORLD_SMALL_TILE,
		false,
		Image.FORMAT_RGBA8
	)
	var brick_base: Color = Color(0.478, 0.133, 0.133, 1.0)
	var brick_light: Color = Color(0.525, 0.160, 0.152, 1.0)
	var brick_dark: Color = Color(0.415, 0.106, 0.106, 1.0)
	var mortar_col: Color = Color(0.310, 0.088, 0.088, 1.0)

	for y: int in range(OVERWORLD_SMALL_TILE):
		var course: int = floori(float(y) / 4.0)
		var local_y: int = y % 4
		var x_shift: int = 0 if (course % 2 == 0) else 4
		for x: int in range(OVERWORLD_SMALL_TILE):
			var local_x: int = (x + x_shift) % 8
			if local_y == 0 or local_x == 0:
				image.set_pixel(x, y, mortar_col)
				continue
			var h: int = (x * 13 + y * 29 + course * 7) % 11
			var col: Color = brick_base
			if h <= 2:
				col = brick_dark
			elif h >= 9:
				col = brick_light
			image.set_pixel(x, y, col)

	return ImageTexture.create_from_image(image)


static func create_marble_plaza_texture() -> ImageTexture:
	## 动态生成 32x32 暖灰汉白玉广场石板像素贴图（#BEB6A8 沉稳暖灰）。
	var image: Image = Image.create_empty(
		FLOOR_TILE_SIZE,
		FLOOR_TILE_SIZE,
		false,
		Image.FORMAT_RGBA8
	)
	var base_col: Color = Color(0.745, 0.714, 0.659, 1.0)
	var light_col: Color = Color(0.785, 0.755, 0.700, 1.0)
	var dark_col: Color = Color(0.680, 0.650, 0.598, 1.0)
	var grout_col: Color = Color(0.545, 0.515, 0.470, 1.0)

	for y: int in range(FLOOR_TILE_SIZE):
		var ly: int = y % 16
		for x: int in range(FLOOR_TILE_SIZE):
			var lx: int = x % 16
			if lx == 0 or ly == 0:
				image.set_pixel(x, y, grout_col)
				continue
			if lx == 1 or ly == 1:
				image.set_pixel(x, y, light_col)
				continue
			var h: int = (x * 19 + y * 37) % 17
			var col: Color = base_col
			if h <= 2:
				col = dark_col
			elif h >= 14:
				col = light_col
			image.set_pixel(x, y, col)

	return ImageTexture.create_from_image(image)


static func create_yellow_earth_texture() -> ImageTexture:
	## 动态生成 32x32 演武校场夯实黄土像素贴图。
	var image: Image = Image.create_empty(
		FLOOR_TILE_SIZE,
		FLOOR_TILE_SIZE,
		false,
		Image.FORMAT_RGBA8
	)
	var earth_base: Color = Color(0.665, 0.545, 0.340, 1.0)
	var earth_light: Color = Color(0.725, 0.605, 0.395, 1.0)
	var earth_dark: Color = Color(0.575, 0.458, 0.275, 1.0)
	var pebble_col: Color = Color(0.495, 0.395, 0.245, 1.0)

	for y: int in range(FLOOR_TILE_SIZE):
		for x: int in range(FLOOR_TILE_SIZE):
			var h: int = (x * 23 + y * 41 + (x * y) % 13) % 23
			var col: Color = earth_base
			if h <= 1:
				col = pebble_col
			elif h <= 6:
				col = earth_dark
			elif h >= 18:
				col = earth_light
			image.set_pixel(x, y, col)

	return ImageTexture.create_from_image(image)


static func create_mini_guard_texture() -> ImageTexture:
	var frame_set: HD2DCharacterBuilder.CharacterFrameSet = create_mini_guard_frame_set()
	return frame_set.albedo_textures[0]


static func create_mini_guard_frame_set() -> HD2DCharacterBuilder.CharacterFrameSet:
	## 动态生成 12x20 微缩禁军 2 帧像素立绘（深暗红描边 + 盔檐投影 + 两侧压暗 + 肩甲高光）。
	var palette: Dictionary[String, Color] = {
		"K": Color(0.24, 0.07, 0.07, 1.0), # 深暗红描边（非纯黑）
		"R": Color(0.72, 0.16, 0.14, 1.0), # 禁军红袍受光
		"C": Color(0.46, 0.10, 0.10, 1.0), # 红袍外缘/下摆阴影
		"A": Color(0.38, 0.41, 0.46, 1.0), # 玄甲受光
		"B": Color(0.66, 0.70, 0.76, 1.0), # 矛尖/肩甲高光
		"D": Color(0.23, 0.25, 0.30, 1.0), # 甲片/护腿压暗
		"S": Color(0.92, 0.77, 0.63, 1.0), # 肤色
		"T": Color(0.73, 0.56, 0.44, 1.0), # 盔檐下额影
		"E": Color(0.24, 0.11, 0.10, 1.0), # 双目
		"G": Color(0.94, 0.78, 0.30, 1.0), # 金带/护心高光
		"W": Color(0.44, 0.26, 0.15, 1.0), # 矛杆
	}

	var frame_0: Array[String] = [
		".........KB.",
		"....KRK..KB.",
		"...KRRRK.KW.",
		"...KDBDK.KW.",
		"..KABBBAD.W.",
		"..KATTTAD.W.",
		"..KASESAD.W.",
		"...KSSSK.KW.",
		"..KKRRRKKKW.",
		".KBAAAGADKW.",
		".KCAAADACKW.",
		".KCDGSGDCKW.",
		"..KGGGGGKKW.",
		"..KCRRRCC.W.",
		"..KDAKADK.W.",
		"..KDDKDDK.W.",
		"...KK.KK..W.",
		"...KK.KK..W.",
		"..KKK.KKK...",
		"............",
	]

	# frame_1：头盔与双肩下移 1 像素，下摆与靴底原地不动
	var frame_1: Array[String] = [
		".........KB.",
		".........KB.",
		"....KRK..KW.",
		"...KRRRK.KW.",
		"...KDBDK..W.",
		"..KABBBAD.W.",
		"..KATTTAD.W.",
		"..KASESADKW.",
		"...KSSSK.KW.",
		"..KKRRRKKKW.",
		".KBAAAGADKW.",
		".KCDGSGDCKW.",
		"..KGGGGGKKW.",
		"..KCRRRCC.W.",
		"..KDAKADK.W.",
		"..KDDKDDK.W.",
		"...KK.KK..W.",
		"...KK.KK..W.",
		"..KKK.KKK...",
		"............",
	]

	return HD2DCharacterBuilder.build_frame_set([
		_build_image_from_rows(frame_0, palette, MINI_GUARD_WIDTH, MINI_GUARD_HEIGHT),
		_build_image_from_rows(frame_1, palette, MINI_GUARD_WIDTH, MINI_GUARD_HEIGHT),
	])


static func _build_image_from_rows(
	pixel_rows: Array[String],
	palette: Dictionary[String, Color],
	width: int,
	height: int
) -> Image:
	var image: Image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))

	var row_count: int = mini(height, pixel_rows.size())
	for y: int in range(row_count):
		var row: String = pixel_rows[y]
		var col_count: int = mini(width, row.length())
		for x: int in range(col_count):
			var pixel_code: String = row.substr(x, 1)
			if palette.has(pixel_code):
				var pixel_color: Color = palette[pixel_code]
				image.set_pixel(x, y, pixel_color)

	return image
