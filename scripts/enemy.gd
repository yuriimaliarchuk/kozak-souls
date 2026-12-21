class_name Enemy
extends CharacterBody3D
## Нечисть і боси. Поведінка задається словником-описом (див. DEFS).
## Атака: windup (телеграф) → удари в моменти hits[].t → відновлення до total.
## Жовте світіння = удар можна парувати, червоне = лише ухилятися.

enum S { IDLE, CHASE, ATTACK, RECOVER, STAGGER, DEAD, RETURN }

const GRAVITY := 22.0

const DEFS := {
	"upyr": {
		"name": "Упир", "hp": 90.0, "poise": 45.0, "speed": 2.4, "aggro": 13.0, "reward": 45,
		"color": Color(0.32, 0.38, 0.3), "eye": Color(1.0, 0.25, 0.1), "height": 2.1, "radius": 0.5,
		"weapon": "claws", "cooldown": [0.8, 1.6],
		"attacks": [
			{"name": "удар лапою", "min": 0.0, "max": 2.6, "windup": 0.85, "total": 1.6, "parryable": true, "anim": "overhead",
				"lunge": [0.65, 0.9, 3.5], "hits": [{"t": 0.85, "dmg": 26.0, "reach": 2.6, "arc": 100.0}]},
			{"name": "дві лапи", "min": 0.0, "max": 2.4, "windup": 0.7, "total": 1.9, "parryable": true, "anim": "sweep",
				"lunge": [0.5, 1.2, 2.0], "hits": [{"t": 0.7, "dmg": 16.0, "reach": 2.4, "arc": 110.0}, {"t": 1.15, "dmg": 16.0, "reach": 2.4, "arc": 110.0}]},
		],
	},
	"drowner": {
		"name": "Потопельник", "hp": 40.0, "poise": 15.0, "speed": 4.6, "aggro": 11.0, "reward": 20,
		"color": Color(0.22, 0.32, 0.36), "eye": Color(0.5, 0.9, 1.0), "height": 1.75, "radius": 0.38,
		"weapon": "claws", "cooldown": [0.5, 1.2],
		"attacks": [
			{"name": "шкряб", "min": 0.0, "max": 2.2, "windup": 0.4, "total": 0.95, "parryable": true, "anim": "sweep",
				"lunge": [0.3, 0.45, 5.0], "hits": [{"t": 0.4, "dmg": 11.0, "reach": 2.1, "arc": 100.0}]},
			{"name": "стрибок з води", "min": 3.0, "max": 7.0, "windup": 0.55, "total": 1.3, "parryable": false, "anim": "thrust",
				"lunge": [0.45, 0.75, 14.0], "hits": [{"t": 0.7, "dmg": 15.0, "reach": 2.0, "arc": 90.0}]},
		],
	},
	"pylypko": {
		"name": "Джура Пилипко", "hp": 560.0, "poise": 150.0, "speed": 3.8, "aggro": 40.0, "reward": 300,
		"color": Color(0.2, 0.25, 0.45), "eye": Color(0.55, 0.8, 1.0), "height": 1.95, "radius": 0.45,
		"weapon": "sabre", "cooldown": [0.25, 0.8], "boss": true,
		"attacks": [
			{"name": "випад", "min": 0.0, "max": 7.0, "windup": 0.6, "total": 1.35, "parryable": true, "anim": "thrust",
				"lunge": [0.45, 0.68, 17.0], "hits": [{"t": 0.62, "dmg": 22.0, "reach": 2.5, "arc": 70.0}]},
			{"name": "подвійний удар", "min": 0.0, "max": 3.2, "windup": 0.6, "total": 1.75, "parryable": true, "anim": "sweep",
				"lunge": [0.45, 1.05, 4.0], "hits": [{"t": 0.6, "dmg": 18.0, "reach": 2.7, "arc": 120.0}, {"t": 1.0, "dmg": 18.0, "reach": 2.7, "arc": 120.0}]},
			{"name": "розворот", "min": 0.0, "max": 3.4, "windup": 0.95, "total": 1.9, "parryable": false, "anim": "spin",
				"hits": [{"t": 0.95, "dmg": 30.0, "reach": 3.4, "arc": 360.0}]},
			{"name": "стрибок", "min": 4.5, "max": 13.0, "windup": 0.6, "total": 2.1, "parryable": false, "anim": "overhead",
				"leap": [0.6, 1.2], "hits": [{"t": 1.2, "dmg": 34.0, "reach": 3.3, "arc": 360.0}]},
		],
	},
}

signal died(enemy: Enemy)

var kind := "upyr"
var def: Dictionary
var max_hp := 100.0
var hp := 100.0
var max_poise := 40.0
var poise := 40.0
var home := Vector3.ZERO
var home_yaw := 0.0
var is_boss := false
var active := true          # бос «спить», доки гравець не увійде на арену

var state: int = S.IDLE
var state_t := 0.0
var cur: Dictionary = {}
var hits_done: Array[bool] = []
var attack_cd := 0.0
var stagger_time := 0.0
var leap_from := Vector3.ZERO
var leap_to := Vector3.ZERO
var leap_started := false
var strafe_dir := 1.0

var visual: Node3D
var weapon_pivot: Node3D
var body_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var weapon_mat: StandardMaterial3D
var flash := 0.0
var col_shape: CollisionShape3D


func setup(p_kind: String, pos: Vector3, yaw: float = 0.0) -> Enemy:
	kind = p_kind
	home = pos
	home_yaw = yaw
	position = pos
	return self


func _ready() -> void:
	def = DEFS[kind]
	is_boss = def.get("boss", false)
	active = not is_boss
	max_hp = def["hp"]
	hp = max_hp
	max_poise = def["poise"]
	poise = max_poise
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	col_shape = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = def["radius"]
	shape.height = def["height"]
	col_shape.shape = shape
	col_shape.position.y = float(def["height"]) * 0.5
	add_child(col_shape)
	_build_visual()
	visual.rotation.y = home_yaw


func _build_visual() -> void:
	visual = Node3D.new()
	add_child(visual)
	var h: float = def["height"]
	var r: float = def["radius"]
	body_mat = U.mat(def["color"])
	eye_mat = U.mat(Color.BLACK, def["eye"], 3.0)
	weapon_mat = U.mat(Color(0.2, 0.2, 0.2), Color(1, 0.8, 0.2), 0.0)
	U.mesh(visual, U.capsule(r, h * 0.78), body_mat, Vector3(0, h * 0.42, 0))
	U.mesh(visual, U.sphere(r * 0.6), body_mat, Vector3(0, h * 0.86, -0.05))
	U.mesh(visual, U.sphere(0.05), eye_mat, Vector3(-0.1, h * 0.88, -r * 0.55))
	U.mesh(visual, U.sphere(0.05), eye_mat, Vector3(0.1, h * 0.88, -r * 0.55))

	weapon_pivot = Node3D.new()
	weapon_pivot.position = Vector3(r * 0.9, h * 0.62, 0)
	visual.add_child(weapon_pivot)
	if def["weapon"] == "sabre":
		weapon_mat.albedo_color = Color(0.7, 0.75, 0.8)
		weapon_mat.metallic = 0.7
		weapon_mat.roughness = 0.3
		U.mesh(weapon_pivot, U.box(Vector3(0.03, 0.08, 1.05)), weapon_mat, Vector3(0, 0, -0.62))
		# жупан і пояс як у козака, але вицвілі — він уже не живий
		U.mesh(visual, U.cylinder(r + 0.02, r + 0.02, 0.14), U.mat(Color(0.45, 0.1, 0.1)), Vector3(0, h * 0.45, 0))
		U.mesh(visual, U.box(Vector3(0.05, 0.05, 0.26)), U.mat(Color(0.1, 0.1, 0.1)), Vector3(0, h * 0.86 + r * 0.6, 0.06), Vector3(-30, 0, 0))
	else:
		# довгі пазурі
		weapon_mat.albedo_color = Color(0.15, 0.13, 0.1)
		U.mesh(weapon_pivot, U.box(Vector3(0.14, 0.14, 0.75)), body_mat, Vector3(0, 0, -0.35))
		for i in 3:
			U.mesh(weapon_pivot, U.box(Vector3(0.03, 0.03, 0.35)), weapon_mat, Vector3(-0.05 + i * 0.05, 0, -0.85))


func is_alive() -> bool:
	return state != S.DEAD and visible


func is_staggered() -> bool:
	return state == S.STAGGER


func forward() -> Vector3:
	return -visual.global_transform.basis.z


func _physics_process(delta: float) -> void:
	if state == S.DEAD:
		return
	state_t += delta
	attack_cd -= delta
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5

	var player: Player = Game.player
	var to_p := U.flat(player.global_position - global_position)
	var dist := to_p.length()

	match state:
		S.IDLE:
			_brake(delta)
			if active and not player.is_dead() and dist < float(def["aggro"]):
				_set_state(S.CHASE)
		S.CHASE:
			if player.is_dead() or (not is_boss and global_position.distance_to(home) > 30.0):
				_set_state(S.RETURN)
			else:
				_face(to_p, 6.0, delta)
				var choice := _pick_attack(dist) if attack_cd <= 0.0 else {}
				if not choice.is_empty():
					_start_attack(choice, player)
				elif dist > 2.0:
					var spd := float(def["speed"])
					_move(to_p.normalized() * spd, delta)
				else:
					# близько, але атака на перезарядці — обходить по колу
					var side := to_p.normalized().cross(Vector3.UP) * strafe_dir
					_move(side * float(def["speed"]) * 0.4, delta)
		S.ATTACK:
			_run_attack(delta, player, to_p)
		S.RECOVER:
			_brake(delta)
			if state_t > 0.3:
				_set_state(S.CHASE)
		S.STAGGER:
			_brake(delta)
			if state_t >= stagger_time:
				_set_state(S.CHASE)
		S.RETURN:
			var to_home := U.flat(home - global_position)
			if to_home.length() < 0.8:
				hp = max_hp
				poise = max_poise
				_set_state(S.IDLE)
			else:
				_face(to_home, 6.0, delta)
				_move(to_home.normalized() * float(def["speed"]), delta)
				if active and not player.is_dead() and dist < float(def["aggro"]) * 0.6:
					_set_state(S.CHASE)

	if not (state == S.ATTACK and cur.has("leap") and leap_started and state_t < float(cur["leap"][1])):
		move_and_slide()
	_update_visual(delta)


func _pick_attack(dist: float) -> Dictionary:
	var options: Array = []
	for a in def["attacks"]:
		if dist >= float(a["min"]) and dist <= float(a["max"]):
			options.append(a)
	if options.is_empty():
		return {}
	return options.pick_random()


func _start_attack(a: Dictionary, player: Player) -> void:
	_set_state(S.ATTACK)
	cur = a
	hits_done.clear()
	for h in a["hits"]:
		hits_done.append(false)
	leap_started = false
	strafe_dir = 1.0 if randf() < 0.5 else -1.0


func _run_attack(delta: float, player: Player, to_p: Vector3) -> void:
	var windup: float = cur["windup"]
	# у замаху стежить за гравцем — тому від удару треба ухилятися вчасно, а не заздалегідь
	if state_t < windup * 0.75:
		_face(to_p, 8.0, delta)
	if cur.has("lunge"):
		var l: Array = cur["lunge"]
		if state_t >= float(l[0]) and state_t <= float(l[1]):
			var v := forward() * float(l[2])
			velocity.x = v.x
			velocity.z = v.z
		else:
			_brake(delta)
	elif cur.has("leap"):
		var lp: Array = cur["leap"]
		var t0: float = lp[0]
		var t1: float = lp[1]
		if state_t >= t0 and not leap_started:
			leap_started = true
			leap_from = global_position
			leap_to = player.global_position - U.flat(player.global_position - global_position).normalized() * 1.0
			leap_to.y = global_position.y
		if leap_started and state_t < t1:
			var p := clampf((state_t - t0) / (t1 - t0), 0.0, 1.0)
			var pos := leap_from.lerp(leap_to, p)
			pos.y = leap_from.y + sin(p * PI) * 3.5
			global_position = pos
		_brake(delta)
	else:
		_brake(delta)

	var hits: Array = cur["hits"]
	for i in hits.size():
		var h: Dictionary = hits[i]
		if not hits_done[i] and state_t >= float(h["t"]):
			hits_done[i] = true
			if cur.has("leap"):
				Game.player.shake = maxf(Game.player.shake, 0.5)
			if U.in_arc(global_position, forward(), player.global_position, h["reach"], h["arc"]):
				var res := player.receive_attack(h["dmg"], self, cur["parryable"])
				if res == "parried":
					_enter_stagger(1.8)
					return
	if state_t >= float(cur["total"]):
		var cd: Array = def["cooldown"]
		attack_cd = randf_range(cd[0], cd[1])
		if is_boss and hp < max_hp * 0.5:
			attack_cd *= 0.6
		_set_state(S.RECOVER)


func take_hit(dmg: float, poise_dmg: float) -> void:
	if not is_alive():
		return
	if state == S.STAGGER:
		dmg *= 1.5
	hp -= dmg
	poise -= poise_dmg
	flash = 0.15
	if hp <= 0.0:
		_die()
		return
	if poise <= 0.0:
		poise = max_poise
		_enter_stagger(1.1)
	elif state == S.IDLE or state == S.RETURN:
		active = true
		_set_state(S.CHASE)


func take_shot(dmg: float) -> void:
	take_hit(dmg, 30.0)


func _enter_stagger(t: float) -> void:
	_set_state(S.STAGGER)
	stagger_time = t
	attack_cd = 0.4


func _die() -> void:
	_set_state(S.DEAD)
	hp = 0.0
	collision_layer = 0
	velocity = Vector3.ZERO
	Game.add_spokuta(int(def["reward"]))
	died.emit(self)
	var tw := create_tween()
	tw.tween_property(visual, "rotation:x", -PI * 0.5, 0.5)
	tw.parallel().tween_property(visual, "position:y", -0.3, 0.5)
	tw.tween_property(visual, "position:y", -2.5, 1.5)
	tw.tween_callback(func(): visible = false)


## Повернути на місце (відпочинок біля ватри або смерть гравця).
func reset_enemy() -> void:
	if is_boss and Game.boss_defeated:
		return
	visible = true
	collision_layer = 4
	global_position = home
	velocity = Vector3.ZERO
	hp = max_hp
	poise = max_poise
	attack_cd = 0.0
	visual.rotation = Vector3(0, home_yaw, 0)
	visual.position = Vector3.ZERO
	weapon_pivot.rotation = Vector3.ZERO
	active = not is_boss
	_set_state(S.IDLE)


# --- Допоміжне ---------------------------------------------------------------

func _set_state(s: int) -> void:
	state = s
	state_t = 0.0


func _move(v: Vector3, delta: float) -> void:
	var h := Vector3(velocity.x, 0, velocity.z).move_toward(v, 20.0 * delta)
	velocity.x = h.x
	velocity.z = h.z


func _brake(delta: float) -> void:
	_move(Vector3.ZERO, delta)


func _face(dir: Vector3, speed: float, delta: float) -> void:
	if dir.length() < 0.05:
		return
	visual.rotation.y = lerp_angle(visual.rotation.y, U.yaw_to(dir), clampf(speed * delta, 0.0, 1.0))


func _update_visual(delta: float) -> void:
	flash = maxf(flash - delta, 0.0)
	var glow := 0.0
	var glow_col := Color(1.0, 0.8, 0.2)
	var rot := Vector3.ZERO
	var wpos := Vector3.ZERO
	if state == S.ATTACK:
		var windup: float = cur["windup"]
		var first_hit: float = cur["hits"][0]["t"]
		var p := clampf(state_t / windup, 0.0, 1.0)
		if state_t < first_hit:
			glow = p * p * 4.0
		if not cur["parryable"]:
			glow_col = Color(1.0, 0.1, 0.05)
		var after := state_t >= first_hit
		match cur["anim"]:
			"overhead":
				rot = Vector3(lerpf(0.0, 2.3, p) if not after else -0.7, 0, 0)
			"sweep":
				var n := 0
				for i in hits_done.size():
					if hits_done[i]:
						n += 1
				var side := 1.0 if n % 2 == 0 else -1.0
				rot = Vector3(-0.1, lerpf(0.0, -1.6 * side, p) if state_t < float(cur["hits"][mini(n, cur["hits"].size() - 1)]["t"]) else 1.4 * side, 0)
			"thrust":
				rot = Vector3(-0.1, 0, 0)
				wpos = Vector3(0, 0, lerpf(0.0, 0.4, p) if not after else -0.5)
			"spin":
				rot = Vector3(-1.4, 0, 0)
				if state_t >= windup - 0.25 and state_t < windup + 0.3:
					visual.rotation.y += delta * 22.0
	elif state == S.STAGGER:
		rot = Vector3(-1.2, 0.5, 0)
		visual.rotation.x = lerpf(visual.rotation.x, 0.3, 10.0 * delta)
	if state != S.STAGGER and state != S.DEAD:
		visual.rotation.x = lerpf(visual.rotation.x, 0.0, 10.0 * delta)
	weapon_pivot.rotation = weapon_pivot.rotation.lerp(rot, clampf(18.0 * delta, 0.0, 1.0))
	weapon_pivot.position = weapon_pivot.position.lerp(Vector3(float(def["radius"]) * 0.9, float(def["height"]) * 0.62, 0) + wpos, clampf(18.0 * delta, 0.0, 1.0))

	weapon_mat.emission_enabled = glow > 0.05
	weapon_mat.emission = glow_col
	weapon_mat.emission_energy_multiplier = glow
	body_mat.emission_enabled = flash > 0.0 or glow > 0.05
	body_mat.emission = Color.WHITE if flash > 0.0 else glow_col
	body_mat.emission_energy_multiplier = flash * 10.0 if flash > 0.0 else glow * 0.07
