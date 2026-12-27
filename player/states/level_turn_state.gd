extends PlayerState
## Fall in die nächste Ebene, während die Kamera um 90° oder 180° dreht.
## Das Tempo wird an die Drehung gekoppelt: Aus "voraus" vor der Drehung wird
## "voraus" nach der Drehung, mit demselben Betrag. Um 90° ist das eine Kurve,
## um 180° geht es ohne seitlichen Versatz zurück. Die Eingabe greift erst danach wieder, damit gehaltenes W nicht
## mitten in der Drehung die Richtung wechselt.

var _start_velocity := Vector3.ZERO
var _start_facing := 0.0


func enter() -> void:
	_start_velocity = player.horizontal_velocity()
	_start_facing = player.facing_yaw


func tick(delta: float) -> void:
	var full := player.camera_rig.turn_angle
	var angle := full * player.camera_rig.turn_progress
	player.apply_gravity(delta)
	if absf(full) > 2.0:
		player.set_horizontal_velocity(_start_velocity * cos(angle))
	else:
		player.set_horizontal_velocity(_start_velocity.rotated(Vector3.UP, angle))
	player.facing_yaw = wrapf(_start_facing + angle, -PI, PI)
	if not player.camera_rig.is_turning:
		player.change_state(player.free_state())
