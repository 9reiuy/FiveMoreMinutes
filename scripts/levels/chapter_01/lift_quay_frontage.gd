extends RefCounted
## The locked canal has warehouses on two banks. The nearer row sits below the
## lift's sightline and moves past the stores across the lock as the car climbs.

const CITY := preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const ART := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const PIPE_PATH := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const FOUNDATION_TOP := -193.3

static func build(city: Node3D) -> void:
	var concrete := CITY._solid(81., CITY.Finish.CONCRETE)
	concrete.set_shader_parameter(&"night_shelter", .84)
	concrete.set_shader_parameter(&"maintenance_wear", .65)
	var zinc := CITY._solid(41., CITY.Finish.ZINC)
	zinc.set_shader_parameter(&"roof_finish", 1.07)
	zinc.set_shader_parameter(&"night_shelter", .61)
	zinc.set_shader_parameter(&"maintenance_wear", .83)
	var tar := CITY._solid(60., CITY.Finish.BITUMEN)
	tar.set_shader_parameter(&"roof_finish", .84)
	tar.set_shader_parameter(&"night_shelter", .78)
	tar.set_shader_parameter(&"maintenance_wear", .73)
	var store_windows := CITY._street_glass(21., .69, 2)
	store_windows.set_shader_parameter(&"window_power", .125)
	store_windows.set_shader_parameter(&"night_shelter", .80)
	var office_windows := CITY._street_glass(64., .66, 1)
	office_windows.set_shader_parameter(&"window_power", .16)
	office_windows.set_shader_parameter(&"night_shelter", .77)
	var channel_blue := Color("78c8cf")
	var service_amber := Color("e6b076")
	var blue_lens := CITY._lamp(channel_blue, .48)
	var amber_lens := CITY._lamp(service_amber, .43)
	var foundations := ART.MeshBuilder.new()
	foundations.box(concrete, Vector3(32.5, FOUNDATION_TOP - 9., 59.6), Vector3(135., 18., 60.6))
	CITY._mesh(city, &"LockForebankFoundation", foundations).set_meta(&"lock_front_foundation", true)
	_cable_stores(city, concrete, zinc, tar, store_windows, blue_lens, channel_blue)
	_meter_house(city, concrete, zinc, tar, office_windows, amber_lens, service_amber)
	_repair_roof(city, zinc, tar, amber_lens, service_amber)

static func _cable_stores(city: Node3D, wall: Material, cap: Material, trim: Material,
		windows: Material, lens: Material, light_col: Color) -> void:
	var store := CITY.Tower.new()
	var plot := Vector2(12.6, 11.0)
	store.section(Vector2.ZERO, plot, .66, FOUNDATION_TOP - .12, wall)
	store.section(Vector2.ZERO, plot, .66, -47.5, wall)
	store.section(Vector2.ZERO, plot, .66, -18.7, windows)
	store.section(Vector2.ZERO, plot, .66, -16.05, trim)
	store.section(Vector2.ZERO, plot + Vector2(.28, .32), .72, -15.55, cap)
	store.close(Vector2.ZERO, cap)
	var roof := store.frame
	# Three north-light sheds occupy the roof. Their end walls close the
	# folds and the raised seams run downhill to the gutters.
	for bay in 3:
		var rear := -4.74 + float(bay) * 3.16
		var base := -15.54
		var crown := -13.94 - float(bay % 2) * .29
		var peak := rear + 2.48
		var front := rear + 3.14
		var low_left := Vector3(-5.73, base, rear)
		var low_right := Vector3(5.73, base, rear)
		var peak_left := Vector3(-5.73, crown, peak)
		var peak_right := Vector3(5.73, crown, peak)
		var front_left := Vector3(-5.73, base, front)
		var front_right := Vector3(5.73, base, front)
		roof.quad(cap, low_left, low_right, peak_right, peak_left, Vector3(0., peak-rear, base-crown))
		roof.quad(trim, peak_left, peak_right, front_right, front_left, Vector3(0., front-peak, crown-base))
		roof._tri(wall, low_left, peak_left, front_left, Vector3.LEFT, Vector2.INF, Vector2.INF, Vector2.INF)
		roof._tri(wall, low_right, peak_right, front_right, Vector3.RIGHT, Vector2.INF, Vector2.INF, Vector2.INF)
		for x: float in [-5.4, -2.7, 0., 2.7, 5.4]:
			roof.bar(trim, Vector3(x, base+.065, rear+.06), Vector3(x, crown+.065, peak), .11)
		if bay != 1:
			# Only the two end sheds have service channels. Their lenses sit in
			# the steep roof cheeks and leave the structural ribs visible above.
			var channel_y := lerpf(crown, base, .32)
			var channel_z := lerpf(peak, front, .32)
			roof.box(trim, Vector3(-2.4, channel_y, channel_z+.055), Vector3(5.45, .30, .29))
			roof.box(lens, Vector3(-4.12, channel_y, channel_z+.225), Vector3(1.73, .125, .12))
			roof.box(lens, Vector3(-2.45, channel_y, channel_z+.225), Vector3(1.39, .125, .12))
			roof.box(lens, Vector3(-.93, channel_y, channel_z+.225), Vector3(1.01, .125, .12))
	roof.box(trim, Vector3(0., -15.38, 5.07), Vector3(11.9, .31, .57))
	roof.box(wall, Vector3(4.5, -18.17, 5.69), Vector3(2.1, .30, .44))
	roof.box(lens, Vector3(4.5, -18.30, 5.70), Vector3(1.78, .09, .29))
	# The exhausts rise from wall-mounted filter boxes beside the loading bay.
	# Roof elbows seat in flashings, so the ducts clear the shed folds and lights.
	for x: float in [2.12, 2.96]:
		roof.box(trim, Vector3(x, -18.84, 5.68), Vector3(.68, .71, .50))
		for y: float in [-17.36, -15.13]:
			roof.box(trim, Vector3(x, y, 5.70), Vector3(.59, .21, .55))
		roof.box(trim, Vector3(x, -14.52, 3.19), Vector3(.67, .48, .76))
		_bent_pipe(roof, cap, PackedVector3Array([
			Vector3(x, -18.68, 5.85), Vector3(x, -13.32, 5.85),
			Vector3(x, -13.32, 3.19), Vector3(x, -14.69, 3.19)
		]), .22)
	var building := _install(city, &"LockCableStores", roof, Vector3(12.25, 0., 72.1), -4.)
	CITY.LIGHT._wash(building, &"CableDoorDownlight", Vector3(4.5, -18.41, 5.90),
		Vector3(3.9, -25.2, 5.39), light_col, 3.4, 11., 38., .21, true)
	# Rake the next shed at a shallow angle so the standing seams cast short shadows.
	CITY.LIGHT._wash(building, &"NorthLightRoofWash", Vector3(-2.45, -14.452, -1.71),
		Vector3(-2.7, -14.94, -.65), light_col, 1.6, 4.0, 34., .34, true)

static func _meter_house(city: Node3D, wall: Material, metal: Material, roof: Material,
		windows: Material, lens: Material, light_col: Color) -> void:
	var house := CITY.Tower.new()
	var plot := Vector2(11.1, 9.7)
	var upper := Vector2(7.45, 7.3)
	var set_back := Vector2(-.81, -.89)
	house.section(Vector2.ZERO, plot, .65, FOUNDATION_TOP - .12, wall)
	house.section(Vector2.ZERO, plot, .65, -43., wall)
	house.section(Vector2.ZERO, plot, .65, -21.8, windows)
	house.section(Vector2.ZERO, plot, .65, -20.3, wall)
	house.section(Vector2.ZERO, plot + Vector2(.34, .33), .71, -19.75, metal)
	house.section(Vector2.ZERO, plot + Vector2(.34, .33), .71, -18.85, metal)
	house.section(set_back, upper, .6, -18.8, roof)
	house.section(set_back, upper, .6, -13.55, windows)
	house.section(set_back, upper + Vector2(.24, .32), .67, -12.86, metal)
	house.close(set_back, roof)
	var f := house.frame
	f.box(wall, Vector3(-2.08, -12.1, -2.45), Vector3(3.8, 1.54, 2.52))
	f.box(metal, Vector3(-2.08, -11.24, -2.45), Vector3(4.1, .21, 2.77))
	f.box(roof, Vector3(0., -18.59, 4.65), Vector3(10.3, .50, .26))
	f.box(roof, Vector3(5.39, -18.59, .18), Vector3(.27, .50, 8.66))
	for x: float in [-2.99, -1.31, .37]:
		f.box(wall, Vector3(x, -18.13, 3.28), Vector3(1.01, 1.34, 1.33))
		f.box(metal, Vector3(x, -17.43, 3.28), Vector3(1.14, .22, 1.51))
	f.box(wall, Vector3(-3.7, -15.4, 3.0), Vector3(1.8, .35, .49))
	f.box(lens, Vector3(-3.7, -15.53, 3.05), Vector3(1.55, .09, .33))
	# A broken line marks the outer roof walk. The channel is screwed into the
	# coping, with an opaque lip that cuts the glare toward the street below.
	f.box(metal, Vector3(2.53, -18.315, 4.65), Vector3(4.0, .07, .19))
	for x: float in [1.11, 2.54, 3.97]:
		f.box(lens, Vector3(x, -18.271, 4.65), Vector3(.95, .038, .10))
	# Shielded west-facing lamp above the gap to the neighbouring cable sheds.
	f.box(wall, Vector3(-4.63, -13.29, 1.44), Vector3(.39, .44, 1.48))
	f.box(lens, Vector3(-4.837, -13.34, 1.44), Vector3(.105, .15, 1.18))
	# A cable control cabinet occupies the small flat upper roof. Its conduit
	# turns over the eave into a junction box beside the lower access walk.
	f.box(wall, Vector3(1.32, -12.78, -.91), Vector3(2.38, .23, 2.8))
	f.box(roof, Vector3(1.32, -12.10, -.91), Vector3(2.19, 1.25, 2.58))
	f.box(metal, Vector3(1.32, -11.43, -.91), Vector3(2.42, .19, 2.81))
	for x: float in [.69, 1.28, 1.87]:
		f.box(metal, Vector3(x, -12.06, .411), Vector3(.39, .85, .085))
	f.box(roof, Vector3(1.72, -14.11, 2.91), Vector3(.71, .91, .42))
	for z: float in [1.06, 2.38]:
		f.box(roof, Vector3(1.72, -12.73, z), Vector3(.45, .28, .27))
	_bent_pipe(f, metal, PackedVector3Array([
		Vector3(1.72, -12.49, .36), Vector3(1.72, -12.49, 3.06),
		Vector3(1.72, -14.11, 3.06)
	]), .15)
	f.box(roof, Vector3(3.91, -18.80, 2.24), Vector3(1.18, .24, 2.95))
	for slat in 5:
		f.box(metal, Vector3(3.91, -18.661, 1.16 + float(slat) * .53), Vector3(1.10, .059, .25))
	var building := _install(city, &"LockMeterHouse", f, Vector3(27., 0., 70.5), 4.)
	CITY.LIGHT._wash(building, &"InstrumentDoorDownlight", Vector3(-3.72, -15.63, 3.24),
		Vector3(-3.2, -19.4, 4.42), light_col, 3.1, 8.6, 42., .20, true)
	CITY.LIGHT._wash(building, &"CableGapCrosslight", Vector3(-4.906, -13.34, 1.44),
		Vector3(-10.19, -15.06, 3.47), light_col, 8.5, 9.8, 26., .48, true)

static func _repair_roof(city: Node3D, metal: Material, trim: Material, lens: Material, light_col: Color) -> void:
	var workshop := city.get_node_or_null(^"ForequayRepairWorks") as Node3D
	if workshop == null:
		return
	# The lens sits on a bolted stanchion behind the roof lip. It remains within
	# the original workshop footprint and grazes one pitch while the other stays dark.
	var rack := ART.MeshBuilder.new()
	rack.box(trim, Vector3(3.24, -19.11, 5.91), Vector3(.58, 1.14, .56))
	rack.box(trim, Vector3(3.24, -18.62, 5.83), Vector3(1.46, .29, .62))
	rack.box(lens, Vector3(3.24, -18.62, 5.485), Vector3(1.20, .16, .12))
	# Replacement panels follow the existing shed pitch. The upper seam
	# overlaps the patch so its edge catches the original maintenance light.
	for panel: Rect2 in [Rect2(2.42, 2.76, 1.56, 1.50), Rect2(4.26, 3.54, 1.22, .88)]:
		var back := -15.77 - (panel.position.y + .42) * .53 + .042
		var front := -15.77 - (panel.end.y + .42) * .53 + .042
		var a := Vector3(panel.position.x, back, panel.position.y)
		var b := Vector3(panel.end.x, back, panel.position.y)
		var c := Vector3(panel.end.x, front, panel.end.y)
		var d := Vector3(panel.position.x, front, panel.end.y)
		rack.quad(trim, a, b, c, d, Vector3(0., 1., .53))
		var tuck := Vector3.DOWN * .065
		rack.quad(trim, d, c, c + tuck, d + tuck, Vector3.BACK)
		rack.quad(trim, a, d, d + tuck, a + tuck, Vector3.LEFT)
		rack.quad(trim, c, b, b + tuck, c + tuck, Vector3.RIGHT)
		rack.bar(metal, a + Vector3.UP * .021, b + Vector3.UP * .021, .105)
	# One repair bay has its extraction elbow and cowl out on the eave apron.
	# Its stand and flashing stay on the workshop roof behind the parapet.
	rack.box(trim, Vector3(6.02, -19.51, 5.18), Vector3(.90, .38, .96))
	rack.box(trim, Vector3(6.02, -18.94, 5.18), Vector3(.46, .80, .54))
	rack.box(trim, Vector3(6.02, -18.50, 4.57), Vector3(.76, .51, .42))
	_bent_pipe(rack, metal, PackedVector3Array([
		Vector3(6.02, -18.50, 4.52), Vector3(6.02, -18.50, 5.18),
		Vector3(6.02, -16.85, 5.18)
	]), .27)
	rack.cylinder(trim, Vector3(6.02, -17.22, 5.18), .35, .20)
	rack.cylinder(metal, Vector3(6.02, -16.88, 5.18), .44, .15)
	CITY._mesh(workshop, &"RepairBayLantern", rack)
	CITY.LIGHT._wash(workshop, &"RepairRoofWash", Vector3(3.24, -18.62, 5.405),
		Vector3(3.98, -17.58, 3.21), light_col, 5.7, 6.1, 36., .18, true)

static func _bent_pipe(frame: ART.MeshBuilder, finish: Material, points: PackedVector3Array, radius: float) -> void:
	const SIDES := 8
	var run := PIPE_PATH._rounded_run(points, radius)
	var tangent: Vector3 = run.axes[0]
	var radial := tangent.cross(Vector3.UP if absf(tangent.y) < .91 else Vector3.RIGHT).normalized()
	var previous_ring := PackedVector3Array()
	var distance := 0.0
	for index in run.points.size():
		var center: Vector3 = run.points[index]
		var axis: Vector3 = run.axes[index]
		radial = Quaternion(tangent, axis) * radial
		tangent = axis
		var around := axis.cross(radial)
		var mitre: Vector3 = run.mitres[index]
		var normal_to_mitre := mitre.normalized()
		var ring := PackedVector3Array()
		for side in SIDES:
			var angle := TAU * float(side) / SIDES
			var direction := radial * cos(angle) + around * sin(angle)
			ring.append(center + radius * (direction + mitre * direction.dot(normal_to_mitre)))
		if index > 0:
			var last_center: Vector3 = run.points[index - 1]
			var last_distance := distance
			distance += last_center.distance_to(center)
			for side in SIDES:
				var next := (side + 1) % SIDES
				var outward := ring[side] + ring[next] - center * 2.0
				var u := TAU * radius * float(side) / SIDES
				var v := TAU * radius * float(side + 1) / SIDES
				frame.quad(finish, previous_ring[side], previous_ring[next], ring[next], ring[side], outward,
					Vector2(u, last_distance), Vector2(v, last_distance), Vector2(v, distance), Vector2(u, distance))
		if index == 0 or index == run.points.size() - 1:
			var outward := -axis if index == 0 else axis
			for side in SIDES:
				frame._tri(finish, center, ring[side], ring[(side + 1) % SIDES], outward,
					Vector2.INF, Vector2.INF, Vector2.INF)
		previous_ring = ring

static func _install(city: Node3D, label: StringName, frame: ART.MeshBuilder,
		at: Vector3, yaw: float) -> MeshInstance3D:
	var building := CITY._mesh(city, label, frame, at, yaw)
	building.set_meta(&"lock_front_infill", true)
	building.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return building
