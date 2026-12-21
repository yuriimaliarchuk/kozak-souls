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

func face_each_other(p: Player, e: Enemy, dist: float) -> void:
	p.global_position = e.global_position + Vector3(0, 0, dist)
	p.velocity = Vector3.ZERO
	p.visual.rotation.y = U.yaw_to(e.global_position - p.global_position)
	e.visual.rotation.y = U.yaw_to(p.global_position - e.global_position)

## Запускає атаку ворога і ставить козака в блок за lead секунд до першого удару.
func attack_into_guard(p: Player, e: Enemy, attack_idx: int, lead: float) -> void:
	e.attack_cd = 99.0
	e._set_state(Enemy.S.CHASE)
	var a: Dictionary = e.def["attacks"][attack_idx]
	e._start_attack(a)
	var first: float = float(a["hits"][0]["t"]) * e.tempo
	await wait(first - lead)
	Input.action_press("guard")
	p._start_guard()
	await wait(lead + 0.1)

func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	main.skip_intro = true
	add_child(main)
	await wait(1.5)
	var p: Player = Game.player
	check(p != null and p.is_on_floor(), "козак на землі")
	check(p.model.anim.is_playing(), "анімація козака грає: %s" % p.model.current)
	var upyr: Enemy = main.enemies[0]

	# упир прокидається й б'є
	face_each_other(p, upyr, 2.0)
	await wait(3.0)
	check(p.hp < p.max_hp, "упир прокинувся і вдарив: hp=%.0f" % p.hp)

	# удар шаблею
	p.refill()
	p._to_free()
	upyr.attack_cd = 99.0
	upyr._set_state(Enemy.S.CHASE)
	var before := upyr.hp
	face_each_other(p, upyr, 1.8)
	p.queued = "light_attack"
	await wait(0.4)
	check(upyr.hp < before, "удар шаблею влучив: %.0f -> %.0f" % [before, upyr.hp])
	await wait(0.6)

	# ПАРУВАННЯ: блок за 0.1 с до удару
	p.refill()
	upyr.posture = 0.0
	face_each_other(p, upyr, 1.8)
	await attack_into_guard(p, upyr, 0, 0.1)
	check(p.hp == p.max_hp, "парування: козак цілий")
	check(upyr.posture > 20.0, "парування: постава упиря зросла до %.0f" % upyr.posture)
	Input.action_release("guard")
	p._to_free()
	await wait(1.0)

	# БЛОК: тримаємо давно
	p.refill()
	upyr.posture = 0.0
	upyr._set_state(Enemy.S.CHASE)
	face_each_other(p, upyr, 1.8)
	await attack_into_guard(p, upyr, 0, 0.6)
	check(p.hp == p.max_hp and p.posture > 15.0, "блок: здоров'я ціле, постава козака %.0f" % p.posture)
	Input.action_release("guard")
	p._to_free()
	await wait(1.0)

	# НЕБЕЗПЕЧНИЙ удар не блокується
	p.refill()
	upyr._set_state(Enemy.S.CHASE)
	face_each_other(p, upyr, 1.8)
	await attack_into_guard(p, upyr, 2, 0.1)
	check(p.hp < p.max_hp, "червоний удар пробиває блок: hp=%.0f" % p.hp)
	Input.action_release("guard")
	p._to_free()
	await wait(1.2)

	# червоні удари: не поспіль і не частіше раз на 6 с
	var cnt := 0
	var prev := false
	var twice := false
	for i in 200:
		upyr.perilous_cd = 0.0
		var a: Dictionary = upyr._pick_attack(1.5)
		var per: bool = a["kind"] == "perilous"
		upyr.last_perilous = per
		if per:
			cnt += 1
			if prev:
				twice = true
		prev = per
	check(not twice and cnt < 50, "червоні удари рідко (%d зі 200) і не поспіль" % cnt)
	upyr.last_perilous = false

	# зламати поставу і добити
	p.refill()
	upyr._set_state(Enemy.S.CHASE)
	upyr._add_posture(999.0)
	check(upyr.can_be_deathblown(), "постава упиря зламана")
	face_each_other(p, upyr, 2.0)
	p._to_free()
	p.queued = "light_attack"
	await wait(0.1)
	check(p.state == Player.S.DEATHBLOW, "почався смертельний удар")
	await wait(1.2)
	check(not upyr.is_alive() or upyr.state == Enemy.S.DEAD, "упир добитий")
	check(Game.spokuta >= 45, "спокута: %d" % Game.spokuta)

	# ПЕРЕХОПЛЕННЯ уколу потопельника
	var dr: Enemy = main.enemies[1]
	dr.active = true
	face_each_other(p, dr, 5.0)
	p.refill()
	p._to_free()
	dr.attack_cd = 99.0
	dr._set_state(Enemy.S.CHASE)
	dr._start_attack(dr.def["attacks"][1])
	await wait(0.5)
	p._start_dodge((dr.global_position - p.global_position).normalized() * Vector3(1, 0, 1))
	await wait(0.4)
	check(dr.posture >= 30.0 or dr.can_be_deathblown(), "перехоплення: постава потопельника %.0f" % dr.posture)
	check(p.hp == p.max_hp, "перехоплення: козак цілий")
	dr.take_hit(999, 0)
	await wait(0.1)
	p._to_free()
	p.queued = "light_attack"
	await wait(1.3)

	# смерть і спокута
	var carried := Game.spokuta
	var d0 := Game.sich_distance()
	p.receive_attack(999, 0, dr, "perilous")
	await wait(0.2)
	check(p.is_dead(), "козак загинув")
	check(Game.spokuta == 0 and Game.dropped != null, "спокута лишилась на місці смерті")
	check(Game.sich_distance() > d0, "Січ відступила")
	await wait(5.5)
	check(not p.is_dead() and p.global_position.distance_to(Game.respawn_point) < 1.5, "відродився біля ватри")
	check(main.enemies[0].is_alive(), "нечисть повернулась")
	p.global_position = Game.dropped.global_position
	await wait(0.3)
	check(Game.spokuta == carried, "спокуту підібрано")
	Game.offer_requested.emit(null)
	await wait(0.1)
	check(Game.offered == carried, "спокуту віддано Січі")

	# ватра — безпечне місце: нечисть відступає
	var chaser: Enemy = main.enemies[0]
	chaser.reset_enemy()
	p.global_position = chaser.global_position + Vector3(0, 0, 3)
	await wait(2.0)
	check(chaser.state in [Enemy.S.CHASE, Enemy.S.ATTACK, Enemy.S.RECOVER], "упир погнався")
	var v1: Vatra = main.get_children().filter(func(n): return n is Vatra)[0]
	p.global_position = v1.global_position + Vector3(0, 0, -1.6)
	p.refill()
	var hp_safe := p.hp
	await wait(4.0)
	check(chaser.state == Enemy.S.RETURN or chaser.state == Enemy.S.IDLE, "біля ватри упир відступив (стан %d)" % chaser.state)
	check(p.hp == hp_safe, "біля ватри козака не чіпають")

	# ватра і оковита
	var v2: Vatra = main.get_children().filter(func(n): return n is Vatra)[1]
	p.global_position = v2.global_position + Vector3(0, 0, -1.6)
	await wait(0.2)
	p.hp = 10
	p.okovyta = 0
	Game.rest_requested.emit(v2)
	await wait(2.0)
	check(p.hp == p.max_hp and p.okovyta == 3, "відпочинок відновив усе")
	check(main.hud.menu_open, "меню ватри відкрилось")
	Game.spokuta = 500
	main.hud.menu_choose("hp")
	main.hud.menu_choose("flask")
	main.hud.menu_choose("str")
	check(p.max_hp == 115.0 and p.okovyta_max == 4 and Game.dmg_mult() > 1.1, "прокачка: hp %.0f, ковтків %d" % [p.max_hp, p.okovyta_max])
	check(Game.spokuta == 500 - 80 * 3, "спокуту списано: %d" % Game.spokuta)
	main.hud.menu_choose("leave")
	await wait(0.1)
	check(p.state == Player.S.FREE, "встав від ватри")
	p.hp = 40
	Input.action_press("heal")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("heal")
	await wait(1.3)
	check(p.hp > 40 and p.okovyta == p.okovyta_max - 1, "оковита лікує: hp=%.0f" % p.hp)

	# привид Омелька
	var gh: Ghost = main.get_children().filter(func(n): return n is Ghost and n.id == "omelko")[0]
	var sp0 := Game.spokuta
	p.global_position = gh.global_position + Vector3(1.5, 0, 0)
	await wait(0.2)
	gh._talk()
	await wait(4.2 * 4 + 0.5)
	check(Game.talked.has("omelko") and Game.spokuta == sp0 + 60, "привид розповів і дав спокуту")

	# БОС: дві позначки смертельного удару
	for e in main.enemies:
		if not e.is_boss and e.is_alive():
			e._die()
	var boss: Enemy = main.boss
	p.global_position = main.ARENA + Vector3(0, 0, 10)
	await wait(0.5)
	check(main.boss_fight and boss.active, "бій з босом почався")
	p.hp = 1000.0
	await wait(5.0)
	check(p.hp < 1000.0, "бос атакує: шкода %.0f" % (1000.0 - p.hp))
	# постріл збиває зі стрибка
	boss._set_state(Enemy.S.CHASE)
	boss.global_position = p.global_position + Vector3(0, 0, -8)
	boss._start_attack(boss.def["attacks"][4])
	await wait(0.85)
	boss.take_shot()
	check(boss.state == Enemy.S.KNOCKDOWN or boss.can_be_deathblown(), "постріл збив боса зі стрибка")
	await wait(0.3)
	boss._add_posture(999.0)
	face_each_other(p, boss, 2.0)
	p._to_free()
	p.queued = "light_attack"
	await wait(1.3)
	check(boss.is_alive() and boss.phase == 2 and boss.hp == boss.max_hp, "перший смертельний удар — друга фаза")
	boss.hp = 0.0
	boss._enter_broken(true)
	face_each_other(p, boss, 2.0)
	p._to_free()
	p.queued = "light_attack"
	await wait(1.4)
	check(Game.boss_defeated and not main.boss_fight, "бос переможений")
	print("\nПРОВАЛІВ: %d" % fails)
	get_tree().quit(fails)
