class_name EndingPopup
extends Control

## 独立胜负结局结算弹窗：展示庙号/定性、在位时长、最终国力与史官评语，支持一键重新登基。

signal restart_requested

const VICTORY_TITLE_COLOR: Color = Color(0.56, 0.37, 0.08, 1.0)
const VICTORY_BADGE_COLOR: Color = Color(0.48, 0.31, 0.07, 1.0)
const DEFEAT_TITLE_COLOR: Color = Color(0.56, 0.11, 0.10, 1.0)
const DEFEAT_BADGE_COLOR: Color = Color(0.50, 0.12, 0.10, 1.0)

@onready var category_label: Label = %CategoryLabel
@onready var title_label: Label = %TitleLabel
@onready var badge_label: Label = %BadgeLabel
@onready var duration_label: Label = %DurationLabel
@onready var final_treasury_label: Label = %FinalTreasuryLabel
@onready var final_grain_label: Label = %FinalGrainLabel
@onready var final_popularity_label: Label = %FinalPopularityLabel
@onready var epilogue_label: Label = %EpilogueLabel
@onready var restart_button: Button = %RestartButton

var _fade_tween: Tween


func _ready() -> void:
	restart_button.pressed.connect(_on_restart_button_pressed)
	visible = false


func open_ending(ending_data: Dictionary) -> void:
	var is_victory: bool = bool(ending_data.get("is_victory", false))
	var title_text: String = str(ending_data.get("title", "大统终章"))
	var badge_text: String = str(ending_data.get("badge", "史官定论"))
	var duration_text: String = str(ending_data.get("reign_duration", "在位 1 月"))
	var epilogue_text: String = str(ending_data.get("epilogue", "王朝兴衰，自有后人评说。"))
	var final_treasury: int = _to_int(ending_data.get("treasury", GameState.treasury))
	var final_grain: int = _to_int(ending_data.get("grain", GameState.grain))
	var final_popularity: int = _to_int(ending_data.get("popularity", GameState.popularity))

	category_label.text = "【盛世青史 · 御极满载】" if is_victory else "【大统倾颓 · 史官录鉴】"
	title_label.text = title_text
	badge_label.text = badge_text
	duration_label.text = duration_text
	epilogue_label.text = epilogue_text

	final_treasury_label.text = "最终国库\n%d" % final_treasury
	final_grain_label.text = "最终粮草\n%d" % final_grain
	final_popularity_label.text = "最终民心\n%d" % final_popularity

	var title_color: Color = VICTORY_TITLE_COLOR if is_victory else DEFEAT_TITLE_COLOR
	var badge_color: Color = VICTORY_BADGE_COLOR if is_victory else DEFEAT_BADGE_COLOR
	title_label.add_theme_color_override("font_color", title_color)
	badge_label.add_theme_color_override("font_color", badge_color)
	category_label.add_theme_color_override("font_color", badge_color)

	visible = true
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _fade_tween != null and _fade_tween.is_running():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0, 0.22)


func close_ending() -> void:
	if _fade_tween != null and _fade_tween.is_running():
		_fade_tween.kill()
	visible = false


func _on_restart_button_pressed() -> void:
	restart_requested.emit()


func _to_int(value: Variant) -> int:
	if value is int:
		return value
	if value is float:
		return roundi(value)
	return 0
