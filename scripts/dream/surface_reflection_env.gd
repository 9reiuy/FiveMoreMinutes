extends RefCounted
## Provides dark, mood-matched specular IBL skies so metallic, beveled, glazed,
## and wet surfaces reflect believable directional radiance without brightening
## diffuse ambient shadows or changing pure-black BG_COLOR cutouts.

static var _skies: Dictionary = {}


static func sky_for(profile: String = "industrial") -> Sky:
	if _skies.has(profile):
		return _skies[profile]
	var mat := ProceduralSkyMaterial.new()
	mat.sun_angle_max = 0.0
	mat.sun_curve = 0.01
	mat.use_debanding = true
	match profile:
		"tutorial":
			mat.sky_top_color = Color(0.11, 0.16, 0.20)
			mat.sky_horizon_color = Color(0.28, 0.32, 0.30)
			mat.sky_curve = 0.24
			mat.ground_bottom_color = Color(0.03, 0.05, 0.06)
			mat.ground_horizon_color = Color(0.14, 0.17, 0.18)
			mat.ground_curve = 0.20
			mat.energy_multiplier = 0.72
		"reception":
			mat.sky_top_color = Color(0.24, 0.22, 0.19)
			mat.sky_horizon_color = Color(0.36, 0.32, 0.28)
			mat.sky_curve = 0.28
			mat.ground_bottom_color = Color(0.08, 0.04, 0.05)
			mat.ground_horizon_color = Color(0.18, 0.15, 0.14)
			mat.ground_curve = 0.22
			mat.energy_multiplier = 0.78
		"bedroom":
			mat.sky_top_color = Color(0.08, 0.12, 0.20)
			mat.sky_horizon_color = Color(0.22, 0.27, 0.38)
			mat.sky_curve = 0.24
			mat.ground_bottom_color = Color(0.03, 0.04, 0.06)
			mat.ground_horizon_color = Color(0.10, 0.13, 0.18)
			mat.ground_curve = 0.22
			mat.energy_multiplier = 0.74
		"night_city":
			mat.sky_top_color = Color(0.09, 0.13, 0.22)
			mat.sky_horizon_color = Color(0.32, 0.29, 0.36)
			mat.sky_curve = 0.26
			mat.ground_bottom_color = Color(0.07, 0.08, 0.11)
			mat.ground_horizon_color = Color(0.22, 0.20, 0.24)
			mat.ground_curve = 0.22
			mat.energy_multiplier = 0.92
		"office":
			mat.sky_top_color = Color(0.11, 0.14, 0.20)
			mat.sky_horizon_color = Color(0.26, 0.30, 0.36)
			mat.sky_curve = 0.26
			mat.ground_bottom_color = Color(0.04, 0.05, 0.06)
			mat.ground_horizon_color = Color(0.13, 0.15, 0.19)
			mat.ground_curve = 0.20
			mat.energy_multiplier = 0.62
		_: # industrial / garage / warehouse / lift / upper dock
			mat.sky_top_color = Color(0.09, 0.13, 0.17)
			mat.sky_horizon_color = Color(0.27, 0.31, 0.33)
			mat.sky_curve = 0.24
			mat.ground_bottom_color = Color(0.04, 0.05, 0.06)
			mat.ground_horizon_color = Color(0.14, 0.16, 0.17)
			mat.ground_curve = 0.22
			mat.energy_multiplier = 0.76
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_skies[profile] = sky
	return sky


## Equips specular IBL without altering BG_COLOR or diffuse ambient darkness.
static func apply(env: Environment, profile: String = "industrial") -> void:
	if env == null:
		return
	if env.sky == null:
		env.sky = sky_for(profile)
	# Keep diffuse ambient strictly controlled by the scene's own color/energy.
	if env.background_mode != Environment.BG_SKY:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
