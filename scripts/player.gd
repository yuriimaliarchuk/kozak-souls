class_name Player
extends CharacterBody3D
## Козак. Бій у дусі Sekiro: витривалості немає, замість неї — ПОСТАВА.
## ПКМ (утримувати) — блок; натиснути в момент удару — ПАРУВАННЯ (іскри, дзвін, постава ворога росте).
## Часте клацання блоку звужує вікно парування. Повна постава = козак збитий з ніг.
## Ворога з повною поставою (або без здоров'я) добивають ЛКМ — смертельний удар.

enum S { FREE, ATTACK, GUARD, DODGE, SHOOT, HEAL, HITSTUN, BROKEN, DEATHBLOW, DEAD, REST }

const MAX_POSTURE := 100.0
const RUN := 5.6
const SPRINT := 7.8
const LOCK_SPEED := 3.6
const GUARD_SPEED := 2.0
const GRAVITY := 22.0

const DEFLECT_WINDOW := 0.2      # с після натискання блоку
const DEFLECT_SPAM_WINDOW := 0.07
const SPAM_GAP := 0.45           # якщо блок натиснули знову швидше — вікно звужується
const POSTURE_DELAY := 1.0
const POSTURE_REGEN := 14.0

const DODGE_TIME := 0.42
const DODGE_SPEED := 9.5
const IFRAME_FROM := 0.03
const IFRAME_TO := 0.32

const PISTOL_FIRE_T := 0.3
const PISTOL_TIME := 0.75
const PISTOL_RELOAD := 3.0
const HEAL_T := 0.5
const HEAL_TIME := 1.1
const HEAL_AMOUNT := 45.0
const DEATHBLOW_T := 0.45
const DEATHBLOW_TIME := 1.1

## Комбо шаблею (ЛКМ) і важкий удар (Q, пробиває блок ворога).
const COMBO := [
	{"anim": "1H_Melee_Attack_Slice_Diagonal", "hit_t": 0.22, "total": 0.5, "open": 0.28, "dmg": 14.0, "posture": 10.0, "reach": 2.6, "arc": 110.0, "step": 3.5},
	{"anim": "1H_Melee_Attack_Slice_Horizontal", "hit_t": 0.2, "total": 0.48, "open": 0.26, "dmg": 14.0, "posture": 10.0, "reach": 2.6, "arc": 130.0, "step": 3.0},
	{"anim": "1H_Melee_Attack_Chop", "hit_t": 0.3, "total": 0.65, "open": 0.4, "dmg": 20.0, "posture": 16.0, "reach": 2.7, "arc": 100.0, "step": 4.0},
]
const HEAVY := {"anim": "2H_Melee_Attack_Chop", "hit_t": 0.55, "total": 1.0, "open": 0.75, "dmg": 30.0, "posture": 32.0, "reach": 2.9, "arc": 120.0, "step": 4.5, "heavy": true}

var max_hp := 100.0
var hp := 100.0
var lock_switch_cd := 0.0
var cam_yaw_target := 0.0
var cam_pitch_target := -0.38
var posture := 0.0
var posture_delay := 0.0
var okovyta := 3
var okovyta_max := 3
var powder := 3
var powder_max := 3

var state: int = S.FREE
var state_t := 0.0
var cur: Dictionary = {}
var combo := 0
var queued := ""
var hit_done := false
var dodge_dir := Vector3.ZERO
var knockback := Vector3.ZERO
var pistol_cd := 0.0
var lock_target: Enemy = null
var near_vatra: Node = null
var sprinting := false
var guard_t := 0.0          # скільки тримаємо блок
var deflect_window := DEFLECT_WINDOW
var last_guard_release := -10.0
var clock := 0.0
var db_target: Enemy = null
var broken_time := 1.4

# камера
var cam_yaw := 0.0
var cam_pitch := -0.38
var cam_pivot: Node3D
var cam_pitch_node: Node3D
var cam_arm: SpringArm3D
var camera: Camera3D
var shake := 0.0

var visual: Node3D
var model: CharModel


func _ready() -> void:
	Game.player = self
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.4
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	cs.shape = shape
	cs.position.y = 0.9
	add_child(cs)

	visual = Node3D.new()
	add_child(visual)
	model = CharModel.new().setup(
		"res://assets/kaykit/Barbarian.glb", 0.85,
		["Barbarian_Hat", "Barbarian_Cape", "1H_Axe", "1H_Axe_Offhand", "2H_Axe", "Mug", "Barbarian_Round_Shield"],
		"res://assets/kaykit/Skeleton_Blade.gltf",
		"res://assets/kaykit/barbarian_kozak.png")
	visual.add_child(model)
	_add_cossack_look()
	_build_camera()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Оселедець і вуса поверх голеної голови моделі.
func _add_cossack_look() -> void:
	await get_tree().process_frame
	var head := BoneAttachment3D.new()
	head.bone_name = "head"
	model.skeleton.add_child(head)
	var look := Node3D.new()
	look.rotation.y = PI   # у просторі моделі обличчя дивиться в +Z
	head.add_child(look)
	var hair := U.mat(Color(0.12, 0.09, 0.07))
	# оселедець: лежить на маківці і спадає за ліве вухо
	U.mesh(look, U.box(Vector3(0.1, 0.05, 0.34)), hair, Vector3(0.0, 0.9, 0.06), Vector3(-8, 0, 0))
	U.mesh(look, U.box(Vector3(0.09, 0.05, 0.3)), hair, Vector3(0.12, 0.82, 0.3), Vector3(-50, 30, 0))
	U.mesh(look, U.box(Vector3(0.07, 0.05, 0.26)), hair, Vector3(0.26, 0.6, 0.36), Vector3(-80, 35, 0))
	# брови і довгі вуса
	U.mesh(look, U.box(Vector3(0.22, 0.07, 0.05)), hair, Vector3(-0.14, 0.54, -0.47), Vector3(0, 0, -8))
	U.mesh(look, U.box(Vector3(0.22, 0.07, 0.05)), hair, Vector3(0.14, 0.54, -0.47), Vector3(0, 0, 8))
	U.mesh(look, U.box(Vector3(0.2, 0.06, 0.06)), hair, Vector3(-0.11, 0.24, -0.52), Vector3(0, 0, -20))
	U.mesh(look, U.box(Vector3(0.2, 0.06, 0.06)), hair, Vector3(0.11, 0.24, -0.52), Vector3(0, 0, 20))
	U.mesh(look, U.box(Vector3(0.06, 0.2, 0.06)), hair, Vector3(-0.21, 0.1, -0.48))
	U.mesh(look, U.box(Vector3(0.06, 0.2, 0.06)), hair, Vector3(0.21, 0.1, -0.48))


func _build_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	cam_pivot.global_position = global_position + Vector3(0, 1.6, 0)
	cam_pitch_node = Node3D.new()
	cam_pivot.add_child(cam_pitch_node)
	cam_arm = SpringArm3D.new()
	cam_arm.spring_length = 5.6
	cam_arm.collision_mask = 1
	cam_arm.margin = 0.2
	cam_arm.position = Vector3(1.15, 0, 0)
	cam_pitch_node.add_child(cam_arm)
	cam_arm.add_excluded_object(get_rid())
	camera = Camera3D.new()
	camera.far = 3000.0
	camera.fov = 70.0
	cam_arm.add_child(camera)
	camera.current = true


# --- Введення ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if lock_target == null:
			cam_yaw_target -= event.relative.x * Game.mouse_sens
			cam_pitch_target = clampf(cam_pitch_target - event.relative.y * Game.mouse_sens, -1.1, 0.45)
		elif absf(event.relative.x) > 40.0:
			_switch_lock(signf(event.relative.x))
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("lock_on"):
		_toggle_lock()
	elif event.is_action_pressed("sens_up") or event.is_action_pressed("sens_down"):
		var k := 1.2 if event.is_action_pressed("sens_up") else 1.0 / 1.2
		Game.mouse_sens = clampf(Game.mouse_sens * k, 0.0005, 0.008)
		Game.pad_sens = clampf(Game.pad_sens * k, 0.8, 6.0)
		Game.say("Чутливість камери: %d%%" % roundi(Game.mouse_sens / 0.0018 * 100.0), "info")


func forward() -> Vector3:
	return -visual.global_transform.basis.z


func cam_forward() -> Vector3:
	return Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))


# --- Основний цикл -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	clock += delta
	state_t += delta
	pistol_cd = maxf(pistol_cd - delta, 0.0)
	_validate_lock()
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	_buffer_inputs()

	match state:
		S.FREE:
			_state_free(delta)
		S.ATTACK:
			_state_attack(delta)
		S.GUARD:
			_state_guard(delta)
		S.DODGE:
			_state_dodge()
		S.SHOOT:
			_state_shoot(delta)
		S.HEAL:
			_state_heal(delta)
		S.HITSTUN:
			knockback = knockback.move_toward(Vector3.ZERO, 14.0 * delta)
			velocity.x = knockback.x
			velocity.z = knockback.z
			if state_t >= 0.4:
				_to_free()
		S.BROKEN:
			knockback = knockback.move_toward(Vector3.ZERO, 10.0 * delta)
			velocity.x = knockback.x
			velocity.z = knockback.z
			if state_t >= broken_time:
				_to_free()
		S.DEATHBLOW:
			_state_deathblow(delta)
		S.DEAD, S.REST:
			_move_horizontal(Vector3.ZERO, 20.0, delta)

	# постава спадає, коли козака не тиснуть; у блоці — швидше; з малим здоров'ям — повільніше
	posture_delay -= delta
	if posture_delay <= 0.0 and state != S.BROKEN:
		var rate := POSTURE_REGEN * lerpf(0.45, 1.0, hp / max_hp)
		if state == S.GUARD:
			rate *= 2.0
		posture = maxf(posture - rate * delta, 0.0)

	move_and_slide()


func _process(delta: float) -> void:
	_update_camera(delta)


func _buffer_inputs() -> void:
	if state in [S.DEAD, S.REST, S.DEATHBLOW]:
		return
	for a in ["light_attack", "heavy_attack", "dodge"]:
		if Input.is_action_just_pressed(a):
			queued = a


func _state_free(delta: float) -> void:
	var dir := _input_dir()
	sprinting = Input.is_action_pressed("sprint") and dir.length() > 0.2
	var locked := lock_target != null and not sprinting
	var speed := SPRINT if sprinting else (LOCK_SPEED if locked else RUN)
	_move_horizontal(dir * speed, 30.0, delta)
	if locked:
		_face(lock_target.global_position - global_position, 14.0, delta)
	elif dir.length() > 0.1:
		_face(dir, 12.0, delta)
	_locomotion_anim(dir, locked)

	if _try_actions(dir):
		return
	if Input.is_action_pressed("guard"):
		_start_guard()
	elif Input.is_action_just_pressed("pistol"):
		if powder <= 0:
			Game.say("Немає пороху. Поповни біля ватри.", "bad")
		elif pistol_cd > 0.0:
			Game.say("Пістоль ще не перезаряджено", "bad")
		else:
			_set_state(S.SHOOT)
			model.play_timed("1H_Ranged_Shoot", PISTOL_FIRE_T)
	elif Input.is_action_just_pressed("heal"):
		if okovyta > 0:
			_set_state(S.HEAL)
			model.play_timed("Use_Item", HEAL_T)
		else:
			Game.say("Фляга порожня", "bad")
	elif Input.is_action_just_pressed("interact") and near_vatra:
		Game.rest_requested.emit(near_vatra)
	elif Input.is_action_just_pressed("offer") and near_vatra:
		Game.offer_requested.emit(near_vatra)


## Атака / перекид із черги. Атака по збитому ворогу поруч — смертельний удар.
func _try_actions(dir: Vector3) -> bool:
	if queued == "":
		return false
	var q := queued
	queued = ""
	if q == "light_attack":
		var t := _deathblow_target()
		if t:
			_start_deathblow(t)
		else:
			_start_attack(COMBO[0], false)
		return true
	if q == "heavy_attack":
		_start_attack(HEAVY, false)
		return true
	if q == "dodge":
		_start_dodge(dir)
		return true
	return false


func _locomotion_anim(dir: Vector3, locked: bool) -> void:
	if dir.length() < 0.1:
		model.play("Idle", 0.2)
		return
	if not locked:
		model.play("Running_B" if sprinting else "Running_A", 0.15, 1.0)
		return
	var local := visual.global_transform.basis.inverse() * dir
	if absf(local.x) > absf(local.z):
		model.play("Running_Strafe_Right" if local.x > 0.0 else "Running_Strafe_Left", 0.15, 0.75)
	elif local.z > 0.0:
		model.play("Walking_Backwards", 0.15, 1.2)
	else:
		model.play("Walking_A", 0.15, 1.5)


func _start_attack(a: Dictionary, chaining: bool) -> void:
	_set_state(S.ATTACK)
	cur = a
	if not chaining or a.has("heavy"):
		combo = 0
	if lock_target:
		_face(lock_target.global_position - global_position, 100.0, 1.0)
	model.play_timed(a["anim"], a["hit_t"])


func _state_attack(delta: float) -> void:
	var hit_t: float = cur["hit_t"]
	if state_t < hit_t:
		if lock_target:
			_face(lock_target.global_position - global_position, 10.0, delta)
		_move_horizontal(forward() * float(cur["step"]), 60.0, delta)
	else:
		_move_horizontal(Vector3.ZERO, 25.0, delta)
	if not hit_done and state_t >= hit_t:
		hit_done = true
		_melee(cur)
	# після удару можна одразу стати в блок — парування перериває відновлення, як у Sekiro
	if hit_done and Input.is_action_just_pressed("guard"):
		_start_guard()
		return
	if state_t >= float(cur["open"]) and queued != "":
		var q := queued
		queued = ""
		if q == "light_attack":
			var t := _deathblow_target()
			if t:
				_start_deathblow(t)
			elif cur.has("heavy"):
				_start_attack(COMBO[0], false)
			else:
				combo = (combo + 1) % COMBO.size()
				_start_attack(COMBO[combo], true)
			return
		if q == "heavy_attack":
			_start_attack(HEAVY, false)
			return
		if q == "dodge":
			_start_dodge(_input_dir())
			return
	if state_t >= float(cur["total"]):
		combo = 0
		_to_free()


func _melee(a: Dictionary) -> void:
	var landed := false
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en.is_alive() and U.in_arc(global_position, forward(), en.global_position, a["reach"], a["arc"]):
			en.take_hit(float(a["dmg"]) * Game.dmg_mult(), a["posture"], a.has("heavy"))
			landed = true
	if landed:
		Game.hitstop(0.06 if a.has("heavy") else 0.04)
		shake = maxf(shake, 0.3 if a.has("heavy") else 0.18)


# --- Блок і парування --------------------------------------------------------

func _start_guard() -> void:
	var gap := clock - last_guard_release
	deflect_window = DEFLECT_SPAM_WINDOW if gap < SPAM_GAP else DEFLECT_WINDOW
	_set_state(S.GUARD)
	guard_t = 0.0
	model.play("Blocking", 0.06)


func _state_guard(delta: float) -> void:
	guard_t += delta
	var dir := _input_dir()
	_move_horizontal(dir * GUARD_SPEED, 25.0, delta)
	if lock_target:
		_face(lock_target.global_position - global_position, 14.0, delta)
	elif dir.length() > 0.1:
		_face(dir, 8.0, delta)
	if model.current == "Block_Hit" and state_t > 0.3:
		model.play("Blocking", 0.1)
	if not Input.is_action_pressed("guard"):
		last_guard_release = clock
		_to_free()
		return
	if queued != "":
		last_guard_release = clock
		_try_actions(dir)


## Удар ворога. kind: "normal" | "thrust" (можна парувати або перехопити перекидом назустріч) | "perilous" (лише ухилятися).
## Повертає: "deflect", "block", "mikiri", "dodged" або "hit".
func receive_attack(dmg: float, posture_dmg: float, attacker: Node3D, kind: String = "normal") -> String:
	if state in [S.DEAD, S.REST, S.DEATHBLOW]:
		return "dodged"
	var to_attacker := U.flat(attacker.global_position - global_position).normalized()
	if state == S.DODGE and state_t > IFRAME_FROM and state_t < IFRAME_TO:
		if kind == "thrust" and dodge_dir.dot(to_attacker) > 0.5:
			Game.say("Перехоплення!", "info")
			Game.sfx("block", global_position + Vector3(0, 1, 0))
			Game.hitstop(0.12, 0.02)
			shake = maxf(shake, 0.3)
			return "mikiri"
		return "dodged"
	var facing := forward().dot(to_attacker) > 0.0
	var spark_pos := global_position + to_attacker * 0.7 + Vector3(0, 1.25, 0)
	if state == S.GUARD and facing and kind != "perilous":
		if guard_t <= deflect_window:
			posture = minf(posture + posture_dmg * 0.2, MAX_POSTURE - 1.0)
			posture_delay = POSTURE_DELAY * 0.5
			Game.sparks(spark_pos, Color(1.0, 0.8, 0.35), 34)
			Game.sfx("deflect", spark_pos)
			Game.hitstop(0.07, 0.03)
			shake = maxf(shake, 0.15)
			model.pulse(Color(1.0, 0.8, 0.3), 0.6)
			model.play("Block_Hit", 0.03, 2.5, true)
			guard_t = 0.0   # серію ударів можна парувати підряд, якщо тримати ритм
			return "deflect"
		# звичайний блок: здоров'я ціле, але постава росте
		posture += posture_dmg
		posture_delay = POSTURE_DELAY
		Game.sparks(spark_pos, Color(0.9, 0.6, 0.4), 10)
		Game.sfx("block", spark_pos, -4.0)
		model.play("Block_Hit", 0.05, 1.8, true)
		knockback = -to_attacker * 2.0
		velocity.x = knockback.x
		velocity.z = knockback.z
		if posture >= MAX_POSTURE:
			_break_posture(to_attacker)
		return "block"
	# пропущений удар
	hp -= dmg
	posture += posture_dmg * 0.5
	posture_delay = POSTURE_DELAY
	model.pulse(Color(1.0, 0.15, 0.1), 1.0)
	Game.sfx("hit", global_position + Vector3(0, 1, 0))
	shake = maxf(shake, 0.45)
	Game.hitstop(0.05)
	if hp <= 0.0:
		_die()
	elif posture >= MAX_POSTURE:
		_break_posture(to_attacker)
	else:
		_set_state(S.HITSTUN)
		queued = ""
		knockback = -to_attacker * 4.0
		model.play("Hit_A", 0.05, 1.2, true)
	return "hit"


func _break_posture(to_attacker: Vector3) -> void:
	_set_state(S.BROKEN)
	broken_time = 1.4
	posture = MAX_POSTURE * 0.5
	queued = ""
	knockback = -to_attacker * 3.0
	Game.sfx("broken", global_position + Vector3(0, 1, 0))
	Game.say("Поставу зламано!", "bad")
	model.play("Hit_B", 0.05, 0.6, true)


# --- Інші дії ----------------------------------------------------------------

func _start_dodge(dir: Vector3) -> void:
	_set_state(S.DODGE)
	if dir.length() > 0.1:
		dodge_dir = dir.normalized()
	else:
		dodge_dir = -forward()
	var local := visual.global_transform.basis.inverse() * dodge_dir
	var n := "Dodge_Forward"
	if absf(local.x) > absf(local.z):
		n = "Dodge_Right" if local.x > 0.0 else "Dodge_Left"
	elif local.z > 0.0:
		n = "Dodge_Backward"
	if lock_target == null:
		if dir.length() > 0.1:
			visual.rotation.y = U.yaw_to(dodge_dir)
			n = "Dodge_Forward"
		else:
			n = "Dodge_Backward"
	model.play(n, 0.05, model.anim_length(n) / DODGE_TIME, true)


func _state_dodge() -> void:
	var p := state_t / DODGE_TIME
	var spd := DODGE_SPEED * (1.0 - p * p)
	velocity.x = dodge_dir.x * spd
	velocity.z = dodge_dir.z * spd
	if state_t >= DODGE_TIME * 0.75 and queued in ["light_attack", "heavy_attack"]:
		_to_free()
		return
	if state_t >= DODGE_TIME:
		_to_free()


func _state_shoot(delta: float) -> void:
	_move_horizontal(Vector3.ZERO, 30.0, delta)
	var target := _shot_target()
	if target and state_t < PISTOL_FIRE_T:
		_face(target.global_position - global_position, 20.0, delta)
	if not hit_done and state_t >= PISTOL_FIRE_T:
		hit_done = true
		powder -= 1
		pistol_cd = PISTOL_RELOAD
		shake = maxf(shake, 0.3)
		var muzzle := global_position + forward() * 0.9 + Vector3(0, 1.3, 0)
		Game.sparks(muzzle, Color(1.0, 0.6, 0.2), 16)
		Game.sfx("shot", muzzle)
		if target:
			target.take_shot()
	if state_t >= PISTOL_TIME:
		_to_free()


func _shot_target() -> Enemy:
	if lock_target and global_position.distance_to(lock_target.global_position) < 25.0:
		return lock_target
	var best: Enemy = null
	var best_d := 25.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en.is_alive() and U.in_arc(global_position, forward(), en.global_position, 25.0, 40.0):
			var d := global_position.distance_to(en.global_position)
			if d < best_d:
				best_d = d
				best = en
	return best


func _state_heal(delta: float) -> void:
	_move_horizontal(_input_dir() * 1.4, 20.0, delta)
	if not hit_done and state_t >= HEAL_T:
		hit_done = true
		okovyta -= 1
		hp = minf(hp + HEAL_AMOUNT, max_hp)
		model.pulse(Color(1.0, 0.7, 0.3), 0.5)
	if state_t >= HEAL_TIME:
		_to_free()


func _deathblow_target() -> Enemy:
	var best: Enemy = null
	var best_d := 3.4
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en.can_be_deathblown():
			var d := U.flat(en.global_position - global_position).length()
			if d < best_d:
				best_d = d
				best = en
	return best


func _start_deathblow(t: Enemy) -> void:
	_set_state(S.DEATHBLOW)
	db_target = t
	t.begin_deathblow()
	var to := U.flat(t.global_position - global_position)
	visual.rotation.y = U.yaw_to(to)
	model.play_timed("1H_Melee_Attack_Stab", DEATHBLOW_T)


func _state_deathblow(delta: float) -> void:
	if db_target and state_t < DEATHBLOW_T:
		var to := U.flat(db_target.global_position - global_position)
		if to.length() > 1.4:
			_move_horizontal(to.normalized() * 8.0, 80.0, delta)
		else:
			_move_horizontal(Vector3.ZERO, 80.0, delta)
	else:
		_move_horizontal(Vector3.ZERO, 40.0, delta)
	if not hit_done and state_t >= DEATHBLOW_T:
		hit_done = true
		if db_target:
			Game.hitstop(0.18, 0.02)
			shake = maxf(shake, 0.6)
			Game.sfx("deathblow", db_target.global_position + Vector3(0, 1, 0))
			Game.sparks(db_target.global_position + Vector3(0, 1.2, 0), Color(0.8, 0.05, 0.05), 40)
			db_target.finish_deathblow()
	if state_t >= DEATHBLOW_TIME:
		db_target = null
		_to_free()


func _die() -> void:
	hp = 0.0
	_set_state(S.DEAD)
	lock_target = null
	model.play("Death_A", 0.1)
	Game.player_died.emit(global_position)


func respawn(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	refill()
	visual.rotation.y = 0.0
	cam_yaw = 0.0
	cam_pitch = -0.38
	cam_yaw_target = 0.0
	cam_pitch_target = -0.38
	cam_pivot.global_position = pos + Vector3(0, 1.6, 0)
	lock_target = null
	_to_free()


func refill() -> void:
	max_hp = Game.max_hp()
	okovyta_max = Game.flask_size()
	hp = max_hp
	posture = 0.0
	okovyta = okovyta_max
	powder = powder_max
	pistol_cd = 0.0


func start_rest() -> void:
	_set_state(S.REST)
	lock_target = null
	model.play("Sit_Floor_Down", 0.2)


func end_rest() -> void:
	_to_free()


func is_dead() -> bool:
	return state == S.DEAD


# --- Лок-он ------------------------------------------------------------------

func _toggle_lock() -> void:
	if lock_target:
		lock_target = null
		return
	var best: Enemy = null
	var best_score := INF
	var cf := cam_forward()
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if not en.is_alive():
			continue
		var to := U.flat(en.global_position - global_position)
		var d := to.length()
		if d > 22.0:
			continue
		var ang := cf.angle_to(to.normalized()) if d > 0.1 else 0.0
		if ang > deg_to_rad(70.0):
			continue
		var score := d + ang * 12.0
		if score < best_score:
			best_score = score
			best = en
	lock_target = best


## Перемкнути ціль ліворуч/праворуч (рух мишею або правим стіком під час захоплення).
func _switch_lock(dir: float) -> void:
	if lock_target == null or lock_switch_cd > 0.0:
		return
	lock_switch_cd = 0.35
	var right := camera.global_transform.basis.x
	var best: Enemy = null
	var best_score := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en == lock_target or not en.is_alive():
			continue
		var to := U.flat(en.global_position - global_position)
		if to.length() > 22.0:
			continue
		var side := to.normalized().dot(right) - U.flat(lock_target.global_position - global_position).normalized().dot(right)
		if side * dir <= 0.05:
			continue
		var score := absf(side) * 10.0 + to.length() * 0.3
		if score < best_score:
			best_score = score
			best = en
	if best:
		lock_target = best


func _validate_lock() -> void:
	if lock_target and (not lock_target.is_alive() or global_position.distance_to(lock_target.global_position) > 28.0):
		lock_target = null


# --- Допоміжне ---------------------------------------------------------------

func _input_dir() -> Vector3:
	var inp := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var d := Basis(Vector3.UP, cam_yaw) * Vector3(inp.x, 0, inp.y)
	return d.normalized() if d.length() > 1.0 else d


func _move_horizontal(target: Vector3, accel: float, delta: float) -> void:
	var h := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3(target.x, 0, target.z), accel * delta)
	velocity.x = h.x
	velocity.z = h.z


func _face(dir: Vector3, speed: float, delta: float) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	visual.rotation.y = lerp_angle(visual.rotation.y, U.yaw_to(dir), clampf(speed * delta, 0.0, 1.0))


func _set_state(s: int) -> void:
	state = s
	state_t = 0.0
	hit_done = false
	sprinting = false


func _to_free() -> void:
	_set_state(S.FREE)


func _update_camera(delta: float) -> void:
	var target := global_position + Vector3(0, 1.6, 0)
	if lock_target:
		# у бою кадр між козаком і ворогом, щоб голова козака не закривала супротивника
		target = target.lerp(lock_target.global_position + Vector3(0, 1.3, 0), 0.35)
	cam_pivot.global_position = cam_pivot.global_position.lerp(target, 1.0 - exp(-12.0 * delta))
	var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	lock_switch_cd -= delta
	if lock_target == null:
		# правий стік: квадратична крива — точні малі рухи, швидкі великі
		cam_yaw_target -= stick.x * absf(stick.x) * Game.pad_sens * delta
		cam_pitch_target = clampf(cam_pitch_target - stick.y * absf(stick.y) * Game.pad_sens * 0.6 * delta, -1.1, 0.45)
		cam_yaw = lerp_angle(cam_yaw, cam_yaw_target, 1.0 - exp(-18.0 * delta))
		cam_pitch = lerpf(cam_pitch, cam_pitch_target, 1.0 - exp(-18.0 * delta))
	else:
		if absf(stick.x) > 0.8 and lock_switch_cd <= 0.0:
			_switch_lock(signf(stick.x))
		cam_yaw_target = cam_yaw
		cam_pitch_target = cam_pitch
	if lock_target:
		var to := U.flat(lock_target.global_position - global_position)
		if to.length() > 0.5:
			cam_yaw = lerp_angle(cam_yaw, U.yaw_to(to), 1.0 - exp(-8.0 * delta))
		cam_pitch = lerpf(cam_pitch, -0.5, 1.0 - exp(-4.0 * delta))
	cam_pivot.rotation = Vector3(0, cam_yaw, 0)
	cam_pitch_node.rotation = Vector3(cam_pitch, 0, 0)
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.12
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.12
	shake = maxf(shake - delta * 2.5, 0.0)
