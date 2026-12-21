class_name Ghost
extends Node3D
## Привид побратима: сидить, світиться синім. E — вислухати кілька реплік, потім розвіюється
## і лишає трохи спокути. Подача сюжету уривками, як у жанрі.

var id := ""
var title := ""
var lines: Array = []
var reward := 40
var model: CharModel
var talking := false
var done := false
var near := false


func setup(p_id: String, p_title: String, pos: Vector3, yaw_deg: float, p_lines: Array, p_reward: int = 40) -> Ghost:
	id = p_id
	title = p_title
	position = pos
	rotation_degrees.y = yaw_deg
	lines = p_lines
	reward = p_reward
	return self


func _ready() -> void:
	add_to_group("ghosts")
	if Game.talked.has(id):
		queue_free()
		return
	model = CharModel.new().setup("res://assets/kaykit/Rogue.glb", 0.9,
		["Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable"], "", "", true)
	add_child(model)
	model.play("Sit_Floor_Idle", 0.0)
	var l := OmniLight3D.new()
	l.light_color = Color(0.45, 0.65, 1.0)
	l.light_energy = 1.2
	l.omni_range = 4.0
	l.position.y = 1.0
	add_child(l)


func _process(_delta: float) -> void:
	if done or talking:
		return
	var p: Player = Game.player
	if p == null:
		return
	near = global_position.distance_to(p.global_position) < 3.0 and not p.is_dead()
	if near and p.state == Player.S.FREE and Input.is_action_just_pressed("interact"):
		_talk()


func prompt() -> String:
	return "E — вислухати: %s" % title if near and not talking and not done else ""


func _talk() -> void:
	talking = true
	near = false
	for line in lines:
		Game.say("%s: %s" % [title, line], "dialog")
		await get_tree().create_timer(4.2).timeout
	done = true
	Game.talked[id] = true
	Game.add_spokuta(reward)
	Game.say("Привид розвіявся. Спокута +%d" % reward, "info")
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1, 0.01, 1), 1.2)
	tw.tween_callback(queue_free)
