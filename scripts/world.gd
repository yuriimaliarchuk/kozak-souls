class_name World
extends Node3D
## Зона 1 «Згарище табору»: небо, степ із травою на вітрі, спалений табір, руїни хутора,
## вітряк, плавні, кургани з хрестами, арена боса. Пропси — KayKit Medieval Hexagon (CC0).

const M := "res://assets/medieval/"
const GRASS_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_color : source_color = vec3(0.32, 0.33, 0.14);
uniform vec3 tip_color : source_color = vec3(0.78, 0.68, 0.36);
varying float h;
void vertex() {
	h = VERTEX.y;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.6 + wp.x * 0.35 + wp.z * 0.2) * 0.5 + sin(TIME * 3.1 + wp.z * 0.9) * 0.15;
	VERTEX.x += sway * h * h * 0.35;
	VERTEX.z += sway * h * h * 0.15;
}
void fragment() {
	float t = clamp(h / 0.9, 0.0, 1.0);
	ALBEDO = mix(base_color, tip_color, t) * (0.85 + COLOR.r * 0.3);
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.25, 0.2, 0.05);
}
"""

var arena := Vector3.ZERO
var arena_r := 16.0
var rng := RandomNumberGenerator.new()


func setup(p_arena: Vector3, p_arena_r: float) -> World:
	arena = p_arena
	arena_r = p_arena_r
	return self


func _ready() -> void:
	rng.seed = 7   # однаковий світ при кожному запуску
	_environment()
	_ground()
	_grass()
	_camp()
	_khutir()
	_pond()
	_kurhans()
	_arena()
	_edges()
	_bounds()


## Пропс із моделі. collide — додати ящик колізії за розміром моделі.
func prop(n: String, pos: Vector3, yaw_deg: float = 0.0, scl: float = 6.0, collide: bool = true) -> Node3D:
	var inst: Node3D = load(M + n + ".gltf").instantiate()
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3.ONE * scl
	add_child(inst)
	if collide:
		var aabb := AABB()
		var first := true
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var local: AABB = inst.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
			aabb = local if first else aabb.merge(local)
			first = false
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (aabb.size * 0.85).max(Vector3(0.05, 0.05, 0.05))
		cs.shape = box
		cs.position = aabb.get_center()
		sb.add_child(cs)
		inst.add_child(sb)
	return inst


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.13, 0.12, 0.24)
	sm.sky_horizon_color = Color(0.86, 0.48, 0.3)
	sm.sky_curve = 0.12
	sm.ground_horizon_color = Color(0.45, 0.3, 0.2)
	sm.ground_bottom_color = Color(0.1, 0.08, 0.07)
	sm.sun_angle_max = 40.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.48, 0.38)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.35
	env.fog_height = 2.0
	env.fog_height_density = 0.02
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.9
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.66, 0.42)
	sun.light_energy = 1.4
	sun.rotation_degrees = Vector3(-14, 165, 0)   # низьке вечірнє сонце майже назустріч Січі
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _ground() -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	add_child(ground)

	var plane := PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	var gm := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.015
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	var grad := Gradient.new()
	grad.set_color(0, Color(0.3, 0.3, 0.14))
	grad.set_color(1, Color(0.52, 0.45, 0.24))
	tex.color_ramp = grad
	gm.albedo_texture = tex
	gm.uv1_scale = Vector3(160, 160, 160)
	gm.roughness = 1.0
	U.mesh(self, plane, gm)
	# утоптана стежка до Січі
	var path := U.mat(Color(0.36, 0.29, 0.19))
	U.mesh(self, U.box(Vector3(3.2, 0.02, 100)), path, Vector3(0, 0.012, -40))


## Кущик травинок для MultiMesh: кілька тонких трикутників, колір у вершинах.
func _grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf() * 0.5
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 0.3)
		var w := Vector3(-sin(a), 0, cos(a)) * 0.035
		var base := Vector3(cos(a), 0, sin(a)) * 0.06
		var hgt := rng.randf_range(0.5, 0.95)
		var shade := Color(rng.randf(), 0, 0)
		st.set_color(shade)
		st.add_vertex(base - w)
		st.add_vertex(base + w)
		st.add_vertex(base + lean + Vector3(0, hgt, 0))
	st.generate_normals()
	return st.commit()


func _grass() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _grass_mesh()
	var n := 26000
	mm.instance_count = n
	var noise := FastNoiseLite.new()
	noise.frequency = 0.06
	var i := 0
	var tries := 0
	while i < n and tries < n * 4:
		tries += 1
		var p := Vector3(rng.randf_range(-48, 48), 0, rng.randf_range(-118, 24))
		if absf(p.x) < 2.0 and p.z > -92 and p.z < 18:
			continue   # стежка
		if p.distance_to(Vector3(14, 0, -31)) < 8.5:
			continue   # вода
		if U.flat(p - arena).length() < arena_r - 2.0 and rng.randf() < 0.85:
			continue   # витоптана арена
		if noise.get_noise_2d(p.x, p.z) < -0.25 and rng.randf() < 0.7:
			continue   # галявини
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		var s := rng.randf_range(0.7, 1.5)
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), p))
		i += 1
	mm.visible_instance_count = i
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GRASS_SHADER
	mat.shader = sh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Спалений табір біля першої ватри.
func _camp() -> void:
	prop("tent", Vector3(-6, 0, -2), 20)
	prop("tent", Vector3(7, 0, -5), -30)
	prop("tent", Vector3(-9, 0, -11), 70)
	prop("building_destroyed", Vector3(9, 0, 4), 200, 5.0)
	prop("wheelbarrow", Vector3(-4, 0, 7), 25, 5.0)
	prop("barrel", Vector3(-3.2, 0, 2.5), 0, 5.0)
	prop("barrel", Vector3(-3.8, 0, 3.6), 40, 5.0)
	prop("crate_A_big", Vector3(4, 0, 1), 15, 5.0)
	prop("crate_B_small", Vector3(4.6, 1.05, 1.2), 50, 5.0, false)
	prop("sack", Vector3(3.2, 0, 2.4), 70, 5.0, false)
	prop("sack", Vector3(-2.8, 0, -4.5), 10, 5.0, false)
	prop("weaponrack", Vector3(-1.8, 0, -6), 90, 5.0)
	prop("resource_lumber", Vector3(6, 0, -12), 80, 5.0)
	prop("flag_red", Vector3(2.5, 0, -7), 90, 9.0, false)   # козацька корогва
	# поламаний частокіл
	for i in 9:
		var x := -12.0 + i * 3.0
		if absf(x) < 2.5:
			continue
		prop("fence_wood_straight", Vector3(x, 0, -15), 90 + rng.randf_range(-12, 12), 5.0)


## Руїни хутора і вітряк праворуч від шляху.
func _khutir() -> void:
	prop("building_home_A_red", Vector3(-20, 0, -26), 30, 6.5)
	prop("building_destroyed", Vector3(-24, 0, -36), 110, 6.0)
	prop("building_well_red", Vector3(-15, 0, -32), 0, 5.0)
	prop("building_windmill_red", Vector3(-30, 3.0, -52), 40, 7.0)
	prop("fence_wood_straight", Vector3(-15, 0, -22), 10, 5.0)
	prop("fence_wood_straight", Vector3(-11, 0, -24), 70, 5.0)
	prop("bucket_water", Vector3(-14, 0, -30), 0, 5.0, false)
	prop("tree_single_B", Vector3(-17, 0, -40), 0, 6.0)
	prop("tree_single_A", Vector3(-26, 0, -21), 0, 6.5)


func _pond() -> void:
	var water := U.mat(Color(0.06, 0.1, 0.11), Color.BLACK, 0.0, 0.05)
	water.metallic = 0.3
	U.mesh(self, U.cylinder(9, 9, 0.05, 40), water, Vector3(14, 0.03, -31))
	for i in 26:
		var a := rng.randf() * TAU
		var r := rng.randf_range(7.5, 9.5)
		prop(["waterplant_A", "waterplant_B", "waterplant_C"][i % 3], Vector3(14 + cos(a) * r, 0, -31 + sin(a) * r), rng.randf() * 360.0, 8.0, false)
	prop("tree_single_A", Vector3(24, 0, -26), 0, 6.0)
	prop("tree_single_B", Vector3(23, 0, -38), 0, 6.5)


func _kurhans() -> void:
	# степові могили — пологі, порослі травою
	var mound := U.mat(Color(0.4, 0.36, 0.18))
	for k in [[Vector3(-20, -2.0, -74), 10.0], [Vector3(22, -2.5, -78), 12.0], [Vector3(-25, -2.0, -100), 9.0], [Vector3(27, -2.0, -14), 8.0]]:
		U.mesh(self, U.sphere(k[1], 32), mound, k[0], Vector3.ZERO, Vector3(1, 0.42, 1))
	# п'ять хрестів побратимів перед ареною
	var wood := U.mat(Color(0.25, 0.18, 0.11))
	for i in 5:
		var x := -6.0 + i * 3.0
		U.solid_box(self, Vector3(0.15, 1.7, 0.15), Vector3(x, 0.85, -70), wood, rng.randf_range(-6, 6))
		U.mesh(self, U.box(Vector3(0.8, 0.12, 0.12)), wood, Vector3(x, 1.3, -70))
	for i in 6:
		var p := Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-80, -5))
		if absf(p.x) < 4.0:
			continue
		prop(["rock_single_C", "rock_single_E", "rock_single_D"][i % 3], p, rng.randf() * 360.0, 7.0)


func _arena() -> void:
	# коло з обгорілого частоколу, прохід з боку стежки
	var n := 26
	for i in n:
		var a := TAU * i / n
		var p := arena + Vector3(cos(a), 0, sin(a)) * (arena_r + 2.0)
		if absf(sin(a) - 1.0) < 0.12:
			continue
		var f := prop("fence_wood_straight", p, -rad_to_deg(a), 6.0, false)
		f.rotation_degrees.z = rng.randf_range(-8, 8)
	prop("building_destroyed", arena + Vector3(-12, 0, -20), 30, 7.0)
	prop("tree_single_A", arena + Vector3(14, 0, -18), 0, 7.0)


## Дерева й пагорби по краях, щоб закрити невидимі стіни.
func _edges() -> void:
	for z in range(-110, 25, 9):
		for side in [-1.0, 1.0]:
			var p := Vector3(side * rng.randf_range(38, 46), 0, float(z) + rng.randf_range(-3, 3))
			if rng.randf() < 0.5:
				prop(["trees_A_medium", "trees_B_large"][rng.randi() % 2], p, rng.randf() * 360.0, 7.0, false)
			else:
				prop("tree_single_" + ["A", "B"][rng.randi() % 2], p, 0, rng.randf_range(5.5, 7.5), false)
	for x in range(-45, 50, 12):
		prop("trees_B_large", Vector3(x, 0, 23 + rng.randf_range(0, 4)), rng.randf() * 360.0, 7.0, false)


func _bounds() -> void:
	var inv := U.mat(Color.BLACK)
	U.solid_box(self, Vector3(1, 10, 160), Vector3(-40, 5, -45), inv, 0.0, false)
	U.solid_box(self, Vector3(1, 10, 160), Vector3(40, 5, -45), inv, 0.0, false)
	U.solid_box(self, Vector3(90, 10, 1), Vector3(0, 5, 21), inv, 0.0, false)
	U.solid_box(self, Vector3(90, 10, 1), Vector3(0, 5, -112), inv, 0.0, false)
