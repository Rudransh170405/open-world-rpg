class_name CarSpots
extends RefCounted
## Where cars stand in the city: at the kerbs of the streets and on the grounds of the venues and
## lots (police cars, the ambulance, driveways). Worked out from the layout, always the same.
## A spot is {pos (on the road), yaw, kind, paint}.

const KERB := 4.75        ## m from the road's centreline
const PITCH := 7.5        ## m from one kerb spot to the next
const CLEAR := 17.0       ## m kept free at the junctions
const TAKEN := 0.42       ## share of the kerb spots with a car, downtown; fewer further out

static var _all: Array[Dictionary] = []

static func all() -> Array[Dictionary]:
	if not _all.is_empty():
		return _all
	for v in CityLots.everywhere():
		_all.append_array(v.cars)
	var rng := RandomNumberGenerator.new()
	rng.seed = CityLayout.SEED + 7
	var weights := PackedFloat32Array()
	for k: Array in CityLots.STREET:
		weights.append(k[1])
	var lines := CityLayout.road_lines()
	for i in lines.size() - 1:
		for r in range(1, lines.size() - 1):   # the ring road stays clear
			for along_x: bool in [true, false]:
				for side: float in [-1.0, 1.0]:
					var t := lines[i] + CLEAR
					while t < lines[i + 1] - CLEAR:
						var share := TAKEN * (1.0 - 0.5 * clampf(Vector2(t, lines[r]).length() / 900.0, 0.0, 1.0))
						var off := lines[r] + side * KERB
						var pos := Vector3(t, 0, off) if along_x else Vector3(off, 0, t)
						var here := rng.randf() < share
						var kind: StringName = CityLots.STREET[rng.rand_weighted(weights)][0]
						var paint: Color = CityLots.PAINTS[rng.randi() % CityLots.PAINTS.size()]
						var wobble := rng.randf_range(-0.03, 0.03)
						t += PITCH
						if not here or pos.distance_to(CityLayout.PLAYER_SPAWN) < 22.0:
							continue
						# they drive on the right: the kerb side decides which way a car points
						var yaw := (PI * 0.5 if side > 0.0 else -PI * 0.5) if along_x else (0.0 if side < 0.0 else PI)
						_all.append({pos = pos, yaw = yaw + wobble, kind = kind, paint = paint})
	return _all
