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
	var palette: Dictionary[String, Color] = {
		"K": Color(0.10, 0.08, 0.07, 1.0),
		"G": Color(0.95, 0.78, 0.24, 1.0),
		"R": Color(0.72, 0.14, 0.14, 1.0),
		"Y": Color(0.92, 0.68, 0.16, 1.0),
		"D": Color(0.72, 0.48, 0.10, 1.0),
		"S": Color(0.95, 0.80, 0.66, 1.0),
		"H": Color(0.18, 0.14, 0.14, 1.0),
		"J": Color(0.22, 0.72, 0.56, 1.0),
	}

	var pixel_rows: PackedStringArray = PackedStringArray([
		"................",
		"....GGGGGGGG....",
		"...GKKKKKKKKG...",
		"....KRRRRRRK....",
		"....KGGGGGGK....",
		"....KHHHHHHK....",
		"....KHSSSSHK....",
		"....KSKSSKSK....",
		"....KSSSSSSK....",
		"....KSSHHSSK....",
		".....KSSSSK.....",
		"...KKKRRRRKKK...",
		"..KYYYGGGGYYYK..",
		"..KYYYYYYYYYYK..",
		".KYYDYYGGYYDYYK.",
		".KYYDYYYYYYDYYK.",
		".KYYDYYGGYYDYYK.",
		".KYYDYYYYYYDYYK.",
		".KSSDGGGGGGDSSK.",
		"..KKKGGJJGGKKK..",
		"...KYYDGGDYYK...",
		"...KYYDGGDYYK...",
		"...KYYDYYDYYK...",
		"...KYYDGGDYYK...",
		"..KYYYDYYDYYYK..",
		"..KYYYDGGDYYYK..",
		"..KRRDDDDDDRRK..",
		"..KGGGGGGGGGGK..",
		"..KKKKKKKKKKKK..",
		"....KHHKKHHK....",
		"....KHHKKHHK....",
		"...KKKKKKKKKK...",
	])

	return _build_texture_from_rows(pixel_rows, palette)


static func create_civil_official_texture(variant: int = 0) -> ImageTexture:
	# variant 0: 深青官服；variant 1: 绯红官服
	var robe_primary: Color = Color(0.15, 0.38, 0.42, 1.0)
	var robe_shadow: Color = Color(0.09, 0.24, 0.28, 1.0)
	if variant % 2 == 1:
		robe_primary = Color(0.62, 0.17, 0.18, 1.0)
		robe_shadow = Color(0.42, 0.10, 0.11, 1.0)

	var palette: Dictionary[String, Color] = {
		"K": Color(0.09, 0.08, 0.08, 1.0),
		"H": Color(0.16, 0.15, 0.17, 1.0),
		"S": Color(0.93, 0.78, 0.65, 1.0),
		"O": robe_primary,
		"P": robe_shadow,
		"G": Color(0.86, 0.69, 0.25, 1.0),
		"W": Color(0.90, 0.87, 0.78, 1.0),
	}

	var pixel_rows: PackedStringArray = PackedStringArray([
		"................",
		".....KKKKKK.....",
		"....KHHHHHHK....",
		".KKKHHHHHHHHKKK.",
		".KHHHHHHHHHHHHK.",
		"....KHHHHHHK....",
		"....KHSSSSHK....",
		"....KSKSSKSK....",
		"....KSSSSSSK....",
		"....KSSHHSSK....",
		".....KSSSSK.....",
		"...KKKWWWWKKK...",
		"..KOOOWWWWOOOK..",
		"..KOOOKWWKOOOK..",
		".KOOPOKWWKOPOOK.",
		".KOOPOGWWGOPOOK.",
		".KOOPOGWWGOPOOK.",
		".KSSPOKKKKOPSSK.",
		".KSSPOGGGGOPSSK.",
		"..KKKGGGGGGKKK..",
		"...KOOPOOPOOK...",
		"...KOOPOOPOOK...",
		"...KOOPOOPOOK...",
		"...KOOPOOPOOK...",
		"..KOOOPOOPOOOK..",
		"..KOOOPOOPOOOK..",
		"..KPPPOOOOPPPK..",
		"..KWWWWWWWWWWK..",
		"..KKKKKKKKKKKK..",
		"....KHHKKHHK....",
		"....KHHKKHHK....",
		"...KKKKKKKKKK...",
	])

	return _build_texture_from_rows(pixel_rows, palette)


static func create_military_official_texture(variant: int = 0) -> ImageTexture:
	# variant 0: 玄铁铠甲；variant 1: 古铜铠甲
	var armor_main: Color = Color(0.32, 0.35, 0.40, 1.0)
	var armor_highlight: Color = Color(0.54, 0.58, 0.64, 1.0)
	var armor_dark: Color = Color(0.18, 0.20, 0.24, 1.0)
	if variant % 2 == 1:
		armor_main = Color(0.54, 0.41, 0.24, 1.0)
		armor_highlight = Color(0.75, 0.60, 0.36, 1.0)
		armor_dark = Color(0.33, 0.24, 0.14, 1.0)

	var palette: Dictionary[String, Color] = {
		"K": Color(0.09, 0.07, 0.07, 1.0),
		"H": Color(0.17, 0.13, 0.12, 1.0),
		"S": Color(0.90, 0.74, 0.60, 1.0),
		"A": armor_main,
		"B": armor_highlight,
		"D": armor_dark,
		"R": Color(0.74, 0.14, 0.14, 1.0),
		"C": Color(0.52, 0.09, 0.10, 1.0),
		"G": Color(0.90, 0.72, 0.24, 1.0),
	}

	var pixel_rows: PackedStringArray = PackedStringArray([
		"......KRRK......",
		".....KRRRRK.....",
		".....KGGGGK.....",
		"....KBBBBBBK....",
		"...KAAAAAAAAK...",
		"...KAKKKKKKAK...",
		"...KAHSSSSHAK...",
		"...KASKSSKSAK...",
		"...KASSSSSSAK...",
		"...KASHHHSHAK...",
		"....KKSSSSKK....",
		"..KKRRRRRRRRKK..",
		".KBBBAAAAAABBBK.",
		".KAAABAAAABAAAK.",
		".KRABAGGGGABARK.",
		".KRAADAGGADAARK.",
		".KRAADAAAADAARK.",
		".KRSSAAAAAASSRK.",
		".KRRKGGGGGGKRRK.",
		".KRKAADGGDAAKRK.",
		".KRKADAAAADAKRK.",
		".KCKADAGGADAKCK.",
		".KCKADAAAADAKCK.",
		".KCKADAGGADAKCK.",
		".KCKBBAAAABBKCK.",
		".KCKGGGGGGGGKCK.",
		"..KKDDDDDDDDKK..",
		"...KAAAKKAAAK...",
		"...KBBK..KBBK...",
		"...KAAK..KAAK...",
		"...KDDK..KDDK...",
		"..KKKKK..KKKKK..",
	])

	return _build_texture_from_rows(pixel_rows, palette)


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


static func _build_texture_from_rows(
	pixel_rows: PackedStringArray,
	palette: Dictionary[String, Color]
) -> ImageTexture:
	var image: Image = Image.create_empty(SPRITE_WIDTH, SPRITE_HEIGHT, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))

	var row_count: int = mini(SPRITE_HEIGHT, pixel_rows.size())
	for y: int in range(row_count):
		var row: String = pixel_rows[y]
		var col_count: int = mini(SPRITE_WIDTH, row.length())
		for x: int in range(col_count):
			var pixel_code: String = row.substr(x, 1)
			if palette.has(pixel_code):
				var pixel_color: Color = palette[pixel_code]
				image.set_pixel(x, y, pixel_color)

	return ImageTexture.create_from_image(image)
