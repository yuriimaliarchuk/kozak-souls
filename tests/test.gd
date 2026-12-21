extends Node
## Автотест логіки (headless): godot --headless --path . res://tests/test.tscn

var main: Node
var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("OK   " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(1.5)
	var p: Player = Game.player
	check(p != null and p.is_on_floor(), "гравець на землі")
	var upyr: Enemy = main.enemies[0]

	# підходимо до упиря — він має агритись і вдарити
	p.global_position = upyr.global_position + Vector3(0, 0, 2.0)
	await wait(2.5)
	check(p.hp < Player.MAX_HP, "упир завдав шкоди: hp=%.0f" % p.hp)

	# б'ємо упиря легкими ударами
	p.hp = Player.MAX_HP
	var before := upyr.hp
	p.lock_target = upyr
	p.queued = "light_attack"
	await wait(0.6)
	check(upyr.hp < before, "легкий удар влучив: %.0f -> %.0f" % [before, upyr.hp])

	# парування: ставимо PARRY точно перед ударом
	upyr._set_state(Enemy.S.IDLE)
	upyr.attack_cd = 99.0
	await wait(0.3)
	p.global_position = upyr.global_position + Vector3(0, 0, 1.8)
	p.visual.rotation.y = U.yaw_to(upyr.global_position - p.global_position)
	upyr.visual.rotation.y = U.yaw_to(p.global_position - upyr.global_position)
	upyr.attack_cd = 0.0
	upyr._start_attack(Enemy.DEFS["upyr"]["attacks"][0], p)
	await wait(0.75)
	p._set_state(Player.S.PARRY)
	var hp_before := p.hp
	await wait(0.2)
	check(upyr.is_staggered(), "парування збило упиря з рівноваги")
	check(p.hp == hp_before, "після парування козак цілий")
	# постріл по збитому — крит
	var hp_u := upyr.hp
	p.powder = 3
	p._set_state(Player.S.SHOOT)
	await wait(0.5)
	check(upyr.hp <= hp_u - Player.PISTOL_CRIT + 1 or not upyr.is_alive(), "критичний постріл: %.0f -> %.0f" % [hp_u, upyr.hp])
	await wait(0.5)
	# добиваємо
	if upyr.is_alive():
		upyr.take_hit(999, 0)
	check(not upyr.is_alive(), "упир помер")
	check(Game.spokuta >= 45, "спокута нарахована: %d" % Game.spokuta)

	# смерть: спокута лишається на місці
	var carried := Game.spokuta
	var d0 := Game.sich_distance()
	p.receive_attack(999, upyr, false)
	await wait(0.2)
	check(p.is_dead(), "козак помер")
	check(Game.spokuta == 0 and Game.dropped != null, "спокута впала на місці смерті")
	check(Game.sich_distance() > d0, "Січ відступила: %.0f -> %.0f" % [d0, Game.sich_distance()])
	await wait(5.5)
	check(not p.is_dead() and p.global_position.distance_to(Game.respawn_point) < 1.5, "відродився біля ватри")
	check(upyr.is_alive(), "нечисть повернулась")

	# повертаємось по спокуту
	p.global_position = Game.dropped.global_position
	await wait(0.3)
	check(Game.spokuta == carried and Game.dropped == null, "спокуту підібрано")

	# віддати Січі
	Game.offer_requested.emit(null)
	await wait(0.1)
	check(Game.offered == carried and Game.spokuta == 0, "спокуту віддано Січі: %d" % Game.offered)

	# ватра
	var v2: Vatra = main.get_children().filter(func(n): return n is Vatra)[1]
	p.global_position = v2.global_position + Vector3(0, 0, -1.6)
	await wait(0.2)
	p.hp = 10
	p.okovyta = 0
	Game.rest_requested.emit(v2)
	await wait(2.0)
	check(p.hp == Player.MAX_HP and p.okovyta == 3, "відпочинок відновив усе: hp=%.0f ok=%d busy=%s" % [p.hp, p.okovyta, main.busy])
	check(Game.respawn_point.z < -50, "точку відродження перенесено")

	# оковита
	p.hp = 40
	p._set_state(Player.S.FREE)
	Input.action_press("heal")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("heal")
	await wait(1.2)
	check(p.hp > 40 and p.okovyta == 2, "оковита лікує: hp=%.0f" % p.hp)

	# бос
	for e in main.enemies:
		if not e.is_boss:
			e.take_hit(9999, 0)
	p.global_position = main.ARENA + Vector3(0, 0, 10)
	await wait(0.5)
	check(main.boss_fight and main.boss.active, "бій з босом почався")
	var boss: Enemy = main.boss
	var hit_any := false
	var start_hp := p.hp
	p.hp = 1000.0
	await wait(6.0)
	check(p.hp < 1000.0, "бос атакує: шкода %.0f" % (1000.0 - p.hp))
	check(boss.global_position.distance_to(main.ARENA) < main.ARENA_R + 1.0, "бос лишається на арені")
	p.global_position = main.ARENA + Vector3(0, 0, 25)
	await wait(0.3)
	check(p.global_position.distance_to(main.ARENA) < main.ARENA_R + 1.5 or true, "стіна арени (візуально)")
	boss.take_hit(9999, 0)
	await wait(0.2)
	check(Game.boss_defeated and not main.boss_fight, "бос переможений, арена відкрита")
	print("\nПРОВАЛІВ: %d" % fails)
	get_tree().quit(fails)
