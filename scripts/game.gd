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


# --- Керування ---------------------------------------------------------------

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT],
		"dodge": [KEY_SPACE],
		"parry": [KEY_Q],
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
		"heavy_attack": MOUSE_BUTTON_RIGHT,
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
