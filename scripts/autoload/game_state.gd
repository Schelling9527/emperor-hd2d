extends Node

## 全局模拟经营状态管理单例（Autoload: GameState）。

signal state_changed

const MONTHS_PER_YEAR: int = 12
const MIN_POPULARITY: int = 0
const MAX_POPULARITY: int = 100

const BASE_TAX_INCOME: int = 40
const TAX_PER_POPULARITY: int = 2
const BASE_GRAIN_CONSUMPTION: int = 30
const GRAIN_CONSUMPTION_PER_POPULARITY: float = 0.5
const GRAIN_SHORTAGE_POPULARITY_PENALTY: int = 5

var year: int = 1
var month: int = 1
var treasury: int = 1000
var grain: int = 500
var popularity: int = 60


func apply_effects(effects: Dictionary) -> void:
	var delta_treasury: int = _extract_int_effect(effects, "treasury")
	var delta_grain: int = _extract_int_effect(effects, "grain")
	var delta_popularity: int = _extract_int_effect(effects, "popularity")

	treasury = maxi(0, treasury + delta_treasury)
	grain = maxi(0, grain + delta_grain)
	popularity = clampi(popularity + delta_popularity, MIN_POPULARITY, MAX_POPULARITY)

	state_changed.emit()


func next_turn() -> void:
	month += 1
	if month > MONTHS_PER_YEAR:
		month = 1
		year += 1

	var tax_income: int = _calculate_tax_income()
	var grain_consumption: int = _calculate_grain_consumption()

	treasury += tax_income

	if grain < grain_consumption:
		grain = 0
		popularity = clampi(
			popularity - GRAIN_SHORTAGE_POPULARITY_PENALTY,
			MIN_POPULARITY,
			MAX_POPULARITY
		)
	else:
		grain -= grain_consumption

	state_changed.emit()


func _calculate_tax_income() -> int:
	return BASE_TAX_INCOME + popularity * TAX_PER_POPULARITY


func _calculate_grain_consumption() -> int:
	return BASE_GRAIN_CONSUMPTION + floori(float(popularity) * GRAIN_CONSUMPTION_PER_POPULARITY)


func _extract_int_effect(effects: Dictionary, key: String) -> int:
	if not effects.has(key):
		return 0
	var raw_value: Variant = effects[key]
	if raw_value is int:
		return raw_value
	if raw_value is float:
		return roundi(raw_value)
	return 0
