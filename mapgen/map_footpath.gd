class_name MapFootpath
extends RefCounted
## Le sentier qui mène du chemin à la porte de chaque lieu de ronde, taillé à une pente praticable.
## Un bâtiment au bord de l'eau est parfois loin du chemin, dans un creux aux bords raides.

const REACH: float = 60.0 ## m de détour au plus
const SLOPE: float = 0.6
const HALF: float = 1.0 ## m
const FADE: float = 3.2 ## m, talus de chaque côté


## Un lieu sans sentier possible est noté dans `shape.cut_off`.
static func lead_everywhere(shape: MapShape) -> void:
	var wanted: Dictionary[String, bool] = {}
	for job: Dictionary in MapScore.JOBS:
		for key: String in job.s1 + job.s2 + [job.s3]:
			wanted[key] = true
	for site: Dictionary in shape.sites:
		if wanted.has(site.key) and site.key != "lac": # le ponton part déjà de la rive
			var route := _route(shape, (site.middle as Transform3D) * Vector3(0, 0, site.half.y + 1.25))
			if route.is_empty():
				shape.cut_off.append(site.key)
			elif route.size() > 1:
				_dig(shape, route)


## Le trajet le plus facile jusqu'au chemin, en points fins. Une pente trop forte se paie en détour.
static func _route(shape: MapShape, front: Vector3) -> Array[Vector3]:
	var start := shape.fine_at(front.x, front.z)
	var level := shape.heights[start]
	var costs: Dictionary[int, float] = {start: 0.0}
	var longs: Dictionary[int, float] = {start: 0.0}
	var before: Dictionary[int, int] = {}
	var closed: Dictionary[int, bool] = {}
	var heap := shape.map
	heap.heap_clear()
	heap.heap_push(start, 0.0)
	var best := INF
	var end := -1
	while not heap.heap_is_empty():
		var i := heap.heap_pop()
		if closed.has(i):
			continue
		closed[i] = true
		if costs[i] >= best or longs[i] > REACH:
			break
		if shape.road_gap[i] < -0.3 and shape.deck_gap[i] > 2.0:
			var total := costs[i] + 6.0 * maxf(0.0, absf(shape.heights[i] - level) / SLOPE - longs[i])
			if total < best:
				best = total
				end = i
		for d: int in 8:
			var next := i + MapBase.DX[d] + MapBase.DY[d] * shape.wide
			if closed.has(next) or not _is_free(shape, next, longs[i] < 4.0):
				continue
			var step := MapShape.STEP * (1.0 if d < 4 else sqrt(2.0))
			var cost := costs[i] + step * (0.4 if shape.road_gap[next] < 0.0 else 1.0) + maxf(0.0, absf(shape.heights[next] - shape.heights[i]) - step * SLOPE) * 1.5
			if cost < costs.get(next, INF):
				costs[next] = cost
				longs[next] = longs[i] + step
				before[next] = i
				heap.heap_push(next, cost)
	var route: Array[Vector3] = []
	while end >= 0:
		route.push_front(shape.fine_point(end))
		end = before.get(end, -1)
	return route


static func _is_free(shape: MapShape, i: int, at_door: bool) -> bool:
	if i < 0 or i >= shape.heights.size() or shape.site_gap[i] < (0.6 if at_door else 1.7) or shape.river_gap[i] < 0.8:
		return false
	var at := shape.fine_point(i)
	var c := shape.cell_at(at.x, at.z)
	var water := shape.map.water[c]
	return shape.is_inside(at, 2.5) and not shape.is_massif(c) and water != MapBase.Water.LAKE and water != MapBase.Water.POND


static func _dig(shape: MapShape, route: Array[Vector3]) -> void:
	var line := MapShape.smooth(route)
	var along := PackedFloat32Array([0.0])
	for k: int in range(1, line.size()):
		along.append(along[-1] + Vector2(line[k].x - line[k - 1].x, line[k].z - line[k - 1].z).length())
	var long := along[-1]
	var first := line[0].y
	var last := line[-1].y
	var slope := maxf(SLOPE, absf(last - first) / maxf(long, 0.1) * 1.01)
	var wanted := PackedFloat32Array()
	for k: int in line.size(): # ni plus haut ni plus bas que ce que la pente permet depuis les deux bouts
		var left := long - along[k]
		wanted.append(clampf(line[k].y, maxf(first - slope * along[k], last - slope * left), minf(first + slope * along[k], last + slope * left)))
	for k: int in line.size():
		for n: int in line.size():
			line[k].y = minf(line[k].y if n else INF, wanted[n] + slope * absf(along[k] - along[n]))
	var gap := PackedFloat32Array()
	gap.resize(shape.heights.size())
	gap.fill(INF)
	var target := gap.duplicate()
	for k: int in line.size() - 1:
		shape.mark(line[k], line[k + 1], HALF, FADE, gap, target)
	for i: int in _box(shape, line):
		if gap[i] < FADE:
			var hold := (1.0 - smoothstep(0.0, FADE, gap[i])) * smoothstep(0.0, 1.4, shape.road_gap[i]) * smoothstep(0.6, 1.5, shape.site_gap[i]) \
				* smoothstep(0.0, 0.8, shape.river_gap[i])
			var made := lerpf(shape.heights[i], target[i], hold)
			if shape.deck_gap[i] < 3.0:
				made = minf(made, maxf(shape.heights[i], shape.deck_y[i] - 0.5))
			shape.heights[i] = made
			shape.road_gap[i] = minf(shape.road_gap[i], gap[i])


## Les points fins autour du sentier.
static func _box(shape: MapShape, line: Array[Vector3]) -> PackedInt32Array:
	var zone := AABB(line[0], Vector3.ZERO)
	for at: Vector3 in line:
		zone = zone.expand(at)
	zone = zone.grow(HALF + FADE + MapShape.STEP)
	var found := PackedInt32Array()
	var corner := shape.fine_at(zone.position.x, zone.position.z)
	var last := shape.fine_at(zone.end.x, zone.end.z)
	@warning_ignore("integer_division")
	for z: int in range(corner / shape.wide, last / shape.wide + 1):
		for x: int in range(corner % shape.wide, last % shape.wide + 1):
			found.append(z * shape.wide + x)
	return found
