extends RefCounted
# Apply after the map's weather/ultra configuration. Local presentation only.
enum Quality { LIGHT, BALANCED, HIGH }

static func apply(camera: Camera3D, world: WorldEnvironment = null,
		quality: int = Quality.BALANCED, indoor: bool = false) -> Environment:
	var env: Environment
	if is_instance_valid(camera) and camera.environment:
		env = camera.environment.duplicate()
	elif is_instance_valid(world) and world.environment:
		env = world.environment.duplicate()
	else:
		env = Environment.new()
	# A sky is needed for credible diffuse/specular lighting. Preserve map HDRI.
	if env.sky == null:
		var sky_material := ProceduralSkyMaterial.new()
		sky_material.sky_top_color = Color("#617a90")
		sky_material.sky_horizon_color = Color("#b9c4cb")
		sky_material.ground_bottom_color = Color("#42474b")
		sky_material.ground_horizon_color = Color("#8c9398")
		var sky := Sky.new()
		sky.sky_material = sky_material
		env.sky = sky
		env.background_mode = Environment.BG_SKY
	var forward: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	var medium: bool = quality >= Quality.BALANCED
	var high: bool = quality >= Quality.HIGH
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55 if indoor else 0.80
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98 if indoor else 0.90
	env.tonemap_white = 1.4
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.87
	env.sdfgi_enabled = forward and high
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.35
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 0.85
	env.sdfgi_read_sky_light = true
	env.ssao_enabled = forward and medium
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.6
	env.ssao_power = 1.35
	env.ssao_detail = 0.5
	env.ssao_sharpness = 0.95
	env.ssr_enabled = forward and high
	env.ssr_max_steps = 48
	env.ssr_depth_tolerance = 0.20
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 1.8
	env.volumetric_fog_enabled = forward and high
	env.volumetric_fog_density = 0.007 if indoor else 0.003
	env.volumetric_fog_albedo = Color("#c6cdd2")
	env.volumetric_fog_anisotropy = 0.25
	env.volumetric_fog_length = 42.0 if indoor else 58.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.85
	# Avoid doubling the map's depth fog and volumetric fog.
	if env.volumetric_fog_enabled:
		env.fog_enabled = false
	env.glow_enabled = forward and medium
	env.glow_intensity = 0.17
	env.glow_strength = 0.80
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# Camera3D.environment overrides WorldEnvironment. Set the active resource.
	if is_instance_valid(world):
		world.environment = env
	if is_instance_valid(camera):
		camera.environment = env
	return env



