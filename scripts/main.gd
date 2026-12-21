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
var skip_intro := false


func _ready() -> void:
	randomize()
	add_child(World.new().setup(ARENA, ARENA_R))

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

	_spawn_ghosts()
	if not skip_intro:
		await hud.intro([
			"Ти прокинувся на згарищі табору.",
			"Нікого живого. Лише ватра, що не гасне.",
			"Січ на обрії. Йди до неї.",
		])
		Game.say("H — підказки з керування", "info")


func _spawn_ghosts() -> void:
	add_child(Ghost.new().setup("stepan", "Привид Степана", Vector3(5.5, 0, -3.5), -60, [
		"Ти… ти ще ходиш? Ми ж бачили, як ти впав разом з нами.",
		"Тієї ночі ти сидів біля ватри сам. А потім очі твої стали чужими.",
		"Січ? Вона там, на обрії. Та не для тих, хто прийшов із кров'ю на шаблі.",
	]))
	add_child(Ghost.new().setup("omelko", "Привид кашовара Омелька", Vector3(-8.5, 0, -67.5), 150, [
		"П'ять хрестів. Думаєш, ти їх ставив? Ні… їх поставив хтось інший.",
		"Того дня до табору приходив чужинець у хутрі. Просив води. Ти дав.",
		"Пилипко чекає там, де ти його лишив. Він досі кличе тебе батьком.",
		"Коли зламаєш його поставу — не вагайся. Він заслужив на спокій.",
	], 60))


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
	await get_tree().create_timer(0.4).timeout
	await hud.fade_to(0.0, 0.6)
	Game.say("Ти відпочив. Нечисть повернулася.", "info")
	hud.open_menu(vatra.title)
	await hud.menu_closed
	player.end_rest()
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
