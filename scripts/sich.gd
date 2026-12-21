class_name Sich
extends Node3D
## Січ на обрії. Завжди стоїть на однаковій відстані попереду гравця — до неї неможливо дійти.
## Відстань залежить лише від спокути (Game.sich_distance), тому смерть видимо відштовхує її.

var dist := 900.0


func _ready() -> void:
	dist = Game.sich_distance()
	var wood := U.mat(Color(0.3, 0.22, 0.15))
	var white := U.mat(Color(0.85, 0.82, 0.75))
	var gold := U.mat(Color(1.0, 0.8, 0.35), Color(1.0, 0.75, 0.3), 2.5, 0.3)
	gold.metallic = 1.0
	# частокіл
	U.mesh(self, U.box(Vector3(160, 9, 3)), wood, Vector3(0, 4.5, 0))
	for x in [-80, -40, 40, 80]:
		U.mesh(self, U.box(Vector3(9, 16, 9)), wood, Vector3(x, 8, 0))
		U.mesh(self, U.cylinder(0.0, 7.0, 7.0, 4), wood, Vector3(x, 19.5, 0))
	# Покровська церква з трьома золотими банями
	U.mesh(self, U.box(Vector3(30, 22, 22)), white, Vector3(0, 11, -14))
	U.mesh(self, U.box(Vector3(12, 14, 12)), white, Vector3(0, 29, -14))
	for x: int in [-11, 0, 11]:
		var big: bool = x == 0
		var r := 6.0 if big else 4.2
		var y := 40.0 if big else 26.0
		U.mesh(self, U.sphere(r), gold, Vector3(x, y, -14), Vector3.ZERO, Vector3(1, 1.3, 1))
		U.mesh(self, U.box(Vector3(0.6, 7, 0.6)), gold, Vector3(x, y + r * 1.3 + 3.0, -14))
		U.mesh(self, U.box(Vector3(3.5, 0.6, 0.6)), gold, Vector3(x, y + r * 1.3 + 4.2, -14))
	# м'яке сяйво над Січчю
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.85, 0.55)
	glow.omni_range = 120.0
	glow.light_energy = 3.0
	glow.position = Vector3(0, 50, -14)
	add_child(glow)


func _process(delta: float) -> void:
	var p: Player = Game.player
	if p == null:
		return
	# плавно «пливе» до нової відстані — гравець бачить, як Січ відступає чи наближається
	dist = lerpf(dist, Game.sich_distance(), 1.0 - exp(-0.8 * delta))
	global_position = Vector3(p.global_position.x * 0.9, 0, p.global_position.z - dist)
