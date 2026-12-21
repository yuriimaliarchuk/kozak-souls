class_name SpokutaDrop
extends Node3D
## Спокута, що лишилася на місці смерті. Підбирається дотиком; друга смерть — і вона пропала.

var amount := 0
var orb: MeshInstance3D
var t := 0.0


func setup(n: int, pos: Vector3) -> SpokutaDrop:
	amount = n
	position = pos
	return self


func _ready() -> void:
	orb = U.mesh(self, U.sphere(0.22), U.mat(Color(1, 0.9, 0.6), Color(1.0, 0.8, 0.35), 4.0), Vector3(0, 0.8, 0))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.5)
	l.omni_range = 5.0
	l.light_energy = 1.5
	l.position.y = 0.8
	add_child(l)


func _process(delta: float) -> void:
	t += delta
	orb.position.y = 0.8 + sin(t * 2.5) * 0.12
	var p: Player = Game.player
	if p and not p.is_dead() and global_position.distance_to(p.global_position) < 1.4:
		Game.add_spokuta(amount)
		Game.say("Ти повернув спокуту: %d" % amount, "info")
		Game.dropped = null
		queue_free()
