class_name AttackWarning
extends MeshInstance3D
## Roter Fächer am Boden, der sich bis zum Schlag füllt. Zeigt genau die Trefferzone.

const STEPS := 16

@onready var _material: ShaderMaterial = material_override


func begin(reach: float, cone_angle: float) -> void:
	var half := deg_to_rad(cone_angle) * 0.5
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in STEPS:
		vertices.append(Vector3.ZERO)
		uvs.append(Vector2(0.0, (i + 0.5) / STEPS))
		for k in 2:
			var angle := lerpf(-half, half, float(i + k) / STEPS)
			vertices.append(Vector3(sin(angle), 0.0, -cos(angle)) * reach)
			uvs.append(Vector2(1.0, float(i + k) / STEPS))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var fan := ArrayMesh.new()
	fan.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = fan
	set_fill(0.0)
	_material.set_shader_parameter("locked", 0.0)
	show()


## Die Richtung steht fest: Der Fächer leuchtet auf.
func lock() -> void:
	_material.set_shader_parameter("locked", 1.0)


func set_fill(amount: float) -> void:
	_material.set_shader_parameter("fill", amount)
