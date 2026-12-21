extends Node
## Скриншоти для перевірки вигляду: xvfb-run godot --rendering-driver opengl3 --path . res://tests/shots.tscn

func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shot_%s.png" % name)

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _ready() -> void:
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(2.0)
	var p: Player = Game.player
	main.hud.help_label.visible = true
	await snap("start")
	var up: Enemy = main.enemies[3]
	p.global_position = up.global_position + Vector3(1, 0, 5)
	p.cam_yaw = 0.2
	await wait(0.2)
	p._toggle_lock()
	await wait(1.6)
	await snap("fight")
	for e in main.enemies:
		if not e.is_boss:
			e.take_hit(9999, 0)
	p.hp = 9999
	p.global_position = main.ARENA + Vector3(0, 0, 11)
	await wait(1.2)
	p._toggle_lock()
	await wait(1.0)
	await snap("boss")
	get_tree().quit()
