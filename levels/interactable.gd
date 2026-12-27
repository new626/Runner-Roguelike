class_name Interactable
extends Area3D
## Stelle zum Benutzen (Taste "interact"). Der Text schwebt darüber, solange die Figur nah genug ist.

signal used

var _label := Label3D.new()


func _init(radius: float, label_height: float) -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = radius
	add_child(shape)
	_label.position.y = label_height
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 48
	_label.outline_size = 14
	_label.pixel_size = 0.0045
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.hide()
	add_child(_label)
	body_entered.connect(func(_body: Node3D) -> void: _label.show())
	body_exited.connect(func(_body: Node3D) -> void: _label.hide())


func set_text(text: String) -> void:
	_label.text = text


func _unhandled_input(event: InputEvent) -> void:
	if _label.visible and event.is_action_pressed(&"interact"):
		used.emit()
