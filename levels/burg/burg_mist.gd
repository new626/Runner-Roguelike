class_name BurgMist
extends RefCounted
## Nebel aus Flächen: Schwaden am Boden und Fälle, die wie Wasser über eine Mauerkante laufen.

const STEP := 2.0
const COLOR := Color(0.50, 0.57, 0.74)

static var _noise: NoiseTexture2D


## Bodennebel über einem Rechteck. at ist die Mitte auf Bodenhöhe, der Nebel zieht nach -Z.
static func ground(parent: Node3D, size: Vector2, at: Vector3, density := 0.42, layers := 3) -> void:
	for layer in layers:
		var material := _material(density * (1.0 - layer * 0.2), layer * 0.37 + at.z * 0.013)
		material.set_shader_parameter("softness", 0.35)
		_add(parent, _grid(size), at + Vector3(0, 0.12 + layer * 0.22, 0), material)


## Nebelmeer unter der Burg, reicht nur so weit, dass der Halo-Ring den Himmel frei lässt.
static func sea(parent: Node3D, size: Vector2, at: Vector3) -> void:
	for layer in 2:
		var material := _material(0.85 - layer * 0.3, layer * 0.37)
		material.set_shader_parameter("stretch", Vector2(0.016, 0.016))
		material.set_shader_parameter("speed", 2.5)
		material.set_shader_parameter("softness", 5.0)
		material.set_shader_parameter("reach", 95.0)
		_add(parent, _grid(size), at + Vector3(0, layer * 1.5, 0), material)


## Nebelfall: läuft über die Punkte der Kante nach außen und stürzt drop Meter hinab.
static func fall(parent: Node3D, edge: PackedVector3Array, outward: PackedVector3Array, drop: float, density := 1.0) -> void:
	for layer in 2:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := maxi(6, int(drop / 1.5))
		var across := 0.0
		for i in edge.size():
			if i:
				across += edge[i].distance_to(edge[i - 1])
			for row in rows + 3:
				var down := maxf(row - 2, 0.0) / rows * drop
				# Erst flach über die Kante, dann im Bogen hinab.
				var out: float = [-1.2, 0.1][row] if row < 2 else 0.45 + layer * 0.35 + sqrt(down) * (0.28 + layer * 0.10)
				var high: float = [0.3, 0.25][row] if row < 2 else -down
				tool.set_normal(outward[i])
				tool.set_uv(Vector2(across, down + minf(row, 2.0) * 0.7))
				tool.set_uv2(Vector2(float(i) / (edge.size() - 1), float(row) / (rows + 2)))
				tool.add_vertex(edge[i] + outward[i] * out + Vector3(0, high, 0))
		_weave(tool, edge.size(), rows + 3)
		var material := _material(density * (1.0 - layer * 0.3), layer * 0.41 + edge[0].x * 0.07 + edge[0].z * 0.03)
		material.set_shader_parameter("fall", 1.0)
		material.set_shader_parameter("stretch", Vector2(0.10, 0.028))
		material.set_shader_parameter("speed", 3.4 - layer * 0.9)
		_add(parent, tool.commit(), Vector3.ZERO, material)


## Nebelfall über eine gerade Kante.
static func fall_line(parent: Node3D, from: Vector3, to: Vector3, outward: Vector3, drop: float, density := 1.0) -> void:
	var edge := PackedVector3Array()
	var out := PackedVector3Array()
	var pieces := maxi(2, int(from.distance_to(to) / STEP))
	for i in pieces + 1:
		edge.append(from.lerp(to, float(i) / pieces))
		out.append(outward)
	fall(parent, edge, out, drop, density)


## Nebelfall rund um einen Turm. at ist die Mitte auf Höhe des Kranzes.
static func fall_ring(parent: Node3D, at: Vector3, radius: float, drop: float, density := 0.9) -> void:
	var start := at.x + at.z
	var edge := PackedVector3Array()
	var out := PackedVector3Array()
	for i in 13:
		var a := start + TAU * 0.8 * i / 12.0
		out.append(Vector3(sin(a), 0, cos(a)))
		edge.append(at + out[i] * radius)
	fall(parent, edge, out, drop, density)


static func _grid(size: Vector2) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := maxi(2, int(size.x / BurgParts.BEND_STEP)) + 1
	var rows := maxi(2, int(size.y / BurgParts.BEND_STEP)) + 1
	for i in columns:
		for k in rows:
			var part := Vector2(float(i) / (columns - 1), float(k) / (rows - 1))
			tool.set_normal(Vector3.UP)
			tool.set_uv(part * size)
			tool.set_uv2(part)
			tool.add_vertex(Vector3((part.x - 0.5) * size.x, 0, (0.5 - part.y) * size.y))
	_weave(tool, columns, rows)
	return tool.commit()


## Verbindet Punkte, die spaltenweise eingetragen sind, zu Dreiecken.
static func _weave(tool: SurfaceTool, columns: int, rows: int) -> void:
	for i in columns - 1:
		for k in rows - 1:
			var a := i * rows + k
			for index: int in [a, a + rows, a + 1, a + 1, a + rows, a + rows + 1]:
				tool.add_index(index)


static func _material(density: float, offset: float) -> ShaderMaterial:
	if not _noise:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.016
		noise.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = noise
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/mist.gdshader")
	material.set_shader_parameter("noise_tex", _noise)
	material.set_shader_parameter("color", COLOR)
	material.set_shader_parameter("density", density)
	material.set_shader_parameter("offset", offset)
	return material


static func _add(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = 60.0
	instance.visibility_range_end = 420.0
	parent.add_child(instance)
