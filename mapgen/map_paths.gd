class_name MapPaths
extends MapPlaces
## Routes, sentiers, rampes, passerelles et temps de marche.

const WOVEN: Array[String] = ["coupeA", "coupeB", "lisiere", "piegesA", "piegesB", "mine", "galerie", "carreau", "noyeraie", "noyers", "moulin", "lac", "etang",
	"nassesBas", "nassesHaut", "champA", "champB"]

var roads: Array[PackedInt32Array] = []
var trails: Array[PackedInt32Array] = []
var passages: Array[Dictionary] = [] ## rampes et passerelles
var ramp := PackedByteArray()

var _strat: bool
var _reuse: float = 0.45 ## coût d'une route déjà tracée quand on en trace une autre
var _spans: Dictionary[int, Array] = {} ## passerelles possibles : case -> [[case, longueur], ...]
var _links: Dictionary[int, Array] = {} ## passerelles construites
var _ease := PackedFloat64Array() ## allure selon la pente, par case et direction ; -1 : pas encore calculée


func _build_paths() -> void:
	_strat = o.strata > 0.0 or o.ridges > 0
	ramp.resize(n)
	_ease.resize(n * 8)
	_ease.fill(-1.0)
	if _strat:
		_find_spans()
	for leg: Array in [["place", "carreau"], ["carreau", "mine"], ["place", "moulin"], ["moulin", "ferme"], ["ferme", "champA"], ["ferme", "champB"],
			["place", "lisiere"], ["place", "lac"], ["place", "eglise"], ["eglise", "cimetiere"]]:
		_build(leg[0], leg[1], 1)
	var around: Array[Array] = []
	for k: int in ring.size():
		around.append([_angle_of(ring[k].x, ring[k].y), k])
	around.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for k: int in around.size():
		_build(ring[around[k][1]].key, ring[around[(k + 1) % around.size()][1]].key, 1)
	for building: Dictionary in ring:
		_build("place", building.key, 1)
	for home: Dictionary in homes:
		if home.groupe != "centre":
			_build("place", home.key, 1)
	for key: String in ["coupeA", "coupeB", "piegesA", "piegesB", "noyeraie", "galerie", "etang", "autel", "prairie", "nassesHaut", "nassesBas", "noyers"]:
		var by_edge := places.has("lisiere") and (key.begins_with("coupe") or key.begins_with("pieges"))
		_build("lisiere" if by_edge else "place", key, 2)
	_weave()


## Des sentiers d'un lieu de travail à l'autre, en faisant le tour : ils recoupent les routes qui partent de la place.
func _weave() -> void:
	var around: Array[Array] = []
	for key: String in WOVEN:
		if places.has(key):
			around.append([_angle_of(places[key].x, places[key].y), around.size(), key])
	around.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	_reuse = 1.0 # sinon ils repasseraient tous par la place
	for turn: int in range(1, o.loops + 1):
		for k: int in around.size():
			_build(around[k][2], around[(k + turn) % around.size()][2], 2)
	_reuse = 0.45


## Une passerelle enjambe un vide de 5 m ou plus entre deux bords à la même hauteur.
func _find_spans() -> void:
	for y: int in range(1, h - 1):
		for x: int in range(1, w - 1):
			var i := y * w + x
			if not walk(i):
				continue
			for d: int in 8:
				for q: int in range(3, 7):
					var nx := x + DX[d] * q
					var ny := y + DY[d] * q
					if not inside(nx, ny):
						break
					var j := ny * w + nx
					if not walk(j) or absf(hm[j] - hm[i]) > 1.6 or DL[d] * q > 7.0:
						continue
					var low := 0.0
					var blocked := false
					for p: int in range(1, q):
						var z := minf(hm[i], hm[j]) - hm[(y + DY[d] * p) * w + x + DX[d] * p]
						low = maxf(low, z)
						blocked = blocked or z < 1.0
					if blocked or low < 5.0:
						continue
					if not _spans.has(i):
						_spans[i] = []
					_spans[i].append([j, DL[d] * q])
					break


func _linked(a: int, b: int) -> bool:
	for link: Array in _links.get(a, []):
		if link[0] == b:
			return true
	return false


## `building` : trace une route, réutilise l'existant et paie ponts et rampes. Sinon : temps de marche sur le réseau fini.
func _find_path(a: Dictionary, b: Dictionary, building: bool) -> Dictionary:
	var goal := at(b.x, b.y)
	var start := at(a.x, a.y)
	var bx: int = b.x
	var by: int = b.y
	var cost := PackedFloat64Array()
	cost.resize(n)
	cost.fill(INF)
	var done := cost.duplicate() # coût au dernier passage : inutile de repasser à l'identique
	var before := PackedInt32Array()
	before.resize(n)
	before.fill(-1)
	var v_max := 2.4 if building else 1.15
	var limit := 0.7 if _strat else 0.9
	var jumps := _spans if building else _links
	heap_clear()
	cost[start] = 0.0
	heap_push(start, 0.0)
	while _heap_n > 0:
		var c := heap_pop()
		if c == goal:
			break
		var here := cost[c]
		if done[c] == here:
			continue
		done[c] = here
		var x := c % w
		@warning_ignore("integer_division")
		var y := c / w
		if _strat and jumps.has(c):
			for jump: Array in jumps[c]:
				var i: int = jump[0]
				var length: float = jump[1]
				var total := here + ((length * 0.45 if _linked(c, i) else length + 7.0) if building else length)
				if total < cost[i]:
					cost[i] = total
					before[i] = c
					@warning_ignore("integer_division")
					heap_push(i, total + DetMath.hypot(i % w - bx, i / w - by) / v_max)
		for d: int in 8:
			var nx := x + DX[d]
			var ny := y + DY[d]
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var i := ny * w + nx
			var kind := bio[i]
			var way := road[i]
			var speed: float
			if kind == Bio.WATER:
				if building:
					if water[i] != Water.RIVER:
						continue
					speed = 0.05
				elif bridge[i]:
					speed = 1.0
				else:
					continue
			elif kind == Bio.ROCK:
				if i != goal:
					continue
				speed = 0.5
			else:
				speed = 1.0 if way == 1 else (0.88 if way == 2 else SPEED[kind])
			var ease := _ease[c * 8 + d]
			if ease == -1.0:
				var tilt := (hm[i] - hm[c]) / (DL[d] * CELL_M)
				ease = DetMath.expo(-2.6 * absf(tilt + 0.05)) / 0.878
				if absf(tilt) > limit: # à-pic : noté en négatif
					ease = -0.4 if _strat else -ease - 2.0
				_ease[c * 8 + d] = ease
			var extra := 0.0
			if ease < 0.0:
				if _strat:
					if not (ramp[i] and ramp[c]):
						if not building:
							continue
						extra = 9.0
					ease = 0.4
				elif way != 1:
					continue
				else:
					ease = -(ease + 2.0)
			var step := DL[d] / (speed * ease)
			if extra > 0.0:
				step += extra
			if building:
				step *= _reuse if way else 1.0
			if here + step < cost[i]:
				cost[i] = here + step
				before[i] = c
				heap_push(i, cost[i] + DetMath.hypot(nx - bx, ny - by) / v_max)
	return {} if cost[goal] == INF else {"path": trace_back(before, goal), "t": cost[goal]}


func _build(from: String, to: String, kind: int) -> void:
	if not places.has(from) or not places.has(to):
		return
	var found := _find_path(places[from], places[to], true)
	if found.is_empty():
		return
	var path: PackedInt32Array = found.path
	if _strat:
		_mark_passages(path)
	for c: int in path:
		if bio[c] == Bio.WATER:
			bridge[c] = 1
			road[c] = 1
		elif kind == 1 or not road[c]:
			road[c] = kind
	(roads if kind == 1 else trails).append(path)


func _mark_passages(path: PackedInt32Array) -> void:
	for q: int in range(1, path.size()):
		var a := path[q - 1]
		var b := path[q]
		@warning_ignore("integer_division")
		var length := DetMath.hypot(b % w - a % w, b / w - a / w)
		if length > 1.5:
			if not _linked(a, b):
				for ends: Array in [[a, b], [b, a]]:
					if not _links.has(ends[0]):
						_links[ends[0]] = []
					_links[ends[0]].append([ends[1], length])
				passages.append({"type": "passerelle", "a": a, "b": b, "m": length * CELL_M})
		elif absf(hm[b] - hm[a]) / (length * CELL_M) > 0.7 and not (ramp[a] and ramp[b]):
			ramp[a] = 1
			ramp[b] = 1
			passages.append({"type": "rampe", "a": a, "b": b, "m": absf(hm[b] - hm[a])})
