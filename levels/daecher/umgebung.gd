extends BurgParts
## Die Stadt unter der Strecke: Dächer im Nebel und einzelne Türme, die an den Weg heranragen.

const TOWN := -72.0


func _ready() -> void:
	seed(31)
	for i in 130:
		var at := Vector3(randf_range(-70, 140), TOWN + randf_range(-4, 8), randf_range(50, -200))
		if _on_route(at, 11.0):
			continue
		var size := Vector3(randf_range(6, 11), 20, randf_range(8, 14))
		box(size, at - Vector3(0, 10, 0), stone_dark)
		var w := size.x * 0.62
		slab(PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(0, w * 1.5)]), size.z * 1.12, at, slate)
	# x, z, Radius, Spitze ohne Dach, Dachhöhe
	for t: Array in [[-16, -14, 3.2, 3, 12], [15, -30, 3.0, 5, 11], [-19, -48, 4.0, 13, 15], [-34, -86, 5.0, 22, 18],
			[30, -46, 3.8, 6, 13], [58, -44, 4.6, 14, 16], [44, -96, 4.4, 2, 15], [72, -102, 5.0, 10, 18],
			[112, -70, 6.0, 24, 21], [-12, -112, 4.0, -26, 14], [36, -128, 4.0, -24, 13], [-10, -146, 4.6, -20, 16],
			[40, -158, 5.0, -12, 18], [14, -196, 7.0, 4, 24], [-26, 22, 4.0, 12, 14], [22, 14, 3.4, 7, 12]]:
		tower(Vector3(t[0], TOWN - 10, t[1]), t[2], t[3] - TOWN + 10, t[4])
		BurgMist.fall_ring(self, Vector3(t[0], t[3] + t[2] * 0.45, t[1]), t[2] * 1.24, 34.0)
	BurgMist.sea(self, Vector2(240, 280), Vector3(35, TOWN + 9, -75))


## Die drei Geraden der Strecke von oben gesehen.
func _on_route(at: Vector3, margin: float) -> bool:
	for area: Rect2 in [Rect2(-6, -76, 12, 82), Rect2(0, -77, 102, 17), Rect2(8, -158, 13, 82)]:
		if area.grow(margin).has_point(Vector2(at.x, at.z)):
			return true
	return false
