class_name Hud
extends CanvasLayer
## Інтерфейс: здоров'я, сили, оковита/порох, спокута, відстань до Січі, бос, повідомлення, підказки.

const HELP_PAD := """[Back] — сховати підказки

Лівий стік — рух    L3 — біг    Правий стік — камера
R3 — захопити ціль (правий стік — перемкнути)
RB — удар шаблею    RT — важкий удар
LB (тримати) — блок; натиснути в момент удару — ПАРУВАННЯ
B — ухилення    LT — пістоль    X — оковита
A — ватра / привид    Y — віддати спокуту Січі

Парування ламає ПОСТАВУ ворога (жовта смуга).
Червона позначка — RB, щоб добити.
Червоний «!» — удар не парується: ухиляйся.
Укол можна перехопити: ухилення НАЗУСТРІЧ."""

const HELP := """[H] — сховати підказки

WASD — рух    Shift — біг    Миша — камера
Tab / коліщатко — захопити ціль
ЛКМ — удар шаблею (комбо)    Q — важкий удар (пробиває блок)
ПКМ (тримати) — блок. Натиснути в момент удару — ПАРУВАННЯ
Пробіл — ухилення
F — пістоль (збиває ворога зі стрибка)
R — оковита    E — ватра    G — віддати спокуту Січі
Esc — звільнити мишу    - / = — чутливість камери

Парування не ранить, але ламає ПОСТАВУ ворога (жовта смуга).
Повна постава або нуль здоров'я — червона позначка: ЛКМ = добити.
Червоний «!» — удар не парується: ухиляйся.
Випад (укол) можна перехопити: ухилення НАЗУСТРІЧ."""

var hp_bar: ProgressBar
var posture_l: ColorRect
var posture_r: ColorRect
var boss_posture_l: ColorRect
var boss_posture_r: ColorRect
var boss_marks: Label
var target_posture: ColorRect
var db_marker: Label
var items_label: Label
var spokuta_label: Label
var sich_label: Label
var big_label: Label
var info_label: Label
var prompt_label: Label
var help_label: Label
var boss_box: Control
var boss_bar: ProgressBar
var boss_name: Label
var lock_marker: Label
var target_bar: ProgressBar
var fade: ColorRect

var menu_box: PanelContainer
var menu_list: VBoxContainer
var menu_title: Label
var menu_idx := 0
var menu_open := false
var intro_label: Label
signal menu_closed

var big_t := 0.0
var info_t := 0.0
var boss: Enemy = null
var shown_spokuta := 0.0


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	hp_bar = _bar(root, Color(0.7, 0.1, 0.08), Vector2(24, 24), Vector2(320, 16))
	# постава козака — смуга по центру внизу, росте від середини в обидва боки (як у Sekiro)
	var pbox := Control.new()
	pbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pbox.offset_top = -40
	pbox.offset_bottom = -30
	root.add_child(pbox)
	posture_l = _rect(pbox)
	posture_r = _rect(pbox)

	items_label = _label(root, 20, Color(0.95, 0.9, 0.8))
	items_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	items_label.position = Vector2(24, -60)
	items_label.grow_vertical = Control.GROW_DIRECTION_BEGIN

	spokuta_label = _label(root, 26, Color(1.0, 0.85, 0.5))
	spokuta_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	spokuta_label.offset_left = -360
	spokuta_label.offset_top = -64
	spokuta_label.offset_right = -24
	spokuta_label.offset_bottom = -24
	spokuta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	sich_label = _label(root, 18, Color(0.95, 0.85, 0.6))
	sich_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	sich_label.offset_left = -300
	sich_label.offset_right = 300
	sich_label.offset_top = 16
	sich_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	big_label = _label(root, 64, Color(0.75, 0.1, 0.08))
	big_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	big_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	info_label = _label(root, 22, Color(0.95, 0.92, 0.85))
	info_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	info_label.offset_left = -500
	info_label.offset_right = 500
	info_label.offset_top = -190
	info_label.offset_bottom = -130
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	prompt_label = _label(root, 20, Color(1.0, 0.9, 0.6))
	prompt_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt_label.offset_left = -400
	prompt_label.offset_right = 400
	prompt_label.offset_top = 120
	prompt_label.offset_bottom = 180
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	help_label = _label(root, 16, Color(0.9, 0.88, 0.8))
	help_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	help_label.offset_left = -480
	help_label.offset_top = 60
	help_label.offset_right = -24
	help_label.text = HELP

	boss_box = Control.new()
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	boss_box.offset_left = -400
	boss_box.offset_right = 400
	boss_box.offset_top = -110
	boss_box.offset_bottom = -60
	boss_box.visible = false
	root.add_child(boss_box)
	boss_name = _label(boss_box, 20, Color(0.95, 0.9, 0.85))
	boss_name.position = Vector2(0, 0)
	boss_bar = _bar(boss_box, Color(0.6, 0.08, 0.06), Vector2(0, 30), Vector2(800, 14))
	boss_marks = _label(boss_box, 22, Color(0.85, 0.1, 0.08))
	boss_marks.position = Vector2(700, 0)
	var bp := Control.new()
	bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bp.position = Vector2(400, 50)
	boss_box.add_child(bp)
	boss_posture_l = _rect(bp)
	boss_posture_r = _rect(bp)

	lock_marker = _label(root, 22, Color(1, 1, 1))
	lock_marker.text = "◆"
	lock_marker.visible = false
	target_bar = _bar(root, Color(0.7, 0.1, 0.08), Vector2.ZERO, Vector2(80, 6))
	target_bar.visible = false
	target_posture = _rect(root)
	target_posture.visible = false
	db_marker = _label(root, 34, Color(0.9, 0.05, 0.05))
	db_marker.text = "●"
	db_marker.visible = false

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(fade)

	_build_menu(root)
	intro_label = _label(root, 30, Color(0.95, 0.88, 0.7))
	intro_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	intro_label.modulate.a = 0.0
	Game.notify.connect(_on_notify)
	get_tree().create_timer(14.0).timeout.connect(func(): help_label.visible = false)


# --- Меню ватри --------------------------------------------------------------

func _build_menu(root: Control) -> void:
	menu_box = PanelContainer.new()
	menu_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.04, 0.03, 0.85)
	sb.border_color = Color(0.75, 0.55, 0.3)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(24)
	menu_box.add_theme_stylebox_override("panel", sb)
	menu_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu_box.offset_left = -360
	menu_box.offset_right = 360
	menu_box.offset_top = -170
	menu_box.offset_bottom = 170
	menu_box.visible = false
	root.add_child(menu_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	menu_box.add_child(v)
	menu_title = _label(v, 26, Color(1.0, 0.82, 0.5))
	menu_list = VBoxContainer.new()
	menu_list.add_theme_constant_override("separation", 6)
	v.add_child(menu_list)
	var hint := _label(v, 15, Color(0.75, 0.7, 0.6))
	hint.text = "W/S або хрестовина — вибір    E / A — обрати    Esc / B — встати"


func _menu_options() -> Array:
	var c_str := Game.upgrade_cost(Game.lvl_strength)
	var c_hp := Game.upgrade_cost(Game.lvl_health)
	var c_fl := Game.upgrade_cost(Game.lvl_flask)
	return [
		{"id": "leave", "text": "Встати й іти далі"},
		{"id": "offer", "text": "Віддати Січі всю спокуту (%d) — Січ наблизиться" % Game.spokuta},
		{"id": "str", "text": "Сила шаблі +12%%   [рівень %d]   — %d спокути" % [Game.lvl_strength, c_str], "cost": c_str},
		{"id": "hp", "text": "Здоров'я +15   [рівень %d]   — %d спокути" % [Game.lvl_health, c_hp], "cost": c_hp},
		{"id": "flask", "text": "Оковита: +1 ковток   [рівень %d]   — %d спокути" % [Game.lvl_flask, c_fl], "cost": c_fl},
	]


func open_menu(title: String) -> void:
	menu_open = true
	menu_idx = 0
	menu_title.text = "%s   ·   спокута: %d" % [title, Game.spokuta]
	menu_box.visible = true
	_refresh_menu()


func _refresh_menu() -> void:
	menu_title.text = menu_title.text.split("   ·   ")[0] + "   ·   спокута: %d" % Game.spokuta
	for c in menu_list.get_children():
		c.queue_free()
	var opts := _menu_options()
	for i in opts.size():
		var l := _label(menu_list, 20, Color(1.0, 0.9, 0.6) if i == menu_idx else Color(0.8, 0.76, 0.68))
		var cost: int = opts[i].get("cost", 0)
		if cost > Game.spokuta:
			l.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4) if i != menu_idx else Color(0.8, 0.6, 0.45))
		l.text = ("▶ " if i == menu_idx else "   ") + opts[i]["text"]


func menu_choose(id: String) -> void:
	var opts := _menu_options()
	for o in opts:
		if o["id"] != id:
			continue
		match id:
			"leave":
				_close_menu()
				return
			"offer":
				Game.offer_requested.emit(null)
			_:
				var cost: int = o["cost"]
				if Game.spokuta < cost:
					Game.say("Бракує спокути", "bad")
				else:
					Game.spokuta -= cost
					Game.spokuta_changed.emit()
					match id:
						"str": Game.lvl_strength += 1
						"hp": Game.lvl_health += 1
						"flask": Game.lvl_flask += 1
					Game.player.refill()
					Game.say("Ти став сильнішим. Та Січ від цього не ближча.", "info")
	_refresh_menu()


func _close_menu() -> void:
	menu_open = false
	menu_box.visible = false
	menu_closed.emit()


func _menu_input() -> void:
	if Input.is_action_just_pressed("menu_down"):
		menu_idx = (menu_idx + 1) % _menu_options().size()
		_refresh_menu()
	elif Input.is_action_just_pressed("menu_up"):
		menu_idx = (menu_idx - 1 + _menu_options().size()) % _menu_options().size()
		_refresh_menu()
	elif Input.is_action_just_pressed("menu_ok"):
		menu_choose(_menu_options()[menu_idx]["id"])
	elif Input.is_action_just_pressed("menu_back"):
		_close_menu()


## Вступ: кілька рядків на чорному тлі.
func intro(lines: Array) -> void:
	fade.color.a = 1.0
	for line in lines:
		intro_label.text = line
		var tw := create_tween()
		tw.tween_property(intro_label, "modulate:a", 1.0, 0.7)
		tw.tween_interval(2.0)
		tw.tween_property(intro_label, "modulate:a", 0.0, 0.6)
		await tw.finished
	await fade_to(0.0, 1.2)


func _bar(parent: Control, col: Color, pos: Vector2, size: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.position = pos
	b.size = size
	b.custom_minimum_size = size
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.border_color = Color(0.6, 0.5, 0.35, 0.8)
	bg.set_border_width_all(1)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	parent.add_child(b)
	return b


func _rect(parent: Control) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color(1.0, 0.75, 0.2)
	parent.add_child(r)
	return r


## Смуга постави від центру (x=0) в обидва боки.
func _posture(l: ColorRect, r: ColorRect, ratio: float, half_w: float, h: float) -> void:
	var w := half_w * clampf(ratio, 0.0, 1.0)
	var col := Color(1.0, 0.8, 0.25).lerp(Color(1.0, 0.15, 0.05), clampf((ratio - 0.5) * 2.0, 0.0, 1.0))
	l.color = col
	r.color = col
	l.position = Vector2(-w, 0)
	l.size = Vector2(w, h)
	r.position = Vector2(0, 0)
	r.size = Vector2(w, h)
	l.visible = ratio > 0.01
	r.visible = ratio > 0.01


func _label(parent: Control, size: int, col: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func _on_notify(text: String, kind: String) -> void:
	if kind == "big" or kind == "memory":
		big_label.text = text
		big_label.add_theme_color_override("font_color", Color(0.75, 0.1, 0.08) if kind == "big" else Color(0.95, 0.85, 0.6))
		big_label.add_theme_font_size_override("font_size", 64 if kind == "big" else 30)
		big_t = 4.0 if kind == "big" else 7.0
	elif kind == "dialog":
		info_label.text = text
		info_label.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0))
		info_t = 4.2
		return
	else:
		info_label.text = text
		info_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45) if kind == "bad" else Color(0.95, 0.92, 0.85))
		info_t = 3.0


func show_boss(e: Enemy) -> void:
	boss = e
	boss_name.text = e.def["name"]
	boss_box.visible = true


func hide_boss() -> void:
	boss = null
	boss_box.visible = false


func fade_to(alpha: float, time: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", alpha, time)
	await tw.finished


func _process(delta: float) -> void:
	if menu_open:
		_menu_input()
	help_label.text = HELP_PAD if Game.has_pad() else HELP
	if Input.is_action_just_pressed("help"):
		help_label.visible = not help_label.visible
	var p: Player = Game.player
	if p == null:
		return
	hp_bar.max_value = p.max_hp
	hp_bar.size.x = 320.0 * p.max_hp / 100.0
	hp_bar.value = p.hp
	_posture(posture_l, posture_r, p.posture / Player.MAX_POSTURE, 220.0, 10.0)
	var reload := "" if p.pistol_cd <= 0.0 else "  (заряджання…)"
	items_label.text = "Оковита: %d/%d     Порох: %d/%d%s" % [p.okovyta, p.okovyta_max, p.powder, p.powder_max, reload]
	shown_spokuta = lerpf(shown_spokuta, float(Game.spokuta), 1.0 - exp(-10.0 * delta))
	if absf(shown_spokuta - Game.spokuta) < 0.5:
		shown_spokuta = Game.spokuta
	spokuta_label.text = "Спокута: %d" % roundi(shown_spokuta)
	var versty := Game.sich_distance() / 1067.0 * 10.0   # умовні «версти» гри
	sich_label.text = "Січ — %.1f верст     віддано спокути: %d" % [versty, Game.offered]

	var pad := Game.has_pad()
	if p.near_vatra and not p.is_dead() and p.state != Player.S.REST:
		prompt_label.text = ("A — відпочити біля ватри      Y — віддати спокуту Січі" if pad else "E — відпочити біля ватри      G — віддати спокуту Січі")
	else:
		prompt_label.text = ""
		for g in get_tree().get_nodes_in_group("ghosts"):
			var pr: String = g.prompt()
			if pr != "":
				prompt_label.text = pr.replace("E —", "A —") if pad else pr

	big_t -= delta
	big_label.modulate.a = clampf(big_t, 0.0, 1.0)
	info_t -= delta
	info_label.modulate.a = clampf(info_t, 0.0, 1.0)

	if boss:
		boss_bar.max_value = boss.max_hp
		boss_bar.value = boss.hp
		_posture(boss_posture_l, boss_posture_r, boss.posture / boss.max_posture, 400.0, 8.0)
		boss_marks.text = "● ".repeat(maxi(boss.marks, 0))

	# маркер захопленої цілі
	var tgt: Enemy = p.lock_target
	if tgt and not p.camera.is_position_behind(tgt.global_position):
		var top := tgt.global_position + Vector3(0, float(tgt.def["height"]) * 0.6, 0)
		var sp := p.camera.unproject_position(top)
		lock_marker.visible = true
		lock_marker.position = sp - Vector2(8, 16)
		if tgt != boss:
			target_bar.visible = true
			target_bar.max_value = tgt.max_hp
			target_bar.value = tgt.hp
			target_bar.position = p.camera.unproject_position(tgt.global_position + Vector3(0, float(tgt.def["height"]) + 0.3, 0)) - Vector2(40, 0)
			target_posture.visible = tgt.posture > 1.0
			target_posture.color = Color(1.0, 0.8, 0.25).lerp(Color(1.0, 0.15, 0.05), tgt.posture / tgt.max_posture)
			target_posture.size = Vector2(80.0 * tgt.posture / tgt.max_posture, 4)
			target_posture.position = target_bar.position + Vector2(40.0 - target_posture.size.x * 0.5, 9)
		else:
			target_bar.visible = false
			target_posture.visible = false
	else:
		lock_marker.visible = false
		target_bar.visible = false
		target_posture.visible = false

	# червона позначка смертельного удару на найближчому зламаному ворогові
	db_marker.visible = false
	var best_d := 18.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en.can_be_deathblown() and not p.camera.is_position_behind(en.global_position):
			var d := p.global_position.distance_to(en.global_position)
			if d < best_d:
				best_d = d
				db_marker.visible = true
				var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.012) * 0.15
				db_marker.scale = Vector2.ONE * pulse
				db_marker.position = p.camera.unproject_position(en.global_position + Vector3(0, float(en.def["height"]) * 0.6, 0)) - Vector2(12, 24)
