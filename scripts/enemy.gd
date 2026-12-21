class_name Enemy
extends CharacterBody3D
## Нечисть і боси з поставою в дусі Sekiro.
## Атака: anims [[старт, анімація, момент удару]] + hits [{t, dmg, posture, reach, arc}].
## kind атаки: "normal" — парується; "thrust" — парується або перехоплюється перекидом назустріч;
## "perilous" — червоний спалах і «!», лише ухилятися.
## Постава росте від парувань і ударів; повна постава або нуль здоров'я → смертельний удар (ЛКМ поруч).

enum S { IDLE, AWAKEN, CHASE, ATTACK, RECOVER, GUARD_HIT, FLINCH, BROKEN, DEATHBLOWN, KNOCKDOWN, DEAD, RETURN }

const GRAVITY := 22.0

const DEFS := {
	"upyr": {
		"name": "Упир", "model": "res://assets/kaykit/Skeleton_Warrior.glb", "weapon": "res://assets/kaykit/Skeleton_Axe.gltf",
		"scale": 1.0, "hide": [], "skeleton": true, "superarmor": true,
		"hp": 90.0, "posture": 70.0, "regen": 16.0, "guard": 0.0, "speed": 2.4, "aggro": 11.0, "reward": 45, "tempo": 1.25,
		"radius": 0.5, "height": 2.1, "cooldown": [0.9, 1.7], "walk": "Walking_D_Skeletons", "walk_speed": 1.3,
		"attacks": [
			{"name": "рубка", "min": 0.0, "max": 2.6, "total": 1.6, "kind": "normal", "lunge": [0.55, 0.85, 3.0],
				"anims": [[0.0, "1H_Melee_Attack_Chop", 0.85]],
				"hits": [{"t": 0.85, "dmg": 20.0, "posture": 28.0, "reach": 2.6, "arc": 100.0}]},
			{"name": "два помахи", "min": 0.0, "max": 2.5, "total": 1.85, "kind": "normal", "lunge": [0.45, 1.15, 2.0],
				"anims": [[0.0, "1H_Melee_Attack_Slice_Diagonal", 0.65], [0.75, "1H_Melee_Attack_Slice_Horizontal", 1.1]],
				"hits": [{"t": 0.65, "dmg": 12.0, "posture": 18.0, "reach": 2.5, "arc": 110.0}, {"t": 1.1, "dmg": 12.0, "posture": 18.0, "reach": 2.5, "arc": 120.0}]},
			{"name": "розмах", "min": 0.0, "max": 2.8, "total": 1.9, "kind": "perilous", "weight": 0.25,
				"anims": [[0.0, "2H_Melee_Attack_Slice", 1.0]],
				"hits": [{"t": 1.0, "dmg": 26.0, "posture": 30.0, "reach": 2.9, "arc": 170.0}]},
		],
	},
	"drowner": {
		"name": "Потопельник", "model": "res://assets/kaykit/Skeleton_Minion.glb", "weapon": "res://assets/kaykit/Skeleton_Blade.gltf",
		"scale": 0.85, "hide": [], "skeleton": true, "superarmor": false,
		"hp": 40.0, "posture": 35.0, "regen": 14.0, "guard": 0.0, "speed": 4.4, "aggro": 9.0, "reward": 20, "tempo": 1.2,
		"radius": 0.38, "height": 1.8, "cooldown": [0.5, 1.2], "walk": "Running_C", "walk_speed": 1.0,
		"attacks": [
			{"name": "шкряб", "min": 0.0, "max": 2.2, "total": 0.95, "kind": "normal", "lunge": [0.25, 0.42, 5.0],
				"anims": [[0.0, "1H_Melee_Attack_Slice_Horizontal", 0.42]],
				"hits": [{"t": 0.42, "dmg": 8.0, "posture": 14.0, "reach": 2.1, "arc": 110.0}]},
			{"name": "стрибок з води", "min": 3.0, "max": 7.0, "total": 1.3, "kind": "thrust", "weight": 0.5, "lunge": [0.42, 0.72, 14.0],
				"anims": [[0.0, "1H_Melee_Attack_Stab", 0.68]],
				"hits": [{"t": 0.68, "dmg": 12.0, "posture": 22.0, "reach": 2.0, "arc": 90.0}]},
		],
	},
	"pylypko": {
		"name": "Джура Пилипко", "model": "res://assets/kaykit/Rogue_Hooded.glb", "weapon": "res://assets/kaykit/Skeleton_Blade.gltf",
		"scale": 0.9, "hide": ["Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable"], "skeleton": false,
		"ghost": true, "boss": true, "superarmor": true, "marks": 2,
		"hp": 300.0, "posture": 160.0, "regen": 22.0, "guard": 0.5, "speed": 4.0, "aggro": 40.0, "reward": 300, "tempo": 1.15,
		"radius": 0.45, "height": 1.95, "cooldown": [0.3, 0.9], "walk": "Running_A", "walk_speed": 0.9,
		"attacks": [
			{"name": "випад", "min": 0.0, "max": 7.0, "total": 1.35, "kind": "thrust", "lunge": [0.42, 0.66, 17.0],
				"anims": [[0.0, "1H_Melee_Attack_Stab", 0.62]],
				"hits": [{"t": 0.62, "dmg": 22.0, "posture": 30.0, "reach": 2.5, "arc": 70.0}]},
			{"name": "подвійний удар", "min": 0.0, "max": 3.2, "total": 1.6, "kind": "normal", "lunge": [0.4, 1.0, 4.0],
				"anims": [[0.0, "1H_Melee_Attack_Slice_Diagonal", 0.55], [0.6, "1H_Melee_Attack_Slice_Horizontal", 0.95]],
				"hits": [{"t": 0.55, "dmg": 16.0, "posture": 22.0, "reach": 2.7, "arc": 120.0}, {"t": 0.95, "dmg": 16.0, "posture": 22.0, "reach": 2.7, "arc": 120.0}]},
			{"name": "триудар", "min": 0.0, "max": 3.0, "total": 2.1, "kind": "normal", "lunge": [0.35, 1.35, 3.0],
				"anims": [[0.0, "1H_Melee_Attack_Slice_Diagonal", 0.5], [0.55, "1H_Melee_Attack_Slice_Horizontal", 0.85], [0.9, "1H_Melee_Attack_Chop", 1.4]],
				"hits": [{"t": 0.5, "dmg": 14.0, "posture": 20.0, "reach": 2.7, "arc": 120.0}, {"t": 0.85, "dmg": 14.0, "posture": 20.0, "reach": 2.7, "arc": 120.0}, {"t": 1.4, "dmg": 24.0, "posture": 35.0, "reach": 2.8, "arc": 100.0}]},
			{"name": "розворот", "min": 0.0, "max": 3.4, "total": 2.0, "kind": "perilous", "weight": 0.3,
				"anims": [[0.0, "2H_Melee_Attack_Spin", 1.0]],
				"hits": [{"t": 1.0, "dmg": 30.0, "posture": 30.0, "reach": 3.4, "arc": 360.0}]},
			{"name": "стрибок", "min": 4.5, "max": 13.0, "total": 2.1, "kind": "perilous", "weight": 0.5, "leap": [0.6, 1.2],
				"anims": [[0.0, "2H_Melee_Attack_Chop", 1.2]],
				"hits": [{"t": 1.2, "dmg": 34.0, "posture": 35.0, "reach": 3.3, "arc": 360.0}]},
		],
	},
}

signal died(enemy: Enemy)

var kind := "upyr"
var def: Dictionary
var max_hp := 100.0
var hp := 100.0
var max_posture := 70.0
var posture := 0.0
var posture_delay := 0.0
var home := Vector3.ZERO
var home_yaw := 0.0
var is_boss := false
var active := true
var marks := 1            # скільки смертельних ударів потрібно (бос — 2)
var phase := 1

var state: int = S.IDLE
var state_t := 0.0
var cur: Dictionary = {}
var hits_done: Array[bool] = []
var anims_done: Array[bool] = []
var attack_cd := 0.0
var state_time := 0.0
var leap_from := Vector3.ZERO
var leap_to := Vector3.ZERO
var leap_started := false
var strafe_dir := 1.0
var blocks_in_row := 0
var tempo := 1.0           # >1 — повільніші замахи, легше прочитати
var perilous_cd := 0.0
var last_perilous := false
var counter_next := false

var visual: Node3D
var model: CharModel
var danger: Label3D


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
	marks = def.get("marks", 1)
	max_hp = def["hp"]
	hp = max_hp
	max_posture = def["posture"]
	tempo = def.get("tempo", 1.0)
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = def["radius"]
	shape.height = def["height"]
	cs.shape = shape
	cs.position.y = float(def["height"]) * 0.5
	add_child(cs)

	visual = Node3D.new()
	visual.rotation.y = home_yaw
	add_child(visual)
	model = CharModel.new().setup(def["model"], def["scale"], def["hide"], def["weapon"], "", def.get("ghost", false))
	visual.add_child(model)

	danger = Label3D.new()
	danger.text = "!"
	danger.font_size = 160
	danger.outline_size = 24
	danger.modulate = Color(1.0, 0.15, 0.1)
	danger.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	danger.no_depth_test = true
	danger.position.y = float(def["height"]) + 0.6
	danger.visible = false
	add_child(danger)
	_idle_pose()


func _idle_pose() -> void:
	if def["skeleton"]:
		model.play("Skeleton_Inactive_Standing_Pose", 0.0)
	else:
		model.play("Idle", 0.2)


func is_alive() -> bool:
	return state != S.DEAD and visible


func is_staggered() -> bool:
	return state == S.BROKEN


func can_be_deathblown() -> bool:
	return state == S.BROKEN


func forward() -> Vector3:
	return -visual.global_transform.basis.z


func _physics_process(delta: float) -> void:
	if state == S.DEAD:
		return
	state_t += delta
	attack_cd -= delta
	perilous_cd -= delta
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5

	var player: Player = Game.player
	var to_p := U.flat(player.global_position - global_position)
	var dist := to_p.length()
	var safe := Game.is_safe(player.global_position)
	danger.visible = state == S.ATTACK and cur["kind"] == "perilous" and at() < float(cur["hits"][0]["t"])

	match state:
		S.IDLE:
			_brake(delta)
			if active and not player.is_dead() and not safe and dist < float(def["aggro"]):
				if def["skeleton"] and model.current == "Skeleton_Inactive_Standing_Pose":
					_set_state(S.AWAKEN)
					model.play("Skeletons_Awaken_Standing", 0.05, 1.3)
				else:
					_set_state(S.CHASE)
		S.AWAKEN:
			_brake(delta)
			_face(to_p, 4.0, delta)
			if state_t > 0.8:
				_set_state(S.CHASE)
		S.CHASE:
			if player.is_dead() or safe or (not is_boss and global_position.distance_to(home) > 30.0):
				_set_state(S.RETURN)
			else:
				_face(to_p, 6.0, delta)
				var choice := _pick_attack(dist) if attack_cd <= 0.0 else {}
				if not choice.is_empty():
					_start_attack(choice)
				elif dist > 2.2:
					_move(to_p.normalized() * float(def["speed"]) * (1.2 if phase == 2 else 1.0), delta)
					model.play(def["walk"], 0.2, def["walk_speed"])
				else:
					# поруч, але атака ще не готова — обходить по колу
					var side := to_p.normalized().cross(Vector3.UP) * strafe_dir
					_move(side * float(def["speed"]) * 0.35, delta)
					if is_boss:
						model.play("Running_Strafe_Left" if strafe_dir > 0.0 else "Running_Strafe_Right", 0.2, 0.6)
					else:
						model.play(def["walk"], 0.2, def["walk_speed"] * 0.6)
		S.ATTACK:
			_run_attack(delta, player, to_p)
		S.RECOVER:
			_brake(delta)
			_face(to_p, 3.0, delta)
			if state_t > 0.3:
				_set_state(S.CHASE)
		S.GUARD_HIT, S.FLINCH:
			_brake(delta)
			if state_t >= state_time:
				if counter_next:
					counter_next = false
					attack_cd = 0.0
					var c := _pick_attack(dist)
					if not c.is_empty():
						_start_attack(c)
						return
				_set_state(S.CHASE)
		S.BROKEN:
			_brake(delta)
			if hp > 0.0 and state_t >= state_time:
				posture = max_posture * 0.4
				_set_state(S.CHASE)
		S.KNOCKDOWN:
			_brake(delta)
			if state_t >= state_time:
				_set_state(S.CHASE)
		S.DEATHBLOWN:
			_brake(delta)
		S.RETURN:
			var to_home := U.flat(home - global_position)
			if to_home.length() < 0.8:
				hp = max_hp
				posture = 0.0
				_set_state(S.IDLE)
				visual.rotation.y = home_yaw
				model.play("Idle_Combat" if def["skeleton"] else "Idle", 0.3)
			else:
				_face(to_home, 6.0, delta)
				_move(to_home.normalized() * float(def["speed"]), delta)
				model.play(def["walk"], 0.2, def["walk_speed"])
				if active and not player.is_dead() and not safe and dist < float(def["aggro"]) * 0.6:
					_set_state(S.CHASE)

	_regen_posture(delta)
	var airborne := state == S.ATTACK and cur.has("leap") and leap_started and at() < float(cur["leap"][1])
	if not airborne:
		move_and_slide()


func _regen_posture(delta: float) -> void:
	posture_delay -= delta
	if posture_delay <= 0.0 and state != S.BROKEN and state != S.DEATHBLOWN:
		# що менше здоров'я, то повільніше відновлюється постава — як у Sekiro
		posture = maxf(posture - float(def["regen"]) * lerpf(0.25, 1.0, hp / max_hp) * delta, 0.0)


func _pick_attack(dist: float) -> Dictionary:
	var options: Array = []
	var total := 0.0
	for at_def in def["attacks"]:
		if dist < float(at_def["min"]) or dist > float(at_def["max"]):
			continue
		# червоні удари — рідко і ніколи двічі поспіль
		if at_def["kind"] == "perilous" and (last_perilous or perilous_cd > 0.0):
			continue
		options.append(at_def)
		total += float(at_def.get("weight", 1.0))
	if options.is_empty():
		return {}
	var r := randf() * total
	for o in options:
		r -= float(o.get("weight", 1.0))
		if r <= 0.0:
			return o
	return options[-1]


## Час атаки з урахуванням темпу (замахи повільніші за анімацію в tempo разів).
func at() -> float:
	return state_t / tempo


func _start_attack(a: Dictionary) -> void:
	_set_state(S.ATTACK)
	cur = a
	hits_done.clear()
	for h in a["hits"]:
		hits_done.append(false)
	anims_done.clear()
	for an in a["anims"]:
		anims_done.append(false)
	leap_started = false
	strafe_dir = 1.0 if randf() < 0.5 else -1.0
	last_perilous = a["kind"] == "perilous"
	if last_perilous:
		perilous_cd = 6.0
	if a["kind"] == "perilous":
		model.pulse(Color(1.0, 0.1, 0.05), 1.2)
		Game.sfx("broken", global_position + Vector3(0, 1.5, 0), -10.0)


func _run_attack(delta: float, player: Player, to_p: Vector3) -> void:
	var t := at()
	var first_hit: float = cur["hits"][0]["t"]
	var speed_mul := 1.0 / tempo
	# анімації серії
	var anims: Array = cur["anims"]
	for i in anims.size():
		if not anims_done[i] and t >= float(anims[i][0]):
			anims_done[i] = true
			model.play_timed(anims[i][1], (float(anims[i][2]) - t) * tempo)
	# у замаху стежить за гравцем — тому ухилятися треба вчасно, а не заздалегідь
	if t < first_hit * 0.75:
		_face(to_p, 8.0, delta)
	if cur.has("lunge"):
		var l: Array = cur["lunge"]
		if t >= float(l[0]) and t <= float(l[1]):
			var v := forward() * float(l[2]) * speed_mul
			velocity.x = v.x
			velocity.z = v.z
		else:
			_brake(delta)
	elif cur.has("leap"):
		var lp: Array = cur["leap"]
		var t0: float = lp[0]
		var t1: float = lp[1]
		if t >= t0 and not leap_started:
			leap_started = true
			leap_from = global_position
			leap_to = player.global_position - U.flat(player.global_position - global_position).normalized() * 1.0
			leap_to.y = global_position.y
		if leap_started and t < t1:
			var p := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
			var pos := leap_from.lerp(leap_to, p)
			pos.y = leap_from.y + sin(p * PI) * 3.5
			global_position = pos
		_brake(delta)
	else:
		_brake(delta)

	var hits: Array = cur["hits"]
	for i in hits.size():
		var h: Dictionary = hits[i]
		if not hits_done[i] and t >= float(h["t"]):
			hits_done[i] = true
			if cur.has("leap"):
				player.shake = maxf(player.shake, 0.5)
			if U.in_arc(global_position, forward(), player.global_position, h["reach"], h["arc"]):
				var res := player.receive_attack(h["dmg"], h["posture"], self, cur["kind"])
				match res:
					"deflect":
						_add_posture(float(h["posture"]))
						if state == S.BROKEN:
							return
						# останній удар серії, який спарирували, відкидає ворога
						if i == hits.size() - 1:
							_set_state(S.FLINCH)
							state_time = 0.45
							model.play("Block_Hit", 0.05, 1.5, true)
							return
					"mikiri":
						_add_posture(50.0)
						if state != S.BROKEN:
							_set_state(S.FLINCH)
							state_time = 1.0
							model.play("Hit_B", 0.05, 0.8, true)
						return
	if t >= float(cur["total"]):
		var cd: Array = def["cooldown"]
		attack_cd = randf_range(cd[0], cd[1]) * (0.5 if phase == 2 else 1.0)
		_set_state(S.RECOVER)


## Удар козака. heavy пробиває блок.
func take_hit(dmg: float, posture_dmg: float, heavy: bool = false) -> void:
	if not is_alive() or state == S.DEATHBLOWN:
		return
	if state == S.IDLE or state == S.RETURN or state == S.AWAKEN:
		active = true
	# блок (бос): здоров'я ціле, постава росте; після кількох блоків — контратака
	var can_guard := state in [S.IDLE, S.CHASE, S.RECOVER, S.GUARD_HIT, S.RETURN]
	if can_guard and randf() < float(def["guard"]):
		var spark := global_position + forward() * 0.6 + Vector3(0, 1.3, 0)
		if heavy:
			_add_posture(posture_dmg * 1.5)
			Game.sfx("block", spark)
			Game.sparks(spark, Color(0.9, 0.6, 0.4), 14)
			if state != S.BROKEN:
				_set_state(S.FLINCH)
				state_time = 0.7
				model.play("Hit_B", 0.05, 1.2, true)
			return
		_add_posture(posture_dmg * 0.7)
		Game.sfx("deflect" if randf() < 0.4 else "block", spark, -3.0)
		Game.sparks(spark, Color(1.0, 0.75, 0.35), 18)
		if state != S.BROKEN:
			blocks_in_row += 1
			_set_state(S.GUARD_HIT)
			state_time = 0.3
			model.play("Block_Hit", 0.04, 2.0, true)
			if blocks_in_row >= 3:
				blocks_in_row = 0
				counter_next = true
		return
	blocks_in_row = 0
	if state == S.BROKEN:
		dmg *= 1.5
	hp = maxf(hp - dmg, 0.0)
	model.pulse(Color.WHITE, 0.9)
	Game.sfx("hit", global_position + Vector3(0, 1, 0), -2.0)
	if hp <= 0.0:
		_enter_broken(true)
		return
	_add_posture(posture_dmg * 0.5)
	if state == S.BROKEN:
		return
	var armored: bool = def["superarmor"] and state == S.ATTACK
	if not armored and state != S.KNOCKDOWN:
		_set_state(S.FLINCH)
		state_time = 0.4
		model.play("Hit_A", 0.04, 1.3, true)
	elif state in [S.IDLE, S.RETURN]:
		_set_state(S.CHASE)


## Постріл з пістоля: збиває зі стрибка, перериває звичайну нечисть.
func take_shot() -> void:
	if not is_alive() or state == S.DEATHBLOWN:
		return
	active = true
	model.pulse(Color(1.0, 0.6, 0.2), 1.0)
	if state == S.ATTACK and cur.has("leap") and leap_started and at() < float(cur["leap"][1]):
		global_position.y = leap_from.y
		_add_posture(45.0)
		hp = maxf(hp - 15.0, 1.0)
		Game.say("Збив у стрибку!", "info")
		if state != S.BROKEN:
			_set_state(S.KNOCKDOWN)
			state_time = 1.6
			model.play("Death_A", 0.05, 1.5, true)
		return
	hp = maxf(hp - 12.0, 0.0)
	if hp <= 0.0:
		_enter_broken(true)
		return
	_add_posture(25.0)
	if state != S.BROKEN and not (def["superarmor"] and state == S.ATTACK):
		_set_state(S.FLINCH)
		state_time = 0.6
		model.play("Hit_B", 0.04, 1.2, true)


func _add_posture(n: float) -> void:
	posture += n
	posture_delay = 1.5
	if posture >= max_posture:
		posture = max_posture
		_enter_broken(false)


func _enter_broken(no_hp: bool) -> void:
	if state == S.BROKEN:
		return
	_set_state(S.BROKEN)
	state_time = 3.5 if is_boss else 3.0
	danger.visible = false
	Game.sfx("broken", global_position + Vector3(0, 1.2, 0))
	if not no_hp:
		Game.say("Поставу зламано — добий! (ЛКМ)", "info")
	model.play("Hit_B", 0.05, 0.35, true)


func begin_deathblow() -> void:
	_set_state(S.DEATHBLOWN)


func finish_deathblow() -> void:
	marks -= 1
	if marks > 0:
		# у боса друге «життя»: підводиться знову
		hp = max_hp
		posture = 0.0
		phase = 2
		tempo = 1.0
		attack_cd = 1.5
		_set_state(S.RECOVER)
		state_t = -1.2
		model.play("Idle", 0.3)
		model.pulse(Color(0.4, 0.6, 1.0), 2.0)
		Game.say("Прокляття не відпускає його. Пилипко підводиться знову.", "info")
		return
	_die()


func _die() -> void:
	_set_state(S.DEAD)
	hp = 0.0
	collision_layer = 0
	velocity = Vector3.ZERO
	danger.visible = false
	Game.add_spokuta(int(def["reward"]))
	died.emit(self)
	model.play("Death_C_Skeletons" if def["skeleton"] else "Death_A", 0.1)
	var tw := create_tween()
	tw.tween_interval(2.0)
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
	posture = 0.0
	marks = def.get("marks", 1)
	phase = 1
	tempo = def.get("tempo", 1.0)
	last_perilous = false
	perilous_cd = 0.0
	attack_cd = 0.0
	blocks_in_row = 0
	counter_next = false
	visual.rotation = Vector3(0, home_yaw, 0)
	visual.position = Vector3.ZERO
	active = not is_boss
	_set_state(S.IDLE)
	_idle_pose()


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
