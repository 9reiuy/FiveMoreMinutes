extends RefCounted
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
## Animate the imported cannon and six-port launcher, without modifying the GLB.
var model: Node3D
var barrel: Node3D
var cannon: Node3D
var turret: Node3D
var upper_body: Node3D
var pod: Node3D
var pod_base: Node3D
var barrel_rest := Vector3.ZERO
var pod_rest := Vector3.ZERO
var base_rest := Vector3.ZERO
var lid_rest := Vector3.ZERO
var lid_open := 0.0
var recoil := 0.0
var rack_kick := 0.0
var elevation := 0.0
var raise_launcher := false
var relax_cannon := true
var tail_hinges: Array[Node3D] = []
var cooling_fins: Node3D
var tail_open := 0.

func configure(visual: Node3D) -> void:
	model=visual
	barrel=model.find_child("Howitzer_Pitch_Mesh",true,false) as Node3D
	cannon=model.find_child("Howitzer_Pitch",true,false) as Node3D
	turret=model.find_child("Howitzer_Yaw",true,false) as Node3D
	upper_body=model.find_child("UpperBody",true,false) as Node3D
	pod=model.find_child("MissilePod_Pitch",true,false) as Node3D
	pod_base=model.find_child("MissilePod_Base",true,false) as Node3D
	barrel_rest=barrel.position
	pod_rest=pod.rotation
	base_rest=pod_base.position
	lid_rest=upper_body.position
	_build_tail_vent()

func _build_tail_vent() -> void:
	var vent := Node3D.new()
	vent.name = "TailCoolingLouvre"
	upper_body.add_child(vent)
	vent.position = Vector3(0,.69,-1.35)
	vent.rotation.x = -.48
	var steel := M.metal(Color("4d565e"),.68)
	var grille := M.metal(Color("1e292e"),.84)
	M.box(vent,"Recess",Vector3(.91,.046,.54),Vector3.ZERO,grille)
	cooling_fins = Node3D.new()
	cooling_fins.name = "HeatExchanger"
	vent.add_child(cooling_fins)
	var hot := M.metal(Color("f3be72"), .72, false)
	hot.emission_enabled = true
	hot.emission = Color("ff9c44")
	hot.emission_energy_multiplier = 2.3
	for i in 6:
		M.box(cooling_fins,"Fin%d"%i,Vector3(.78,.027,.037),Vector3(0,.030,-.21+i*.084),hot)
	for side: float in [-1.,1.]:
		var hinge := Node3D.new()
		vent.add_child(hinge)
		hinge.position = Vector3(side*.45,.065,0)
		M.box(hinge,"Armour",Vector3(.444,.044,.52),Vector3(-side*.223,0,0),steel)
		tail_hinges.append(hinge)
	for part: MeshInstance3D in vent.find_children("*","MeshInstance3D",true,false):
		(part.mesh as PrimitiveMesh).material = part.material_override
		part.material_override = null
	set_tail_open(0.)

func set_tail_open(amount: float) -> void:
	tail_open = clampf(amount,0.,1.)
	tail_hinges[0].rotation.z = 1.18*tail_open
	tail_hinges[1].rotation.z = -1.18*tail_open
	cooling_fins.visible = tail_open>.025

func advance(delta: float) -> void:
	recoil=move_toward(recoil,0,delta*1.35)
	rack_kick=move_toward(rack_kick,0,delta*1.8)
	elevation=move_toward(elevation,1. if raise_launcher else 0.,delta*4.2)
	if relax_cannon:turret.rotation.y=lerp_angle(turret.rotation.y,0.,1.-exp(-delta*9.))
	_apply()

func _apply() -> void:
	upper_body.position=lid_rest+Vector3.UP*(.88*lid_open)
	barrel.position=barrel_rest-Vector3(0,0,recoil)
	pod.rotation=pod_rest+Vector3(-deg_to_rad(68.)*elevation-rack_kick*.14,0,0)
	pod_base.position=base_rest+Vector3.UP*(elevation*.15-rack_kick*.025)

func fire_cannon() -> void:
	recoil=.36
	_apply()

func fire_port(index: int) -> Vector3:
	rack_kick=.2
	_apply()
	# The emissive tube mouths in the original atlas mesh form three columns,
	# two rows. These are their actual coordinates in the pitch pivot space.
	var column:=index%3
	var row:=floori(float(index)/3.)
	return pod.to_global(Vector3(-.20+column*.20,.064-row*.128,.610))

func cannon_muzzle() -> Vector3:
	# Imported barrel mesh is rotated 90 degrees about X; its +Y tip is +Z.
	return barrel.to_global(Vector3(0,1.885,0))

func aim_cannon(at: Vector3) -> void:
	relax_cannon=false
	var local:Vector3=(turret.get_parent() as Node3D).to_local(at)-turret.position
	turret.rotation.y=atan2(local.x,local.z)

func launch_direction() -> Vector3:
	return pod.global_basis.z.normalized()

func open_lid(progress: float) -> void:
	lid_open=smoothstep(0.,1.,progress)
	_apply()

func reset() -> void:
	set_tail_open(0.)
	raise_launcher=false
	elevation=0
	recoil=0
	rack_kick=0
	lid_open=0
	turret.rotation.y=0
	relax_cannon=true
	_apply()
