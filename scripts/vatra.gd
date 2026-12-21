class_name Vatra
extends Node3D
## Ватра: відпочинок (лікування, оковита, порох, відродження нечисті) і жертва спокути Січі.

var title := "Ватра"
var lit := false
var light: OmniLight3D
var t := 0.0


func setup(p_title: String, pos: Vector3) -> Vatra:
	title = p_title
	position = pos
	return self


func _ready() -> void:
	add_to_group("vatras")
	var stone := U.mat(Color(0.35, 0.33, 0.3))
	var wood := U.mat(Color(0.25, 0.15, 0.08))
	for i in 8:
		var a := TAU * i / 8.0
		U.mesh(self, U.sphere(0.18, 8), stone, Vector3(cos(a) * 0.6, 0.08, sin(a) * 0.6))
	U.mesh(self, U.cylinder(0.07, 0.07, 1.0, 6), wood, Vector3(0, 0.15, 0), Vector3(0, 30, 80))
	U.mesh(self, U.cylinder(0.07, 0.07, 1.0, 6), wood, Vector3(0, 0.15, 0), Vector3(0, -40, 80))
	# встромлена шабля, як надгробок
	var steel := U.mat(Color(0.6, 0.62, 0.65), Color.BLACK, 0.0, 0.4)
	U.mesh(self, U.box(Vector3(0.03, 1.0, 0.07)), steel, Vector3(0.95, 0.45, -0.2), Vector3(0, 20, 8))
	U.mesh(self, U.box(Vector3(0.18, 0.05, 0.05)), wood, Vector3(0.88, 0.95, -0.2), Vector3(0, 20, 8))

	var fire := CPUParticles3D.new()
	fire.amount = 40
	fire.lifetime = 0.9
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.25
	fire.direction = Vector3.UP
	fire.spread = 15.0
	fire.gravity = Vector3(0, 1.5, 0)
	fire.initial_velocity_min = 0.6
	fire.initial_velocity_max = 1.4
	fire.scale_amount_min = 0.5
	fire.scale_amount_max = 1.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.8, 0.3, 1.0))
	grad.set_color(1, Color(0.8, 0.15, 0.05, 0.0))
	fire.color_ramp = grad
	var quad := QuadMesh.new()
	quad.size = Vector2(0.35, 0.35)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.vertex_color_use_as_albedo = true
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = pm
	fire.mesh = quad
	fire.position.y = 0.2
	add_child(fire)

	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.3)
	light.omni_range = 9.0
	light.light_energy = 2.0
	light.shadow_enabled = true
	light.position.y = 0.9
	add_child(light)


func _process(delta: float) -> void:
	t += delta
	light.light_energy = 2.0 + sin(t * 11.0) * 0.25 + sin(t * 23.0) * 0.15
	var p: Player = Game.player
	if p == null:
		return
	var near := global_position.distance_to(p.global_position) < 2.8 and not p.is_dead()
	if near:
		p.near_vatra = self
		if not lit:
			lit = true
			Game.say("%s розпалена" % title, "info")
	elif p.near_vatra == self:
		p.near_vatra = null
