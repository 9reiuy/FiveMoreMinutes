extends RefCounted
## One run owns the choice, independently of streamed rooms and presentation nodes.
var scientist_killed := false
var introduction_seen := false
var monitoring_shutter_open := false
var crew_escaped := false
var cart_cleared := false
var bridge_ready := false
var rail_power := false
var reserve_power := false

func restore(data:Dictionary)->void:
	scientist_killed=bool(data.get("scientist_killed",false))
	introduction_seen=bool(data.get("introduction_seen",false))
	monitoring_shutter_open=bool(data.get("monitoring_shutter_open",introduction_seen))
	cart_cleared=bool(data.get("cart_cleared",false))
	bridge_ready=bool(data.get("bridge_ready",false))
	rail_power=bridge_ready or bool(data.get("rail_power",false))
	reserve_power=bool(data.get("reserve_power",false))
	crew_escaped=bool(data.get("crew_escaped",false)) and not scientist_killed

func snapshot()->Dictionary:
	return {"scientist_killed":scientist_killed,"introduction_seen":introduction_seen,
		"monitoring_shutter_open":monitoring_shutter_open,"crew_escaped":crew_escaped,
		"cart_cleared":cart_cleared,"bridge_ready":bridge_ready,
		"rail_power":rail_power,"reserve_power":reserve_power}
