extends Node
## Глобальний стан гри (autoload "Game"): спокута, Січ, точка відродження, керування.

signal spokuta_changed
signal notify(text: String, kind: String)  # kind: info | big | bad | memory
signal player_died(pos: Vector3)
signal rest_requested(vatra: Node)
signal offer_requested(vatra: Node)

## Скільки спокути треба віддати, щоб Січ підійшла впритул (повна гра).
const SICH_GOAL := 1500.0
const SICH_FAR := 900.0
const SICH_NEAR := 160.0

var spokuta := 0          # при собі — губиться при смерті
var offered := 0          # віддана Січі назавжди
var boss_defeated := false
var respawn_point := Vector3(0, 0, 2.5)
var player: Node = null
var dropped: Node = null  # спокута, що лежить на місці смерті

# прокачка біля ватри (за спокуту)
var lvl_strength := 0
var lvl_health := 0
var lvl_flask := 0
var talked := {}           # з якими привидами вже говорили
var mouse_sens := 0.0018
var pad_sens := 2.4


func dmg_mult() -> float:
	return 1.0 + 0.12 * lvl_strength


func max_hp() -> float:
	return 100.0 + 15.0 * lvl_health


func flask_size() -> int:
	return 3 + lvl_flask


func upgrade_cost(lvl: int) -> int:
	return int(80.0 * pow(1.5, lvl))


## Біля ватри нечисть не чіпає козака — безпечне місце.
const SAFE_RADIUS := 9.0

func is_safe(pos: Vector3) -> bool:
	for v in get_tree().get_nodes_in_group("vatras"):
		if U.flat(v.global_position - pos).length() < SAFE_RADIUS:
			return true
	return false


func has_pad() -> bool:
	return Input.get_connected_joypads().size() > 0


func _enter_tree() -> void:
	_setup_input()


func add_spokuta(n: int) -> void:
	spokuta += n
	spokuta_changed.emit()


func offer_all() -> int:
	var n := spokuta
	offered += n
	spokuta = 0
	spokuta_changed.emit()
	return n


## 0..1 — наскільки Січ наблизилась. Віддана спокута важить повністю, та що при собі — наполовину.
func sich_progress() -> float:
	return clampf((offered + spokuta * 0.5) / SICH_GOAL, 0.0, 1.0)


func sich_distance() -> float:
	return lerpf(SICH_FAR, SICH_NEAR, sich_progress())


## Коротка «зупинка часу» при влучанні — головне відчуття ваги удару.
func hitstop(duration: float = 0.06, time_scale: float = 0.05) -> void:
	Engine.time_scale = time_scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func say(text: String, kind: String = "info") -> void:
	notify.emit(text, kind)


# --- Ефекти ------------------------------------------------------------------

func sfx(kind: String, pos: Vector3, volume_db: float = 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = Sfx.get_stream(kind)
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.93, 1.07)
	p.unit_size = 12.0
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)


## Сноп іскор (парування, блок).
func sparks(pos: Vector3, col: Color = Color(1.0, 0.75, 0.3), amount: int = 26) -> void:
	var s := CPUParticles3D.new()
	s.one_shot = true
	s.explosiveness = 1.0
	s.amount = amount
	s.lifetime = 0.35
	s.spread = 180.0
	s.direction = Vector3.UP
	s.initial_velocity_min = 3.0
	s.initial_velocity_max = 8.0
	s.gravity = Vector3(0, -12, 0)
	s.scale_amount_min = 0.4
	s.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = col
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	s.mesh = q
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 4.0
	l.omni_range = 4.0
	s.add_child(l)
	get_tree().current_scene.add_child(s)
	s.global_position = pos
	s.emitting = true
	var tw := s.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.25)
	tw.tween_interval(0.5)
	tw.tween_callback(s.queue_free)


# --- Керування ---------------------------------------------------------------

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT],
		"dodge": [KEY_SPACE],
		"heavy_attack": [KEY_Q],
		"guard": [KEY_CTRL],
		"pistol": [KEY_F],
		"heal": [KEY_R],
		"interact": [KEY_E],
		"offer": [KEY_G],
		"lock_on": [KEY_TAB],
		"help": [KEY_H],
		"release_mouse": [KEY_ESCAPE],
		"menu_up": [KEY_W, KEY_UP],
		"menu_down": [KEY_S, KEY_DOWN],
		"menu_ok": [KEY_E, KEY_ENTER],
		"menu_back": [KEY_ESCAPE, KEY_BACKSPACE],
		"sens_down": [KEY_MINUS],
		"sens_up": [KEY_EQUAL],
	}
	for action in keys:
		_ensure(action)
		for k in keys[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
	var mouse := {
		"light_attack": MOUSE_BUTTON_LEFT,
		"guard": MOUSE_BUTTON_RIGHT,
		"lock_on": MOUSE_BUTTON_MIDDLE,
	}
	for action in mouse:
		_ensure(action)
		var m := InputEventMouseButton.new()
		m.button_index = mouse[action]
		InputMap.action_add_event(action, m)
	_setup_pad()


## Геймпад (розкладка як у Sekiro): RB удар, RT важкий, LB блок, B ухилення, LT пістоль,
## X оковита, A ватра/взаємодія, Y віддати спокуту, R3 захоплення цілі, L3 біг, Back підказки.
func _setup_pad() -> void:
	var buttons := {
		"light_attack": JOY_BUTTON_RIGHT_SHOULDER, "guard": JOY_BUTTON_LEFT_SHOULDER,
		"dodge": JOY_BUTTON_B, "heal": JOY_BUTTON_X, "interact": JOY_BUTTON_A, "offer": JOY_BUTTON_Y,
		"lock_on": JOY_BUTTON_RIGHT_STICK, "sprint": JOY_BUTTON_LEFT_STICK, "help": JOY_BUTTON_BACK,
		"menu_up": JOY_BUTTON_DPAD_UP, "menu_down": JOY_BUTTON_DPAD_DOWN, "menu_ok": JOY_BUTTON_A,
		"menu_back": JOY_BUTTON_B,
	}
	for action in buttons:
		_ensure(action)
		var b := InputEventJoypadButton.new()
		b.button_index = buttons[action]
		InputMap.action_add_event(action, b)
	var axes := {
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
		"cam_left": [JOY_AXIS_RIGHT_X, -1.0], "cam_right": [JOY_AXIS_RIGHT_X, 1.0],
		"cam_up": [JOY_AXIS_RIGHT_Y, -1.0], "cam_down": [JOY_AXIS_RIGHT_Y, 1.0],
		"heavy_attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "pistol": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	}
	for action in axes:
		_ensure(action)
		InputMap.action_set_deadzone(action, 0.25)
		var m := InputEventJoypadMotion.new()
		m.axis = axes[action][0]
		m.axis_value = axes[action][1]
		InputMap.action_add_event(action, m)


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
