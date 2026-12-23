class_name MapTerrain
extends MapBase
## Hauteurs, strates, crêtes, falaises, eau.

var _lake: Vector2i
var _pond: Vector2i
var _pond_r: float


func _start(settings: MapGenSettings) -> void:
	o = settings
	dice = MapNoise.Dice.new(o.map_seed)
	w = o.width
	h = o.height
	n = w * h
	k_far = o.scale
	k_size = sqrt(k_far)
	k_mid = o.center
	na = MapNoise.new(dice)
	nb = MapNoise.new(dice)
	nc = MapNoise.new(dice)
	nd = MapNoise.new(dice)
	var angle := -PI / 2.0 + rr(-0.55, 0.55)
	ux = DetMath.cosine(angle)
	uy = DetMath.sine(angle)
	vx = -uy
	vy = ux
	side = 1.0 if dice.next() < 0.5 else -1.0
	cx = DetMath.round_up(w / 2.0 + (rr(-6, 6) + ux * 8.0 * o.uphill) * k_far)
	cy = DetMath.round_up(h / 2.0 + (rr(-4, 4) + uy * 10.0 * o.uphill) * k_far)
	for field: PackedFloat32Array in [high, hm, slope]:
		field.resize(n)
	for mask: PackedByteArray in [water, bio, wall, bare, road, bridge]:
		mask.resize(n)
	from_c.resize(n)
	for i: int in n:
		@warning_ignore("integer_division")
		from_c[i] = DetMath.hypot(i % w - cx, i / w - cy)


func _raise() -> void:
	var i := 0
	for y: int in h:
		for x: int in w:
			var rel := rel_of(x, y)
			var lat := lat_of(x, y)
			var sx := (x - cx) * vx + (y - cy) * vy
			var sy := (x - cx) * ux + (y - cy) * uy
			var ridge := 1.0 - absf(nb.fbm(sx / (13.0 * k_far), sy / (34.0 * k_far), 3))
			var v := 0.40 + 0.27 * rel + 0.30 * o.mountain * smoothstep(0.45, 1.35, rel)
			v += o.relief * (0.085 * na.fbm(x / (26.0 * k_far), y / (26.0 * k_far), 4) + 0.075 * (ridge - 0.55) * smoothstep(-0.9, 0.4, rel))
			v -= 0.05 * smoothstep(-0.4, -1.4, rel) * (1.0 - 0.5 * absf(lat))
			high[i] = v
			i += 1
	var middle := high[at(cx, cy)]
	for c: int in n:
		var d := from_c[c]
		var t := DetMath.expo(-(d * d) / (2.0 * 10.5 * 10.5 * o.terrace * o.terrace * k_mid * k_mid))
		high[c] = high[c] * (1.0 - 0.96 * t) + middle * 0.96 * t
	rock_line = 1.05 - 0.25 * o.mountain
	m2h = 1.0 / (120.0 * o.relief * o.vertical)


## Des plateaux étagés qui descendent de la montagne ; le village est au milieu de l'un d'eux.
func _cut_strata() -> void:
	if o.strata <= 0.0:
		return
	var step := o.strata_step / (120.0 * o.relief * o.vertical)
	var base := high[at(cx, cy)] - step * 0.5
	var i := 0
	for y: int in h:
		for x: int in w:
			var v := (high[i] - base) / step + 0.22 * nc.at(x / (9.0 * k_size) + 3.0, y / (9.0 * k_size) + 5.0)
			var f := floorf(v)
			var t := v - f
			var flat := base + step * (f + 0.18 * t + 0.82 * smoothstep(1.0 - o.cliff_width, 1.0, t))
			high[i] = high[i] + (flat - high[i]) * o.strata
			i += 1


## Des murs de roche qui traversent la vallée, percés d'un passage.
func _trace_crests() -> void:
	var k := 0
	var tries := 0
	while k < o.ridges and tries < 80:
		tries += 1
		var a := dice.next() * PI * 2.0
		var r0 := rr(15, 24) * k_far
		var length := rr(28, 44) * k_far
		var bend := rr(-0.5, 0.5)
		if crests.any(func(c: Dictionary) -> bool: return turn_between(c.a, a) < 0.8):
			continue
		var x1 := cx + DetMath.cosine(a) * r0
		var y1 := cy + DetMath.sine(a) * r0
		if rel_of(x1 + DetMath.cosine(a) * length, y1 + DetMath.sine(a) * length) > rock_line + 0.1:
			continue
		var tall := rr(9, 15)
		var gap := rr(0.35, 0.65)
		var line := PackedVector2Array()
		var exact: Array[Array] = []
		var q := 0.0
		while q <= length:
			var b := a + bend * q / length + 0.35 * nb.at(q / 9.0 + k * 7, 3.3)
			var px := x1 + DetMath.cosine(b) * q
			var py := y1 + DetMath.sine(b) * q
			if px < 0.0 or py < 0.0 or px > w - 1 or py > h - 1:
				break
			exact.append([px, py])
			line.append(Vector2(px, py))
			if absf(q / length - gap) * length >= 2.2:
				var thick := 1.1 + 0.5 * na.at(q / 5.0, k * 3)
				for ny: int in range(DetMath.round_up(py) - 3, DetMath.round_up(py) + 4):
					for nx: int in range(DetMath.round_up(px) - 3, DetMath.round_up(px) + 4):
						if inside(nx, ny) and DetMath.hypot(nx - px, ny - py) <= thick:
							wall[at(nx, ny)] = 1
			q += 0.5
		crests.append({"a": a, "hgt": tall, "line": line, "gap": gap})
		var kept: Array[Array] = []
		for j: int in range(0, exact.size(), 6):
			kept.append([DetMath.round_up(exact[j][0] * 10.0) / 10.0, DetMath.round_up(exact[j][1] * 10.0) / 10.0])
		structures.append({"type": "crete", "x": exact[0][0], "y": exact[0][1], "hauteur_m": tall, "passage": gap, "ligne": kept})
		k += 1


## Mini-falaises, plateaux rocheux et creux.
func _add_structures() -> void:
	var wanted := DetMath.round_up(rr(7, 11) * o.cliffs)
	var k := 0
	var tries := 0
	while k < wanted and tries < 200:
		tries += 1
		var r := (sqrt(dice.next()) * 54.0 + 12.0) * k_far
		var a := dice.next() * PI * 2.0
		var x0 := cx + DetMath.cosine(a) * r
		var y0 := cy + DetMath.sine(a) * r
		if x0 < 4.0 or y0 < 4.0 or x0 > w - 5 or y0 > h - 5:
			continue
		if structures.any(func(s: Dictionary) -> bool: return gap_to(s, x0, y0) < 9.0 * k_size):
			continue
		if rel_of(x0, y0) > rock_line - 0.2:
			continue
		var roll := dice.next()
		if roll < 0.5:
			_add_cliff(x0, y0)
		elif roll < 0.78:
			var rad := rr(2.6, 4.8) * k_size
			var tall := rr(5, 11)
			_stamp(x0, y0, rad, func(x: int, y: int, d: float) -> float:
				return tall * m2h * smoothstep(1.08, 0.9, d / (rad * (1.0 + 0.25 * nc.at(x / 3.0 + k, y / 3.0)))))
			structures.append({"type": "plateau", "x": x0, "y": y0, "rayon": rad, "hauteur_m": tall})
		else:
			var rad := rr(3.5, 6) * k_size
			var deep := rr(5, 9)
			_stamp(x0, y0, rad, func(x: int, y: int, d: float) -> float:
				return -(deep * m2h * smoothstep(1.1, 0.75, d / (rad * (1.0 + 0.2 * nc.at(x / 3.0, y / 3.0 + k))))))
			structures.append({"type": "creux", "x": x0, "y": y0, "rayon": rad, "profondeur_m": deep})
		k += 1


func _stamp(x0: float, y0: float, rad: float, height: Callable) -> void:
	var y := int(floorf(y0 - rad - 2.0))
	while y <= y0 + rad + 2.0:
		var x := int(floorf(x0 - rad - 2.0))
		while x <= x0 + rad + 2.0:
			if inside(x, y):
				high[at(x, y)] += height.call(x, y, DetMath.hypot(x - x0, y - y0))
			x += 1
		y += 1


## Une marche en travers de la pente, le haut côté montagne.
func _add_cliff(x0: float, y0: float) -> void:
	var length := rr(7, 16) * k_size
	var tall := rr(4, 9)
	var ta := DetMath.angle(vy, vx) + rr(-0.5, 0.5)
	var tx := DetMath.cosine(ta)
	var ty := DetMath.sine(ta)
	var sgn := 1.0 if -ty * ux + tx * uy > 0.0 else -1.0
	var y := maxi(0, int(floorf(y0 - length)))
	while y < minf(h, y0 + length):
		var x := maxi(0, int(floorf(x0 - length)))
		while x < minf(w, x0 + length):
			var along := (x - x0) * tx + (y - y0) * ty
			var across := ((x - x0) * -ty + (y - y0) * tx) * sgn
			var fall := smoothstep(length, length * 0.6, absf(along))
			if fall > 0.0:
				var step := clampf(across / 0.9 + 0.5, 0.0, 1.0) * smoothstep(-0.2, 1.0, 1.0 - maxf(0.0, across - 6.0) / 10.0)
				high[at(x, y)] += tall * m2h * fall * step - tall * m2h * fall * 0.5
			x += 1
		y += 1
	structures.append({"type": "falaise", "x": x0, "y": y0, "angle": ta, "longueur": length, "hauteur_m": tall})


func _dig_lake() -> void:
	var r_lake := rr(8.5, 12) * k_far
	_lake.x = DetMath.round_up(cx - ux * rr(40, 48) * k_far + vx * -side * rr(6, 18) * k_far)
	_lake.y = DetMath.round_up(cy - uy * rr(40, 48) * k_far + vy * -side * rr(6, 18) * k_far)
	var level := 1e9
	var soft := 2.0 * ((r_lake * 1.8) * (r_lake * 1.8))
	var i := 0
	for y: int in h:
		for x: int in w:
			var d := DetMath.hypot(x - _lake.x, y - _lake.y)
			high[i] -= 0.10 * DetMath.expo(-(d * d) / soft)
			if d < r_lake * 1.29: # le bruit ne dépasse jamais 1
				var a := DetMath.angle(y - _lake.y, x - _lake.x)
				if d < r_lake * (1.0 + 0.28 * nc.at(DetMath.cosine(a) * 1.3 + 7.0, DetMath.sine(a) * 1.3 + 7.0)):
					water[i] = Water.LAKE
					level = minf(level, high[i])
			i += 1
	for c: int in n:
		if water[c] == Water.LAKE:
			high[c] = level


func _run_river() -> void:
	var aside := side * rr(0.45, 0.9)
	var sx := DetMath.round_up(cx + ux * 42.0 * k_far * rr(0.72, 0.85) + vx * 34.0 * k_far * aside * 0.55)
	var sy := DetMath.round_up(cy + uy * 42.0 * k_far * rr(0.72, 0.85) + vy * 34.0 * k_far * aside * 0.55)
	river = _flow(at(clampi(sx, 3, w - 4), clampi(sy, 3, h - 4)))
	for c: int in river: # la gorge
		@warning_ignore("integer_division")
		var y := c / w
		var x := c % w
		for dy: int in range(-3, 4):
			for dx: int in range(-3, 4):
				var d := DetMath.hypot(dx, dy)
				if inside(x + dx, y + dy) and d <= 3.0 and water[at(x + dx, y + dy)] != Water.LAKE:
					high[at(x + dx, y + dy)] -= 0.028 * (1.0 - d / 3.2)
	for k: int in range(1, river.size()):
		if high[river[k]] > high[river[k - 1]] - 0.0008:
			high[river[k]] = high[river[k - 1]] - 0.0008
	for c: int in river:
		if water[c] != Water.LAKE:
			water[c] = Water.RIVER
	if crests.is_empty():
		return
	var tall := 0.0
	for crest: Dictionary in crests:
		tall += crest.hgt
	tall = tall / crests.size() * m2h
	for c: int in n:
		if wall[c] and not water[c]:
			high[c] += tall
		else:
			wall[c] = 0


func _flow(from: int) -> PackedInt32Array:
	var cost := PackedFloat64Array()
	cost.resize(n)
	cost.fill(INF)
	var before := PackedInt32Array()
	before.resize(n)
	before.fill(-1)
	var ground := PackedFloat64Array() # partie du coût propre à la case, calculée une fois
	ground.resize(n)
	ground.fill(-1.0)
	heap_clear()
	cost[from] = 0.0
	heap_push(from, 0.0)
	while _heap_n > 0:
		var c := heap_pop()
		if water[c] == Water.LAKE:
			return trace_back(before, c)
		var x := c % w
		@warning_ignore("integer_division")
		var y := c / w
		for k: int in 8:
			var nx := x + DX[k]
			var ny := y + DY[k]
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var i := ny * w + nx
			if ground[i] < 0.0:
				ground[i] = 0.6 * (nd.at(nx / 6.0, ny / 6.0) + 1.0)
			var total := cost[c] + DL[k] * (1.0 + 260.0 * maxf(0.0, high[i] - high[c]) + 2.5 * high[i]
				+ (40.0 if from_c[i] < 12.0 * k_mid else 0.0) + (25.0 if wall[i] else 0.0) + ground[i])
			if total < cost[i]:
				cost[i] = total
				before[i] = c
				heap_push(i, total)
	return PackedInt32Array()


static func trace_back(before: PackedInt32Array, end: int) -> PackedInt32Array:
	var path := PackedInt32Array()
	while end >= 0:
		path.append(end)
		end = before[end]
	path.reverse()
	return path


func _measure() -> void:
	var low := INF
	for v: float in high:
		low = minf(low, v)
	var scale := 120.0 * o.relief * o.vertical
	for i: int in n:
		hm[i] = (high[i] - low) * scale
	for y: int in h:
		for x: int in w:
			var xa := maxi(0, x - 1)
			var xb := mini(w - 1, x + 1)
			var ya := maxi(0, y - 1)
			var yb := mini(h - 1, y + 1)
			slope[at(x, y)] = DetMath.hypot((hm[at(xb, y)] - hm[at(xa, y)]) / ((xb - xa) * CELL_M), (hm[at(x, yb)] - hm[at(x, ya)]) / ((yb - ya) * CELL_M))
	_pond.x = DetMath.round_up(cx - ux * rr(16, 30) * k_far + vx * side * rr(36, 46) * k_far)
	_pond.y = DetMath.round_up(cy - uy * rr(16, 30) * k_far + vy * side * rr(36, 46) * k_far)
	_pond_r = rr(2.6, 3.6) * k_size
	for y: int in h:
		for x: int in w:
			if DetMath.hypot(x - _pond.x, y - _pond.y) < _pond_r and not water[at(x, y)]:
				water[at(x, y)] = Water.POND
