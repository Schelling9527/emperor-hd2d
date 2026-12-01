class_name PixelSpriteFactory
extends RefCounted

## 动态生成 16x32 HD-2D 角色像素立绘贴图（皇帝、文官、武官），无需外部 PNG 资源。

const SPRITE_WIDTH: int = 16
const SPRITE_HEIGHT: int = 32
const DEFAULT_PIXEL_SIZE: float = 0.06


static func configure_hd2d_sprite(sprite: Sprite3D, texture: ImageTexture) -> void:
	sprite.texture = texture
	sprite.offset = Vector2(0.0, float(SPRITE_HEIGHT) * 0.5)
	sprite.pixel_size = DEFAULT_PIXEL_SIZE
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
