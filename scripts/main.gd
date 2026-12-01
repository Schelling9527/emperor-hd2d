extends Node3D

## HD-2D 金銮殿主场景控制器：生成角色像素立牌占位图并驱动 HUD 状态刷新。

const SPRITE_WIDTH: int = 16
const SPRITE_HEIGHT: int = 32

@onready var emperor_sprite: Sprite3D = $EmperorSprite
@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var next_turn_button: Button = $HUD/NextTurnButton


func _ready() -> void:
	_setup_emperor_sprite()
	next_turn_button.pressed.connect(_on_next_turn_button_pressed)
	GameState.state_changed.connect(_on_game_state_changed)
	_refresh_hud()


func _exit_tree() -> void:
	if is_instance_valid(GameState) and GameState.state_changed.is_connected(_on_game_state_changed):
		GameState.state_changed.disconnect(_on_game_state_changed)


func _setup_emperor_sprite() -> void:
	emperor_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	emperor_sprite.shaded = true
	emperor_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	emperor_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	emperor_sprite.texture = _create_emperor_placeholder_texture()


func _create_emperor_placeholder_texture() -> ImageTexture:
	var image: Image = Image.create_empty(SPRITE_WIDTH, SPRITE_HEIGHT, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))

	var palette: Dictionary[String, Color] = {
		"K": Color(0.12, 0.09, 0.08, 1.0),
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

	for y: int in range(SPRITE_HEIGHT):
		var row: String = pixel_rows[y]
		for x: int in range(SPRITE_WIDTH):
			var pixel_code: String = row.substr(x, 1)
			if palette.has(pixel_code):
				var pixel_color: Color = palette[pixel_code]
				image.set_pixel(x, y, pixel_color)

	return ImageTexture.create_from_image(image)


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
