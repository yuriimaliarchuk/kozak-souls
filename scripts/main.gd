extends Node3D
## Зона 1 «Згарище табору»: грейбокс локації, ватри, вороги, арена боса, смерть і відродження.

const ARENA := Vector3(0, 0, -88)
const ARENA_R := 16.0

var player: Player
var hud: Hud
var sich: Sich
var enemies: Array[Enemy] = []
var boss: Enemy
var boss_fight := false
var arena_wall: Node3D
var busy := false   # іде затемнення (смерть / відпочинок)


func _ready() -> void:
	randomize()
	_build_environment()
	_build_ground()
	_build_camp()
	_build_bounds()

	var v1 := Vatra.new().setup("Ватра на згарищі", Vector3(0, 0, 4))
	add_child(v1)
	var v2 := Vatra.new().setup("Ватра біля курганів", Vector3(-3, 0, -62))
	add_child(v2)

	_spawn("upyr", Vector3(-4, 0, -18), PI)
	_spawn("drowner", Vector3(9, 0, -26), PI * 0.8)
	_spawn("drowner", Vector3(13, 0, -29), PI)
	_spawn("upyr", Vector3(-9, 0, -35), PI * 1.2)
	_spawn("drowner", Vector3(15, 0, -36), PI)
	_spawn("upyr", Vector3(4, 0, -47), PI)
	_spawn("drowner", Vector3(-13, 0, -49), PI)
	_spawn("upyr", Vector3(7, 0, -56), PI * 0.9)
	boss = _spawn("pylypko", ARENA, 0.0)
	boss.died.connect(_on_boss_died)

	player = Player.new()
	player.position = Game.respawn_point
	add_child(player)

	sich = Sich.new()
	add_child(sich)

	hud = Hud.new()
	add_child(hud)

	Game.player_died.connect(_on_player_died)
	Game.rest_requested.connect(_on_rest)
	Game.offer_requested.connect(_on_offer)

	await get_tree().create_timer(1.0).timeout
	Game.say("Січ на обрії. Йди до неї.", "info")


func _spawn(kind: String, pos: Vector3, yaw: float) -> Enemy:
	var e := Enemy.new().setup(kind, pos, yaw)
	add_child(e)
	enemies.append(e)
	return e


func _physics_process(_delta: float) -> void:
	if busy or player.is_dead():
		return
	# вхід на арену боса
	if not boss_fight and not Game.boss_defeated:
		if U.flat(player.global_position - ARENA).length() < ARENA_R - 1.5:
			_start_boss_fight()


# --- Бос ---------------------------------------------------------------------

func _start_boss_fight() -> void:
	boss_fight = true
	boss.active = true
	hud.show_boss(boss)
	Game.say("Він стоїть там, де ти його лишив.", "info")
	arena_wall = Node3D.new()
	add_child(arena_wall)
	var fog := U.mat(Color(0.8, 0.75, 0.9, 0.18), Color(0.6, 0.55, 0.8), 0.6)
	fog.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fog.cull_mode = BaseMaterial3D.CULL_DISABLED
	U.mesh(arena_wall, U.cylinder(ARENA_R + 0.5, ARENA_R + 0.5, 8.0, 48), fog, ARENA + Vector3(0, 4, 0))
	var n := 36
	for i in n:
		var a := TAU * i / n
		var pos := ARENA + Vector3(cos(a), 0, sin(a)) * (ARENA_R + 0.8)
		U.solid_box(arena_wall, Vector3(3.2, 8, 0.6), pos + Vector3(0, 4, 0), fog, -rad_to_deg(a) + 90.0, false)


func _end_boss_fight() -> void:
	boss_fight = false
	hud.hide_boss()
	if arena_wall:
		arena_wall.queue_free()
		arena_wall = null


func _on_boss_died(_e: Enemy) -> void:
	Game.boss_defeated = true
	_end_boss_fight()
	Game.say("ПРОКЛЯТТЯ ОСЛАБЛО", "big")
	await get_tree().create_timer(4.5).timeout
	Game.say("Спогад: та ніч. Кров на твоїй шаблі.\nЙого кров. Пилипко кликав тебе батьком.", "memory")


# --- Смерть, відпочинок, жертва ----------------------------------------------

func _on_player_died(pos: Vector3) -> void:
	busy = true
	if Game.dropped and is_instance_valid(Game.dropped):
		Game.dropped.queue_free()
		Game.dropped = null
		await get_tree().create_timer(0.8).timeout
		Game.say("Спокуту, що лежала на місці смерті, втрачено", "bad")
	if Game.spokuta > 0:
		var drop := SpokutaDrop.new().setup(Game.spokuta, pos)
		add_child(drop)
		Game.dropped = drop
		Game.spokuta = 0
		Game.spokuta_changed.emit()
	Game.say("ТЕБЕ ВБИТО", "big")
	await get_tree().create_timer(3.0).timeout
	await hud.fade_to(1.0, 0.8)
	_end_boss_fight()
	_reset_world()
	player.respawn(Game.respawn_point)
	await get_tree().create_timer(0.4).timeout
	await hud.fade_to(0.0, 0.8)
	Game.say("Прокляття повертає тебе до ватри. Січ відступила.", "info")
	busy = false


func _on_rest(vatra: Node) -> void:
	if busy:
		return
	busy = true
	player.start_rest()
	await hud.fade_to(1.0, 0.6)
	Game.respawn_point = vatra.global_position + Vector3(0, 0, -1.6)
	player.refill()
	_reset_world()
	await get_tree().create_timer(0.5).timeout
	await hud.fade_to(0.0, 0.6)
	player.end_rest()
	Game.say("Ти відпочив біля ватри. Нечисть повернулася.", "info")
	busy = false


func _on_offer(_vatra: Node) -> void:
	if Game.spokuta <= 0:
		Game.say("Тобі нічого віддати", "bad")
		return
	var n := Game.offer_all()
	Game.say("Ти віддав %d спокути. Січ стала ближче." % n, "info")


func _reset_world() -> void:
	for e in enemies:
		e.reset_enemy()


# --- Світ (грейбокс) ---------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.16, 0.14, 0.26)
	sm.sky_horizon_color = Color(0.85, 0.5, 0.32)
	sm.ground_horizon_color = Color(0.5, 0.35, 0.25)
	sm.ground_bottom_color = Color(0.12, 0.1, 0.08)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.5, 0.42)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.72, 0.5)
	sun.light_energy = 1.2
	sun.rotation_degrees = Vector3(-18, 160, 0)   # низьке вечірнє сонце
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)


func _build_ground() -> void:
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
	noise.frequency = 0.02
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	var grad := Gradient.new()
	grad.set_color(0, Color(0.36, 0.34, 0.18))
	grad.set_color(1, Color(0.55, 0.48, 0.26))
	tex.color_ramp = grad
	gm.albedo_texture = tex
	gm.uv1_scale = Vector3(200, 200, 200)
	gm.roughness = 1.0
	U.mesh(self, plane, gm)

	# висока трава степу
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = U.box(Vector3(0.04, 0.7, 0.04))
	mm.instance_count = 4000
	for i in mm.instance_count:
		var p := Vector3(randf_range(-45, 45), 0.3, randf_range(-115, 25))
		if absf(p.x) < 2.5:
			p.x += 5.0 * signf(p.x + 0.01)   # стежка
		var b := Basis(Vector3.UP, randf() * TAU).rotated(Vector3(1, 0, 0), randf_range(-0.25, 0.25))
		var s := randf_range(0.6, 1.4)
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(1, s, 1)), p))
		mm.set_instance_color(i, Color(0.4, 0.42, 0.22).lerp(Color(0.6, 0.55, 0.32), randf()))
	var grass_mat := StandardMaterial3D.new()
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.roughness = 1.0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

	# стежка
	var path := U.mat(Color(0.33, 0.27, 0.18))
	U.mesh(self, U.box(Vector3(3.5, 0.02, 120)), path, Vector3(0, 0.01, -45))


func _build_camp() -> void:
	var charred := U.mat(Color(0.1, 0.09, 0.08))
	var canvas := U.mat(Color(0.4, 0.36, 0.3))
	var wood := U.mat(Color(0.28, 0.2, 0.12))
	var stone := U.mat(Color(0.4, 0.38, 0.35))
	var water := U.mat(Color(0.08, 0.12, 0.12), Color.BLACK, 0.0, 0.05)

	# згорілі намети
	for t in [[Vector3(-6, 0, -3), 20.0, true], [Vector3(6, 0, -6), -15.0, false], [Vector3(-8, 0, -10), 70.0, true], [Vector3(7, 0, 2), 40.0, false]]:
		var prism := PrismMesh.new()
		prism.size = Vector3(3.2, 2.4, 4.0)
		U.mesh(self, prism, charred if t[2] else canvas, t[0] + Vector3(0, 1.2, 0), Vector3(0, t[1], 0))
	# вози
	U.solid_box(self, Vector3(1.6, 1.0, 3.2), Vector3(-4, 0.5, 6), wood, 25.0)
	U.solid_box(self, Vector3(1.6, 1.0, 3.2), Vector3(5, 0.5, -12), charred, -40.0)
	U.solid_box(self, Vector3(1.6, 1.0, 3.2), Vector3(-10, 0.5, -24), wood, 80.0)
	# залишки частоколу
	for i in 14:
		var x := -12.0 + i * 1.9
		if absf(x) < 3.0:
			continue
		var h := randf_range(1.2, 3.2)
		U.solid_cylinder(self, 0.18, h, Vector3(x, h * 0.5, -14), charred, Vector3(randf_range(-12, 12), 0, randf_range(-12, 12)))
	# плавні: темна вода з очеретом
	U.mesh(self, U.cylinder(9, 9, 0.05, 32), water, Vector3(14, 0.03, -31))
	for i in 40:
		var a := randf() * TAU
		var r := randf_range(8, 10.5)
		U.mesh(self, U.cylinder(0.03, 0.03, 2.0, 4), U.mat(Color(0.3, 0.35, 0.15)), Vector3(14 + cos(a) * r, 1.0, -31 + sin(a) * r), Vector3(randf_range(-10, 10), 0, randf_range(-10, 10)))
	# камені
	for i in 25:
		var p := Vector3(randf_range(-30, 30), 0, randf_range(-70, 10))
		if absf(p.x) < 4.0:
			continue
		var s := randf_range(0.5, 1.4)
		U.solid_box(self, Vector3(s * 1.4, s, s * 1.2), p + Vector3(0, s * 0.4, 0), stone, randf() * 360.0)
	# кургани і хрести побратимів перед ареною
	for k in [[Vector3(-18, 0, -70), 9.0], [Vector3(20, 0, -76), 11.0], [Vector3(-22, 0, -98), 8.0]]:
		U.mesh(self, U.sphere(k[1], 24), U.mat(Color(0.42, 0.38, 0.2)), k[0], Vector3.ZERO, Vector3(1, 0.35, 1))
	for i in 5:
		var x := -6.0 + i * 3.0
		U.mesh(self, U.box(Vector3(0.15, 1.6, 0.15)), wood, Vector3(x, 0.8, -70))
		U.mesh(self, U.box(Vector3(0.8, 0.12, 0.12)), wood, Vector3(x, 1.25, -70))
	# арена: коло з обгорілих кілків
	for i in 24:
		var a := TAU * i / 24.0
		if absf(sin(a) - 1.0) < 0.1:
			continue
		U.mesh(self, U.cylinder(0.15, 0.2, 2.5, 6), charred, ARENA + Vector3(cos(a), 0, sin(a)) * (ARENA_R + 2.0) + Vector3(0, 1.25, 0))


func _build_bounds() -> void:
	var inv := U.mat(Color.BLACK)
	U.solid_box(self, Vector3(1, 10, 160), Vector3(-42, 5, -45), inv, 0.0, false)
	U.solid_box(self, Vector3(1, 10, 160), Vector3(42, 5, -45), inv, 0.0, false)
	U.solid_box(self, Vector3(90, 10, 1), Vector3(0, 5, 22), inv, 0.0, false)
	U.solid_box(self, Vector3(90, 10, 1), Vector3(0, 5, -112), inv, 0.0, false)
