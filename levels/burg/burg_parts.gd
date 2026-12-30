class_name BurgParts
extends Node3D
## Baukasten für die Burg: Quader, Türme, Spitzbögen, Banner, Fackeln und Runen, alles aus Code.

const RUNE_GREEN := Color(0.06, 1.0, 0.22)  # wenig Blau: Cyan gehört nur der Heldin
const STEP := 0.12
const BEND_STEP := 4.0
const TORCH_HALO := preload("res://levels/burg/torch_halo.tres")

var stone := _stone(Color(0.40, 0.385, 0.40), Vector2(1.5, 0.72), 0.35, true)
var stone_light := _stone(Color(0.62, 0.60, 0.62), Vector2(1.9, 0.9), 0.15, true)
var stone_dark := _stone(Color(0.25, 0.235, 0.27), Vector2(1.9, 0.9), 0.25, true)
var slate := _stone(Color(0.20, 0.18, 0.27), Vector2(0.62, 0.5), 0.0)
var wood := _stone(Color(0.23, 0.15, 0.12), Vector2(3.0, 0.32), 0.0)
var iron := _stone(Color(0.09, 0.09, 0.12), Vector2(9.0, 9.0), 0.0)
var brass := _stone(Color(0.50, 0.34, 0.16), Vector2(9.0, 9.0), 0.0)
var cloth := _stone(Color(0.55, 0.07, 0.12), Vector2(9.0, 9.0), 0.0)


func box(size: Vector3, at: Vector3, material: Material, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	# Genug Punkte, damit lange Teile sich mit der Welt biegen können.
	mesh.subdivide_width = int(size.x / BEND_STEP)
	mesh.subdivide_depth = int(size.z / BEND_STEP)
	var instance := _add(mesh, at, material)
	if solid:
		blocker(size, at)
	return instance


## Unsichtbare Kollision. Deko bekommt keine eigene, damit niemand an Kanten hängen bleibt.
func blocker(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	add_child(body)


## Kegelstumpf mit flachen Seiten. top = 0 ergibt ein spitzes Dach.
func column(bottom: float, top: float, height: float, at: Vector3, material: Material, sides := 8) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in sides:
		var a := TAU * (i + 0.5) / sides
		var b := TAU * (i + 1.5) / sides
		var low_a := Vector3(sin(a) * bottom, 0, cos(a) * bottom)
		var low_b := Vector3(sin(b) * bottom, 0, cos(b) * bottom)
		var high_a := Vector3(sin(a) * top, height, cos(a) * top)
		var high_b := Vector3(sin(b) * top, height, cos(b) * top)
		for v: Vector3 in [low_a, high_a, low_b, low_b, high_a, high_b, high_a, Vector3(0, height, 0), high_b]:
			tool.add_vertex(v)
	tool.generate_normals()
	return _add(tool.commit(), at, material)


## Fläche aus Umrisspunkten (x, y), in z-Richtung auf Dicke gebracht.
func slab(outline: PackedVector2Array, depth: float, at: Vector3, material: Material, turn := 0.0) -> MeshInstance3D:
	if Geometry2D.is_polygon_clockwise(outline):
		outline = outline.duplicate()
		outline.reverse()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var half := Vector3(0, 0, depth * 0.5)
	var triangles := Geometry2D.triangulate_polygon(outline)
	for i in range(0, triangles.size(), 3):
		var t: Array[Vector3] = []
		for k in 3:
			var p := outline[triangles[i + k]]
			t.append(Vector3(p.x, p.y, 0))
		if (t[1] - t[0]).cross(t[2] - t[0]).z > 0.0:
			t.reverse()
		for k in 3:
			tool.add_vertex(t[k] + half)
		for k in 3:
			tool.add_vertex(t[2 - k] - half)
	for i in outline.size():
		var a := Vector3(outline[i].x, outline[i].y, 0)
		var next := outline[(i + 1) % outline.size()]
		var b := Vector3(next.x, next.y, 0)
		for v: Vector3 in [a + half, b + half, b - half, a + half, b - half, a - half]:
			tool.add_vertex(v)
	tool.generate_normals()
	var instance := _add(tool.commit(), at, material)
	instance.rotation.y = turn
	return instance


## Umriss eines Spitzbogens, Fuß auf y = 0.
func arch(width: float, height: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(-width * 0.5, 0)])
	var spring := height - width * 0.866
	for i in 9:
		var a := PI - i / 8.0 * PI / 3.0
		points.append(Vector2(width * 0.5 + cos(a) * width, spring + sin(a) * width))
	for i in range(7, -1, -1):
		var p := points[i + 1]
		points.append(Vector2(-p.x, p.y))
	points.append(Vector2(width * 0.5, 0))
	return points


## Mauer mit Bogenöffnung: Breite und Höhe der Mauer, dann der Öffnung.
func arch_wall(size: Vector3, opening: Vector2, at: Vector3, material: Material, turn := 0.0) -> void:
	var points := PackedVector2Array([Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, size.y), Vector2(-size.x * 0.5, size.y), Vector2(-size.x * 0.5, 0)])
	points.append_array(arch(opening.x, opening.y))
	slab(points, size.z, at, material, turn)


func arch_frame(opening: Vector2, thickness: float, depth: float, at: Vector3, material: Material, turn := 0.0) -> void:
	var points := arch(opening.x + thickness * 2.0, opening.y + thickness * 1.6)
	points.reverse()
	points.append_array(arch(opening.x, opening.y))
	slab(points, depth, at, material, turn)


func window(size: Vector2, at: Vector3, turn: float, color: Color, energy := 1.0) -> void:
	slab(arch(size.x, size.y), 0.12, at, glow(color, energy), turn)
	arch_frame(size, size.x * 0.16, 0.5, at, stone_dark, turn)
	var bars := Basis(Vector3.UP, turn)
	var bar := box(Vector3(size.x * 0.07, size.y, 0.2), at + Vector3(0, size.y * 0.48, 0), iron)
	bar.basis = bars
	for k in 3:
		bar = box(Vector3(size.x, size.x * 0.06, 0.2), at + Vector3(0, size.y * (0.2 + k * 0.2), 0), iron)
		bar.basis = bars


func tower(at: Vector3, radius: float, height: float, roof: float, windows := true) -> void:
	column(radius * 1.12, radius, height, at, stone)
	column(radius * 1.02, radius * 1.24, radius * 0.4, at + Vector3(0, height - radius * 0.4, 0), stone_dark)
	column(radius * 1.24, radius * 1.24, radius * 0.45, at + Vector3(0, height, 0), stone)
	column(radius * 1.45, 0.0, roof, at + Vector3(0, height + radius * 0.45, 0), slate)
	column(0.10, 0.0, roof * 0.22, at + Vector3(0, height + radius * 0.4 + roof, 0), iron, 4)
	if not windows:
		return
	for level in 3:
		for side in 4:
			if randf() < 0.55:
				var turn := side * PI * 0.5 + (0.0 if level % 2 else PI * 0.25)
				var out := Vector3(sin(turn), 0, cos(turn)) * radius * 1.02
				window(Vector2(radius * 0.22, radius * 0.62), at + out + Vector3(0, height * (0.9 - level * 0.13) - radius, 0), turn, Color(1.0, 0.55, 0.20), 1.25)


func banner(at: Vector3, size: Vector2, turn: float) -> void:
	var w := size.x * 0.5
	var points := PackedVector2Array([Vector2(-w, 0), Vector2(w, 0)])
	for i in 7:
		points.append(Vector2(w - i * w / 3.0, -size.y * (1.0 if i % 2 else 0.86) - randf_range(0, 0.35)))
	slab(points, 0.05, at, cloth, turn)
	var rod := box(Vector3(size.x * 1.25, 0.09, 0.14), at, brass)
	rod.rotation.y = turn


func torch(at: Vector3, lit := true) -> void:
	column(0.05, 0.13, 0.5, at - Vector3(0, 0.45, 0), iron, 6).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for layer: Array in [[0.15, 0.62, Color(1.0, 0.30, 0.06), 2.0], [0.09, 0.40, Color(1.0, 0.72, 0.28), 2.6]]:
		var flame := column(layer[0], 0.0, layer[1], at, glow(layer[2], layer[3]), 6)
		flame.rotation = Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12))
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := _add(QuadMesh.new(), at + Vector3(0, 0.3, 0), TORCH_HALO)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lit:
		light(at + Vector3(0, 0.4, 0), Color(1.0, 0.62, 0.28), 3.4, 11.0, TorchLight.new())


## Auslöser für die Figur: Checkpoint, Schacht oder Ziel. at ist der Ort des Knotens, lift hebt nur die Form.
func trigger(area: Area3D, size: Vector3, at: Vector3, lift := 0.0) -> void:
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = at
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position.y = lift
	area.add_child(shape)
	add_child(area)


func light(at: Vector3, color: Color, energy: float, reach: float, lamp := OmniLight3D.new()) -> OmniLight3D:
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.add_to_group(&"bend_lights")
	add_child(lamp)
	return lamp


## Runenband: eine Linie mit Lücken und eingeritzten Zeichen. along zeigt in Laufrichtung, up in Schriftrichtung.
func rune_band(from: Vector3, to: Vector3, up: Vector3, size: float, color := RUNE_GREEN) -> void:
	var along := (to - from).normalized()
	var length := from.distance_to(to)
	var material := glow(color, 1.7)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := 0.0
	while x < length:
		var piece := minf(randf_range(1.4, 2.6), length - x)
		_stroke(tool, from + along * x, from + along * (x + piece), up.cross(along), size * STEP)
		x += piece + size * 0.22
	x = size
	while x < length - size:
		_rune(tool, from + along * x + up * size * 0.45, along, up, size)
		x += size * randf_range(1.1, 1.5)
	_add(tool.commit(), Vector3.ZERO, material)


## Runenkreis auf dem Boden.
func rune_circle(center: Vector3, radius: float, color: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in [[1.0, 0.10], [0.78, 0.05]]:
		for i in 48:
			if i % 12 == 0:
				continue
			var a: Vector3 = Vector3(sin(TAU * i / 48.0), 0, cos(TAU * i / 48.0)) * radius * ring[0]
			var b: Vector3 = Vector3(sin(TAU * (i + 1) / 48.0), 0, cos(TAU * (i + 1) / 48.0)) * radius * ring[0]
			_stroke(tool, a, b, Vector3.UP, ring[1])
	for i in 16:
		var out := Vector3(sin(TAU * i / 16.0), 0, cos(TAU * i / 16.0))
		_rune(tool, out * radius * 0.83, out.cross(Vector3.UP), out, radius * 0.13)
	_add(tool.commit(), center, glow(color, 1.3))


func _rune(tool: SurfaceTool, at: Vector3, along: Vector3, up: Vector3, size: float) -> void:
	var out := up.cross(along)
	var stems := [0.0] if randf() < 0.65 else [0.0, 0.42]
	for stem: float in stems:
		_stroke(tool, at + along * stem * size, at + along * stem * size + up * size, out, size * STEP)
	for k in randi_range(1, 2) if stems.size() == 1 else 1:
		var y := randf_range(0.35, 0.95)
		var side := 1.0 if stems.size() == 2 else [-1.0, 1.0].pick_random() as float
		_stroke(tool, at + up * y * size, at + along * side * 0.42 * size + up * (y - 0.32) * size, out, size * STEP)


func _stroke(tool: SurfaceTool, a: Vector3, b: Vector3, out: Vector3, width: float) -> void:
	var side := (b - a).normalized().cross(out) * width * 0.5
	for v: Vector3 in [a - side, b - side, b + side, a - side, b + side, a + side]:
		tool.add_vertex(v)


func glow(color: Color, energy: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/glow.gdshader")
	material.set_shader_parameter("color", Color(color.r * energy, color.g * energy, color.b * energy))
	return material


func _add(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.extra_cull_margin = 60.0 # gebogen ist es woanders zu sehen als an seinem Platz
	instance.visibility_range_end = 420.0 # andere Ebenen sollen nicht im Halo-Himmel hängen
	add_child(instance)
	return instance


## painted: gemalte Stein-Texturen statt gerechneter Blöcke.
static func _stone(base: Color, block: Vector2, moss: float, painted := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/stone.gdshader")
	material.set_shader_parameter("base", base)
	material.set_shader_parameter("block", block)
	material.set_shader_parameter("moss", moss)
	if painted:
		material.set_shader_parameter("painted", 1.0)
		material.set_shader_parameter("wall_tex", preload("res://assets/textures/burg/wand.png"))
		material.set_shader_parameter("floor_tex", preload("res://assets/textures/burg/boden.png"))
	return material
