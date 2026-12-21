class_name Hud
extends CanvasLayer
## Інтерфейс: здоров'я, сили, оковита/порох, спокута, відстань до Січі, бос, повідомлення, підказки.

const HELP := """[H] — сховати підказки

WASD — рух    Shift — біг    Миша — камера
Tab / коліщатко — захопити ціль
ЛКМ — легкий удар (до 3 в комбо)    ПКМ — важкий удар
Пробіл — перекид (з місця — відскок)
Q — парування, у такт ворожого удару
F — пістоль (по збитому з рівноваги — критичний)
R — оковита    E — відпочити біля ватри
G — віддати спокуту Січі (біля ватри)
Esc — звільнити мишу

Жовте світіння ворога — удар можна парувати.
Червоне — лише ухилятися."""

var hp_bar: ProgressBar
var st_bar: ProgressBar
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
	st_bar = _bar(root, Color(0.35, 0.6, 0.25), Vector2(24, 46), Vector2(280, 10))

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

	lock_marker = _label(root, 22, Color(1, 1, 1))
	lock_marker.text = "◆"
	lock_marker.visible = false
	target_bar = _bar(root, Color(0.7, 0.1, 0.08), Vector2.ZERO, Vector2(80, 6))
	target_bar.visible = false

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(fade)

	Game.notify.connect(_on_notify)
	get_tree().create_timer(14.0).timeout.connect(func(): help_label.visible = false)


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
	if Input.is_action_just_pressed("help"):
		help_label.visible = not help_label.visible
	var p: Player = Game.player
	if p == null:
		return
	hp_bar.max_value = Player.MAX_HP
	hp_bar.value = p.hp
	st_bar.max_value = Player.MAX_ST
	st_bar.value = p.stamina
	var reload := "" if p.pistol_cd <= 0.0 else "  (заряджання…)"
	items_label.text = "Оковита: %d/%d     Порох: %d/%d%s" % [p.okovyta, p.okovyta_max, p.powder, p.powder_max, reload]
	shown_spokuta = lerpf(shown_spokuta, float(Game.spokuta), 1.0 - exp(-10.0 * delta))
	if absf(shown_spokuta - Game.spokuta) < 0.5:
		shown_spokuta = Game.spokuta
	spokuta_label.text = "Спокута: %d" % roundi(shown_spokuta)
	var versty := Game.sich_distance() / 1067.0 * 10.0   # умовні «версти» гри
	sich_label.text = "Січ — %.1f верст     віддано спокути: %d" % [versty, Game.offered]

	if p.near_vatra and not p.is_dead() and p.state != Player.S.REST:
		prompt_label.text = "E — відпочити біля ватри      G — віддати спокуту Січі"
	else:
		prompt_label.text = ""

	big_t -= delta
	big_label.modulate.a = clampf(big_t, 0.0, 1.0)
	info_t -= delta
	info_label.modulate.a = clampf(info_t, 0.0, 1.0)

	if boss:
		boss_bar.max_value = boss.max_hp
		boss_bar.value = boss.hp

	# маркер захопленої цілі
	var tgt := p.lock_target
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
		else:
			target_bar.visible = false
	else:
		lock_marker.visible = false
		target_bar.visible = false
