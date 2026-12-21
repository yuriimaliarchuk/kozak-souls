class_name CharModel
extends Node3D
## Обгортка над персонажем KayKit: завантаження, зброя в руці, перефарбування,
## світіння-оверлей (спалахи, примарність) і програвання анімацій з таймінгом удару.

## Момент «влучання» в анімаціях KayKit (с), виміряно за швидкістю руки.
const IMPACT := {
	"1H_Melee_Attack_Slice_Diagonal": 0.42,
	"1H_Melee_Attack_Slice_Horizontal": 0.4,
	"1H_Melee_Attack_Chop": 0.62,
	"1H_Melee_Attack_Stab": 0.35,
	"1H_Melee_Attack_Jump_Chop": 0.75,
	"2H_Melee_Attack_Chop": 0.82,
	"2H_Melee_Attack_Spin": 0.71,
	"2H_Melee_Attack_Slice": 0.38,
	"Block_Attack": 0.55,
	"1H_Ranged_Shoot": 0.12,
	"Use_Item": 0.5,
}

const LOOPS := [
	"Idle", "Idle_Combat", "Walking_A", "Walking_B", "Walking_C", "Walking_D_Skeletons", "Walking_Backwards",
	"Running_A", "Running_B", "Running_C", "Running_Strafe_Left", "Running_Strafe_Right", "Blocking", "Sit_Floor_Idle",
]

const OVERLAY_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
uniform vec4 rim_color : source_color = vec4(0.0);
uniform float rim_strength = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash = 0.0;
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = rim_color.rgb * fres * rim_strength + flash_color.rgb * flash * (0.35 + fres);
}
"""

var path := ""
var model_scale := 1.0
var hide_nodes: Array = []
var weapon_path := ""
var texture_path := ""
var ghost := false

var anim: AnimationPlayer
var skeleton: Skeleton3D
var overlay: ShaderMaterial
var current := ""
var flash := 0.0
var flash_col := Color.WHITE
var hand: BoneAttachment3D


func setup(p_path: String, p_scale: float, p_hide: Array = [], p_weapon: String = "", p_texture: String = "", p_ghost: bool = false) -> CharModel:
	path = p_path
	model_scale = p_scale
	hide_nodes = p_hide
	weapon_path = p_weapon
	texture_path = p_texture
	ghost = p_ghost
	return self


func _ready() -> void:
	var inst: Node3D = load(path).instantiate()
	inst.rotation.y = PI   # моделі KayKit дивляться в +Z, а «вперед» у грі — -Z
	inst.scale = Vector3.ONE * model_scale
	add_child(inst)
	anim = inst.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = inst.find_children("*", "Skeleton3D", true, false)[0]
	for n in LOOPS:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR

	# прибрати стандартну зброю/капелюхи
	for n in hide_nodes:
		var node := inst.find_child(n, true, false)
		if node:
			node.queue_free()

	if weapon_path != "":
		hand = BoneAttachment3D.new()
		hand.bone_name = "handslot.r"
		skeleton.add_child(hand)
		var w: Node3D = load(weapon_path).instantiate()
		hand.add_child(w)

	overlay = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = OVERLAY_SHADER
	overlay.shader = sh
	if ghost:
		overlay.set_shader_parameter("rim_color", Color(0.35, 0.6, 1.0))
		overlay.set_shader_parameter("rim_strength", 1.6)

	var tex: Texture2D = load(texture_path) if texture_path != "" else null
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = overlay
		if tex:
			for i in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(i)
				if m is StandardMaterial3D:
					var nm: StandardMaterial3D = m.duplicate()
					nm.albedo_texture = tex
					mi.set_surface_override_material(i, nm)
	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = overlay
	play("Idle")


func _process(delta: float) -> void:
	flash = maxf(flash - delta * 5.0, 0.0)
	overlay.set_shader_parameter("flash", flash)
	overlay.set_shader_parameter("flash_color", flash_col)


## Спалах кольором (влучання, парування, загроза).
func pulse(col: Color, strength: float = 1.0) -> void:
	flash_col = col
	flash = maxf(flash, strength)


func glow(col: Color, strength: float) -> void:
	flash_col = col
	flash = maxf(flash, strength)


func play(n: String, blend: float = 0.15, speed: float = 1.0, restart: bool = false) -> void:
	if not anim.has_animation(n):
		return
	if n == current and not restart:
		anim.speed_scale = speed
		return
	current = n
	anim.speed_scale = speed
	anim.play(n, blend)
	if restart:
		anim.seek(0.0, true)


## Програти анімацію удару так, щоб влучання припало рівно на hit_in секунд від цього моменту.
func play_timed(n: String, hit_in: float, blend: float = 0.08) -> void:
	var impact: float = IMPACT.get(n, 0.4)
	play(n, blend, impact / maxf(hit_in, 0.05), true)


func anim_length(n: String) -> float:
	return anim.get_animation(n).length if anim.has_animation(n) else 1.0
