class_name GameData
extends RefCounted
## 全局配置表：兵种数值 + 七波编排 + 主城血量。
## 改这里就能调数值和出怪节奏，逻辑代码不用动。

## 全局开关：打怪时是否冒伤害数字（设置面板里改）
static var show_damage_numbers := true
## 关卡开关：为 true 时不建波次、不出敌人（关卡 1 用）
static var no_enemies := false

## 主城血量（一段式血条的总量）
const CASTLE_HP := 100.0

## 兵种表：hp / 移速 / 赏金 / 攻城伤害（每秒）/ 受伤倍率 / 贴图 / 显示高度
const UNIT_TYPES := {
	"散兵": {
		"hp": 3.0,
		"speed": 63.0,
		"gold": 5,
		"attack": 1.0,
		"damage_scale": 1.0,
		"tex": "res://assets/enemies/tier1.png",
		"height": 46.0,
	},
	"藤盾兵": {
		"hp": 8.0,
		"speed": 40.0,
		"gold": 15,
		"attack": 2.0,
		"damage_scale": 0.5,   # 受伤害减半
		"tex": "res://assets/enemies/tier2.png",
		"height": 50.0,
	},
	"头目": {
		"hp": 20.0,
		"speed": 30.0,
		"gold": 40,
		"attack": 6.0,
		"damage_scale": 1.0,
		"tex": "res://assets/enemies/tier3.png",
		"height": 54.0,
	},
}

## 七波编排：{兵种名: 数量}
const WAVES := [
	{"散兵": 15},
	{"散兵": 18, "藤盾兵": 3},
	{"散兵": 21, "藤盾兵": 5},
	{"散兵": 24, "藤盾兵": 7},
	{"散兵": 27, "藤盾兵": 8},
	{"散兵": 30, "藤盾兵": 9, "头目": 1},
	{"散兵": 36, "藤盾兵": 12, "头目": 2},
]






