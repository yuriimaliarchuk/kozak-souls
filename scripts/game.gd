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


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
