class_name U
extends RefCounted
## Дрібні помічники для грейбоксу: матеріали, меші, колізії, перевірка удару по дузі.


static func mat(color: Color, emission: Color = Color.BLACK, energy: float = 0.0, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


static func mesh(parent: Node, m: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func sphere(r: float, segments: int = 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segments
	s.rings = int(segments / 2.0)
	return s


static func cylinder(top: float, bottom: float, h: float, segments: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segments
	return c


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c


## Статичний ящик з колізією (стіни, вози, камені).
static func solid_box(parent: Node, size: Vector3, pos: Vector3, material: Material, rot_y_deg: float = 0.0, visible_mesh: bool = true) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees.y = rot_y_deg
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	if visible_mesh:
		mesh(sb, box(size), material)
	parent.add_child(sb)
	return sb


## Статичний циліндр з колізією (кілки, стовпи, камені).
static func solid_cylinder(parent: Node, r: float, h: float, pos: Vector3, material: Material, tilt_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = tilt_deg
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	sb.add_child(cs)
	mesh(sb, cylinder(r, r, h, 8), material)
	parent.add_child(sb)
	return sb


## Чи потрапляє ціль у дугу удару перед атакуючим.
static func in_arc(origin: Vector3, forward: Vector3, target: Vector3, reach: float, arc_deg: float) -> bool:
	var d := target - origin
	d.y = 0.0
	var dist := d.length()
	if dist > reach:
		return false
	if arc_deg >= 360.0 or dist < 0.7:
		return true
	var f := Vector3(forward.x, 0.0, forward.z).normalized()
	return rad_to_deg(f.angle_to(d / dist)) <= arc_deg * 0.5


## Кут повороту навколо Y, щоб «вперед» (-Z) дивився в напрямку dir.
static func yaw_to(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
