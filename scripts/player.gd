class_name Player
extends CharacterBody3D
## Козак: рух, камера від третьої особи, лок-он, шабля, перекид, парування, пістоль, оковита.

enum S { FREE, ATTACK, DODGE, PARRY, SHOOT, HEAL, HITSTUN, DEAD, REST }

const MAX_HP := 100.0
const MAX_ST := 100.0
const WALK := 4.4
const RUN := 7.2
const GRAVITY := 22.0
const ST_REGEN := 40.0
const ST_DELAY := 0.6

const DODGE_TIME := 0.5
const DODGE_SPEED := 10.0
const DODGE_COST := 20.0
const IFRAME_FROM := 0.04
const IFRAME_TO := 0.36

const PARRY_WINDOW := 0.22
const PARRY_TIME := 0.55
const PARRY_COST := 10.0

const PISTOL_FIRE_T := 0.35
const PISTOL_TIME := 0.8
const PISTOL_RELOAD := 3.0
const PISTOL_DMG := 30.0
const PISTOL_CRIT := 130.0

const HEAL_T := 0.6
const HEAL_TIME := 1.0
const HEAL_AMOUNT := 45.0

## Удари шаблею. hit_t — момент влучання, combo_open — коли можна вводити наступну дію.
const ATTACKS := {
	"light": {"stamina": 16.0, "hit_t": 0.2, "total": 0.52, "combo_open": 0.3, "dmg": 18.0, "poise": 12.0, "reach": 2.5, "arc": 110.0, "step": 3.5},
	"heavy": {"stamina": 30.0, "hit_t": 0.5, "total": 1.0, "combo_open": 0.75, "dmg": 42.0, "poise": 40.0, "reach": 2.8, "arc": 130.0, "step": 4.0},
}

var hp := MAX_HP
var stamina := MAX_ST
var okovyta := 3
var okovyta_max := 3
var powder := 3
var powder_max := 3

var state: int = S.FREE
var state_t := 0.0
var st_delay := 0.0
var cur_attack := ""
var combo := 0
var queued := ""
var hit_done := false
var dodge_dir := Vector3.ZERO
var dodge_roll := true
var knockback := Vector3.ZERO
var pistol_cd := 0.0
var lock_target: Node3D = null
var near_vatra: Node = null
var sprinting := false

# камера
var cam_yaw := 0.0
var cam_pitch := -0.38
var cam_pivot: Node3D
var cam_pitch_node: Node3D
var cam_arm: SpringArm3D
var camera: Camera3D
var shake := 0.0

# візуал
var visual: Node3D       # поворот за напрямком
var tumble: Node3D       # перекид / падіння
var sabre_pivot: Node3D
var pistol_pivot: Node3D
var flash_light: OmniLight3D
var coat_mat: StandardMaterial3D
var hurt_flash := 0.0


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

	_build_visual()
	_build_camera()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_visual() -> void:
	visual = Node3D.new()
	add_child(visual)
	tumble = Node3D.new()
	tumble.position.y = 0.9
	visual.add_child(tumble)

	coat_mat = U.mat(Color(0.55, 0.12, 0.1))        # червоний жупан
	var dark := U.mat(Color(0.12, 0.1, 0.09))       # шаровари/чоботи
	var skin := U.mat(Color(0.85, 0.66, 0.52))
	var sash := U.mat(Color(0.15, 0.3, 0.6))
	var steel := U.mat(Color(0.75, 0.78, 0.8), Color.BLACK, 0.0, 0.3)
	steel.metallic = 0.8

	U.mesh(tumble, U.capsule(0.36, 1.25), coat_mat, Vector3(0, 0.05, 0))
	U.mesh(tumble, U.cylinder(0.37, 0.37, 0.14), sash, Vector3(0, 0.0, 0))
	U.mesh(tumble, U.box(Vector3(0.22, 0.55, 0.24)), dark, Vector3(-0.15, -0.62, 0))
	U.mesh(tumble, U.box(Vector3(0.22, 0.55, 0.24)), dark, Vector3(0.15, -0.62, 0))
	U.mesh(tumble, U.sphere(0.21), skin, Vector3(0, 0.82, 0))
	U.mesh(tumble, U.box(Vector3(0.05, 0.05, 0.28)), dark, Vector3(0, 1.03, 0.08), Vector3(-30, 0, 0))  # оселедець
	U.mesh(tumble, U.box(Vector3(0.3, 0.03, 0.04)), dark, Vector3(0, 0.74, -0.19))                     # вуса

	sabre_pivot = Node3D.new()
	sabre_pivot.position = Vector3(0.38, 0.35, -0.05)
	tumble.add_child(sabre_pivot)
	U.mesh(sabre_pivot, U.box(Vector3(0.07, 0.12, 0.18)), dark, Vector3(0, 0, -0.05))
	U.mesh(sabre_pivot, U.box(Vector3(0.025, 0.07, 1.0)), steel, Vector3(0, 0, -0.62), Vector3(0, 0, 0))

	pistol_pivot = Node3D.new()
	pistol_pivot.position = Vector3(-0.38, 0.35, -0.05)
	pistol_pivot.visible = false
	tumble.add_child(pistol_pivot)
	U.mesh(pistol_pivot, U.box(Vector3(0.06, 0.06, 0.45)), dark, Vector3(0, 0, -0.3))
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.7, 0.3)
	flash_light.omni_range = 6.0
	flash_light.light_energy = 0.0
	flash_light.position = Vector3(0, 0, -0.6)
	pistol_pivot.add_child(flash_light)


func _build_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	cam_pivot.global_position = global_position + Vector3(0, 1.6, 0)
	cam_pitch_node = Node3D.new()
	cam_pivot.add_child(cam_pitch_node)
	cam_arm = SpringArm3D.new()
	cam_arm.spring_length = 5.2
	cam_arm.collision_mask = 1
	cam_arm.margin = 0.2
	cam_arm.position = Vector3(0.8, 0, 0)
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
			cam_yaw -= event.relative.x * 0.003
			cam_pitch = clampf(cam_pitch - event.relative.y * 0.003, -1.1, 0.45)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("lock_on"):
		_toggle_lock()


func forward() -> Vector3:
	return -visual.global_transform.basis.z


func cam_forward() -> Vector3:
	return Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))


# --- Основний цикл -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	state_t += delta
	pistol_cd = maxf(pistol_cd - delta, 0.0)
	st_delay -= delta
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
		S.DODGE:
			_state_dodge(delta)
		S.PARRY:
			_move_horizontal(Vector3.ZERO, 30.0, delta)
			if state_t >= PARRY_TIME:
				_to_free()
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
		S.DEAD, S.REST:
			_move_horizontal(Vector3.ZERO, 20.0, delta)

	# витривалість відновлюється лише коли козак не витрачає її
	var regen_ok := state in [S.FREE, S.HEAL, S.HITSTUN] and not sprinting
	if regen_ok and st_delay <= 0.0:
		var rate := ST_REGEN * (0.5 if state == S.HEAL else 1.0)
		stamina = minf(stamina + rate * delta, MAX_ST)

	move_and_slide()


func _process(delta: float) -> void:
	_update_camera(delta)
	_update_visual(delta)


func _buffer_inputs() -> void:
	if state == S.DEAD or state == S.REST:
		return
	for a in ["light_attack", "heavy_attack", "dodge"]:
		if Input.is_action_just_pressed(a):
			queued = a


func _state_free(delta: float) -> void:
	var inp := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(inp.x, 0, inp.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	sprinting = Input.is_action_pressed("sprint") and dir.length() > 0.2 and stamina > 1.0
	if sprinting:
		stamina = maxf(stamina - 14.0 * delta, 0.0)
		st_delay = ST_DELAY * 0.5
	var speed := RUN if sprinting else WALK
	_move_horizontal(dir * speed, 30.0, delta)

	if lock_target and not sprinting:
		_face(lock_target.global_position - global_position, 14.0, delta)
	elif dir.length() > 0.1:
		_face(dir, 12.0, delta)

	# дії
	if queued != "":
		var q := queued
		queued = ""
		if q == "light_attack" and stamina > 0.0:
			_start_attack("light")
			return
		if q == "heavy_attack" and stamina > 0.0:
			_start_attack("heavy")
			return
		if q == "dodge" and stamina > 0.0:
			_start_dodge(dir)
			return
	if Input.is_action_just_pressed("parry") and stamina > 0.0:
		_set_state(S.PARRY)
		_use_stamina(PARRY_COST)
		if lock_target:
			_face(lock_target.global_position - global_position, 100.0, 1.0)
	elif Input.is_action_just_pressed("pistol"):
		if powder <= 0:
			Game.say("Немає пороху. Поповни біля ватри.", "bad")
		elif pistol_cd > 0.0:
			Game.say("Пістоль ще не перезаряджено", "bad")
		else:
			_set_state(S.SHOOT)
			pistol_pivot.visible = true
	elif Input.is_action_just_pressed("heal"):
		if okovyta > 0:
			_set_state(S.HEAL)
		else:
			Game.say("Фляга порожня", "bad")
	elif Input.is_action_just_pressed("interact") and near_vatra:
		Game.rest_requested.emit(near_vatra)
	elif Input.is_action_just_pressed("offer") and near_vatra:
		Game.offer_requested.emit(near_vatra)


func _start_attack(kind: String) -> void:
	var chaining := state == S.ATTACK
	var a: Dictionary = ATTACKS[kind]
	_set_state(S.ATTACK)
	cur_attack = kind
	hit_done = false
	combo = combo + 1 if chaining else 0
	_use_stamina(a["stamina"])
	if lock_target:
		_face(lock_target.global_position - global_position, 100.0, 1.0)


func _state_attack(delta: float) -> void:
	var a: Dictionary = ATTACKS[cur_attack]
	var hit_t: float = a["hit_t"]
	if state_t < hit_t:
		if lock_target:
			_face(lock_target.global_position - global_position, 10.0, delta)
		_move_horizontal(forward() * float(a["step"]), 60.0, delta)
	else:
		_move_horizontal(Vector3.ZERO, 25.0, delta)
	if not hit_done and state_t >= hit_t:
		hit_done = true
		_melee(a)
	if state_t >= float(a["combo_open"]) and queued != "":
		var q := queued
		queued = ""
		if q == "light_attack" and stamina > 0.0:
			_start_attack("light")
			return
		if q == "heavy_attack" and stamina > 0.0:
			_start_attack("heavy")
			return
		if q == "dodge" and stamina > 0.0:
			_start_dodge(_input_dir())
			return
	if state_t >= float(a["total"]):
		combo = 0
		_to_free()


func _melee(a: Dictionary) -> void:
	var landed := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_alive() and U.in_arc(global_position, forward(), e.global_position, a["reach"], a["arc"]):
			e.take_hit(a["dmg"], a["poise"])
			landed = true
	if landed:
		Game.hitstop(0.06 if cur_attack == "heavy" else 0.04)
		shake = maxf(shake, 0.35 if cur_attack == "heavy" else 0.2)


func _start_dodge(dir: Vector3) -> void:
	_set_state(S.DODGE)
	_use_stamina(DODGE_COST)
	if dir.length() > 0.1:
		dodge_dir = dir.normalized()
		dodge_roll = true
		visual.rotation.y = U.yaw_to(dodge_dir)
	else:
		dodge_dir = -forward()   # відскок назад
		dodge_roll = false


func _state_dodge(delta: float) -> void:
	var p := state_t / DODGE_TIME
	var spd := DODGE_SPEED * (1.0 - p * p) if dodge_roll else DODGE_SPEED * 0.75 * (1.0 - p)
	velocity.x = dodge_dir.x * spd
	velocity.z = dodge_dir.z * spd
	if state_t >= DODGE_TIME * 0.75 and queued in ["light_attack", "heavy_attack"]:
		_to_free()   # атака одразу після перекиду обробиться у FREE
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
		flash_light.light_energy = 6.0
		shake = maxf(shake, 0.3)
		if target:
			if target.is_staggered():
				target.take_shot(PISTOL_CRIT)
				Game.say("Критичний постріл!", "info")
				Game.hitstop(0.12)
			else:
				target.take_shot(PISTOL_DMG)
	if state_t >= PISTOL_TIME:
		pistol_pivot.visible = false
		_to_free()


func _shot_target() -> Node3D:
	if lock_target and global_position.distance_to(lock_target.global_position) < 25.0:
		return lock_target
	var best: Node3D = null
	var best_d := 25.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_alive() and U.in_arc(global_position, forward(), e.global_position, 25.0, 40.0):
			var d := global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	return best


func _state_heal(delta: float) -> void:
	var inp := _input_dir()
	_move_horizontal(inp * 1.4, 20.0, delta)
	if not hit_done and state_t >= HEAL_T:
		hit_done = true
		okovyta -= 1
		hp = minf(hp + HEAL_AMOUNT, MAX_HP)
	if state_t >= HEAL_TIME:
		_to_free()


# --- Отримання ударів --------------------------------------------------------

## Повертає "dodged", "parried" або "hit".
func receive_attack(dmg: float, attacker: Node3D, parryable: bool) -> String:
	if state == S.DEAD or state == S.REST:
		return "dodged"
	if state == S.DODGE and state_t > IFRAME_FROM and state_t < IFRAME_TO:
		return "dodged"
	var to_attacker := U.flat(attacker.global_position - global_position).normalized()
	if state == S.PARRY and state_t <= PARRY_WINDOW and forward().dot(to_attacker) > 0.2:
		if parryable:
			Game.hitstop(0.1, 0.02)
			shake = maxf(shake, 0.25)
			Game.say("Парування!", "info")
			return "parried"
	hp -= dmg
	hurt_flash = 0.25
	shake = maxf(shake, 0.5)
	Game.hitstop(0.05)
	if hp <= 0.0:
		_die()
	else:
		_set_state(S.HITSTUN)
		queued = ""
		pistol_pivot.visible = false
		knockback = -to_attacker * 4.0
	return "hit"


func _die() -> void:
	hp = 0.0
	_set_state(S.DEAD)
	lock_target = null
	pistol_pivot.visible = false
	var tw := create_tween()
	tw.tween_property(tumble, "rotation:x", PI * 0.5, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(tumble, "position:y", 0.35, 0.6)
	Game.player_died.emit(global_position)


func respawn(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	refill()
	tumble.rotation = Vector3.ZERO
	tumble.position.y = 0.9
	visual.rotation.y = 0.0
	cam_yaw = 0.0
	cam_pitch = -0.38
	cam_pivot.global_position = pos + Vector3(0, 1.6, 0)
	lock_target = null
	_to_free()


func refill() -> void:
	hp = MAX_HP
	stamina = MAX_ST
	okovyta = okovyta_max
	powder = powder_max
	pistol_cd = 0.0


func start_rest() -> void:
	_set_state(S.REST)
	lock_target = null


func end_rest() -> void:
	_to_free()


func is_dead() -> bool:
	return state == S.DEAD


# --- Лок-он ------------------------------------------------------------------

func _toggle_lock() -> void:
	if lock_target:
		lock_target = null
		return
	var best: Node3D = null
	var best_score := INF
	var cf := cam_forward()
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive():
			continue
		var to := U.flat(e.global_position - global_position)
		var d := to.length()
		if d > 22.0:
			continue
		var ang := cf.angle_to(to.normalized()) if d > 0.1 else 0.0
		if ang > deg_to_rad(70.0):
			continue
		var score := d + ang * 12.0
		if score < best_score:
			best_score = score
			best = e
	lock_target = best


func _validate_lock() -> void:
	if lock_target and (not lock_target.is_alive() or global_position.distance_to(lock_target.global_position) > 28.0):
		lock_target = null


# --- Допоміжне ---------------------------------------------------------------

func _input_dir() -> Vector3:
	var inp := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return Basis(Vector3.UP, cam_yaw) * Vector3(inp.x, 0, inp.y)


func _move_horizontal(target: Vector3, accel: float, delta: float) -> void:
	var h := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3(target.x, 0, target.z), accel * delta)
	velocity.x = h.x
	velocity.z = h.z


func _face(dir: Vector3, speed: float, delta: float) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	visual.rotation.y = lerp_angle(visual.rotation.y, U.yaw_to(dir), clampf(speed * delta, 0.0, 1.0))


func _use_stamina(n: float) -> void:
	stamina = maxf(stamina - n, 0.0)
	st_delay = ST_DELAY


func _set_state(s: int) -> void:
	state = s
	state_t = 0.0
	hit_done = false
	sprinting = false


func _to_free() -> void:
	_set_state(S.FREE)


# --- Камера і процедурна анімація --------------------------------------------

func _update_camera(delta: float) -> void:
	var target := global_position + Vector3(0, 1.6, 0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(target, 1.0 - exp(-12.0 * delta))
	if lock_target:
		var to := U.flat(lock_target.global_position - global_position)
		if to.length() > 0.5:
			cam_yaw = lerp_angle(cam_yaw, U.yaw_to(to), 1.0 - exp(-8.0 * delta))
		cam_pitch = lerpf(cam_pitch, -0.42, 1.0 - exp(-4.0 * delta))
	cam_pivot.rotation = Vector3(0, cam_yaw, 0)
	cam_pitch_node.rotation = Vector3(cam_pitch, 0, 0)
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.12
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.12
	shake = maxf(shake - delta * 2.5, 0.0)


func _update_visual(delta: float) -> void:
	# спалах пістоля
	flash_light.light_energy = maxf(flash_light.light_energy - delta * 40.0, 0.0)
	# червоний спалах при пораненні
	hurt_flash = maxf(hurt_flash - delta, 0.0)
	coat_mat.emission_enabled = hurt_flash > 0.0
	coat_mat.emission = Color(1, 0.2, 0.1)
	coat_mat.emission_energy_multiplier = hurt_flash * 8.0

	var rest_pose := Vector3(-0.8, 0.25, 0.0)
	var target_rot := rest_pose
	match state:
		S.ATTACK:
			var a: Dictionary = ATTACKS[cur_attack]
			var p := clampf(state_t / float(a["hit_t"]), 0.0, 1.0)
			var e := ease(p, 0.4)
			if cur_attack == "light":
				var side := 1.0 if combo % 2 == 0 else -1.0
				target_rot = Vector3(-0.15, lerpf(-1.7 * side, 1.5 * side, e), 0.0)
			else:
				target_rot = Vector3(lerpf(2.4, -0.9, e), 0.0, 0.0)
			sabre_pivot.rotation = target_rot
		S.PARRY:
			sabre_pivot.rotation = Vector3(0.35, 1.2, 1.2)
		S.SHOOT:
			pistol_pivot.rotation = Vector3(0, 0, 0)
			sabre_pivot.rotation = sabre_pivot.rotation.lerp(rest_pose, 10.0 * delta)
		S.DODGE:
			if dodge_roll:
				tumble.rotation.x = -TAU * clampf(state_t / DODGE_TIME, 0.0, 1.0)
				tumble.position.y = 0.9 - sin(clampf(state_t / DODGE_TIME, 0.0, 1.0) * PI) * 0.45
		S.HEAL:
			sabre_pivot.rotation = sabre_pivot.rotation.lerp(rest_pose, 10.0 * delta)
			tumble.rotation.x = lerpf(tumble.rotation.x, 0.35 if state_t < HEAL_T else 0.0, 10.0 * delta)
		S.DEAD:
			pass
		_:
			sabre_pivot.rotation = sabre_pivot.rotation.lerp(rest_pose, 12.0 * delta)
	if state != S.DODGE and state != S.DEAD and state != S.HEAL:
		tumble.rotation.x = lerpf(tumble.rotation.x, 0.0, 15.0 * delta)
		tumble.position.y = lerpf(tumble.position.y, 0.9, 15.0 * delta)
