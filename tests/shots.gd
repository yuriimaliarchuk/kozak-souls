extends Node
## Скриншоти: xvfb-run godot --rendering-driver opengl3 --path . res://tests/shots.tscn

func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shot_%s.png" % name)

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _ready() -> void:
	var main = load("res://main.tscn").instantiate()
	main.skip_intro = true
	add_child(main)
	await wait(2.0)
	var p: Player = Game.player
	main.hud.help_label.visible = false
	await snap("start")
	p.cam_yaw = PI - 0.4
	p.cam_pitch = -0.15
	p.cam_arm.spring_length = 2.2
	await wait(0.6)
	await snap("face")
	p.cam_arm.spring_length = 5.6
	p.global_position = Vector3(-6, 0, -20)
	p.cam_yaw_target = 0.6
	p.cam_yaw = 0.6
	await wait(0.8)
	await snap("khutir")
	p.global_position = Vector3(0, 0, -58)
	p.cam_yaw_target = 0.0
	p.cam_yaw = 0.0
	await wait(0.8)
	await snap("graves")
	var up: Enemy = main.enemies[0]
	p.global_position = up.global_position + Vector3(0.5, 0, 2.2)
	p.cam_yaw = 0.0
	await wait(0.3)
	p._toggle_lock()
	await wait(1.2)
	up.attack_cd = 99
	up._set_state(Enemy.S.CHASE)
	up._start_attack(up.def["attacks"][0])
	await wait(0.6)
	await snap("windup")
	Input.action_press("guard")
	p._start_guard()
	await wait(0.27)
	await snap("deflect")
	Input.action_release("guard")
	await wait(1.0)
	up._add_posture(999)
	await wait(0.3)
	await snap("broken")
	var boss: Enemy = main.boss
	for e in main.enemies:
		if not e.is_boss:
			e._die()
	p.hp = 9999
	p._to_free()
	p.global_position = main.ARENA + Vector3(0, 0, 6)
	await wait(1.5)
	p._toggle_lock()
	boss.attack_cd = 99
	boss._set_state(Enemy.S.CHASE)
	boss._start_attack(boss.def["attacks"][3])
	await wait(0.6)
	await snap("boss")
	var v2: Vatra = main.get_children().filter(func(n): return n is Vatra)[1]
	Game.spokuta = 300
	p.global_position = v2.global_position + Vector3(0, 0, -1.6)
	Game.rest_requested.emit(v2)
	await wait(2.2)
	await snap("menu")
	get_tree().quit()
