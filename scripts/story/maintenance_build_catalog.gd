extends RefCounted
## Chapter upgrades. The id is also the saved choice. The preview and application use the same amount.

const TITLE := "MAINT / 模块维护"
const PROMPT := "设备自检：就绪   /   链路：同步\n选择一项改装；本章生效，重试保留。"
const BUILDS := {
	"damage": {
		"text": "握持稳定器    伤害 %.2f → %.2f 倍", "amount": 1.15,
		"stat": &"acquired_damage_multiplier", "apply": &"apply_damage_upgrade",
	},
	"tempo": {
		"text": "循环供能器    攻速 %.2f → %.2f 倍", "amount": 1.15,
		"stat": &"acquired_attack_speed_multiplier", "apply": &"apply_attack_speed_upgrade",
	},
	"range": {
		"text": "光学校准镜    射程加成 +%d → +%d", "amount": 64.0, "additive": true,
		"stat": &"acquired_range_pixels", "apply": &"apply_range_upgrade",
	},
}


static func choices_for(player: Node) -> Array:
	var choices := []
	for id: String in BUILDS:
		var build: Dictionary = BUILDS[id]
		var current := float(player.get(build.stat))
		var values := [current, current * float(build.amount)]
		if build.get("additive", false):
			values = [roundi(current), roundi(current + float(build.amount))]
		choices.append([id, build.text % values])
	return choices


static func apply(player: Node, id: String) -> bool:
	if not BUILDS.has(id):
		return false
	var build: Dictionary = BUILDS[id]
	player.call(build.apply, build.amount)
	return true
