extends PlayerState
## Fall in die nächste Ebene, während die Kamera um 180° dreht.
## Das Tempo wird an den Kamerawinkel gekoppelt: Aus "voraus" vor der Drehung
## wird "voraus" nach der Drehung, mit demselben Betrag und ohne seitlichen
## Versatz. Die Eingabe greift erst danach wieder, damit gehaltenes W nicht
## mitten in der Drehung die Richtung wechselt.

var _start_velocity := Vector3.ZERO
var _start_facing := 0.0


func enter() -> void:
	_start_velocity = player.horizontal_velocity()
	_start_facing = player.facing_yaw


func tick(delta: float) -> void:
	var angle := player.camera_rig.turn_angle
	player.apply_gravity(delta)
	player.set_horizontal_velocity(_start_velocity * cos(angle))
	player.facing_yaw = wrapf(_start_facing + angle, -PI, PI)
	if not player.camera_rig.is_turning:
		player.change_state(player.free_state())
