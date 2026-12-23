class_name MapPlaces
extends MapBiomes
## La place, les bâtiments, les maisons et les lieux de travail.

var _used: Array[float] = [] ## directions déjà prises, vues de la place


func _pick(keep: Callable, score: Callable, tries: int = 900) -> Dictionary:
	var best := {}
	var best_score := -INF
	for _try: int in tries:
		var x := 2 + int(dice.next() * (w - 4))
		var y := 2 + int(dice.next() * (h - 4))
		var i := y * w + x
		if not keep.call(x, y, i):
			continue
		var s: float = score.call(x, y, i) + dice.next() * 0.5
		if s > best_score:
			best_score = s
			best = {"x": x, "y": y}
	return best


func _put(key: String, title: String, spot: Dictionary, extra: Dictionary = {}) -> void:
	if not spot.is_empty():
		var made := {"key": key, "nom": title, "x": spot.x, "y": spot.y}
		made.merge(extra, true)
		places[key] = made


func _open_around(spot: Dictionary, radius: int, limit: float, forest_only: bool = true) -> void:
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var nx: int = spot.x + dx
			var ny: int = spot.y + dy
			if dx * dx + dy * dy <= limit and inside(nx, ny) and (not forest_only or is_forest(at(nx, ny))):
				bio[at(nx, ny)] = Bio.MEADOW


func _angle_of(x: float, y: float) -> float:
	return DetMath.angle(y - cy, x - cx)


func _build_village() -> void:
	_put("place", "La place", {"x": cx, "y": cy})
	for y: int in range(-4, 5):
		for x: int in range(-4, 5):
			if x * x + y * y <= 13.0 * k_mid * k_mid and inside(cx + x, cy + y):
				bio[at(cx + x, cy + y)] = Bio.VILLAGE
	places["bucher"] = {"key": "bucher", "nom": "Bûcher", "x": cx + 2, "y": cy + 1, "hidden": true}
	_ring_put("forge", "Forge et charbon", func(x: int, y: int, _i: int) -> float:
		return -DetMath.hypot(x - (cx + ux * 9.0 * k_mid), y - (cy + uy * 9.0 * k_mid)))
	_ring_put("taverne", "Taverne", func(_x: int, _y: int, i: int) -> float:
		return -absf(from_c[i] - 6.5 * k_mid))
	_ring_put("garde", "Garde-manger", func(x: int, y: int, i: int) -> float:
		return -absf(from_c[i] - 6.5 * k_mid) - 0.3 * absf(lat_of(x, y) * 34.0 * k_far))
	_ring_put("prison", "Prison", func(x: int, y: int, i: int) -> float:
		return -absf(from_c[i] - 7.0 * k_mid) + 2.0 * side * lat_of(x, y))
	_ring_put("eglise", "Église", func(_x: int, _y: int, i: int) -> float:
		return hm[i] * 0.4 - absf(from_c[i] - 10.0 * k_mid))
	if places.has("eglise"):
		var church := places["eglise"]
		_put("cimetiere", "Cimetière", _pick(func(x: int, y: int, i: int) -> bool:
			var d := gap_to(church, x, y)
			return walk(i) and d >= 3.0 * k_mid and d <= 5.0 * k_mid and clear_of(ring, x, y, 2.8 * k_mid),
			func(_x: int, _y: int, i: int) -> float: return from_c[i], 600))
	if o.glades > 0.0:
		for building: Dictionary in ring:
			_open_around(building, ceili(o.glades), o.glades * o.glades)
		if places.has("cimetiere"):
			_open_around(places["cimetiere"], ceili(o.glades), o.glades * o.glades)
	_build_homes()


func _ring_put(key: String, title: String, score: Callable) -> void:
	var spot := _pick(func(x: int, y: int, i: int) -> bool:
		return from_c[i] >= 6.0 * k_mid and from_c[i] <= 13.0 * k_mid and walk(i) and slope[i] < 0.22 and clear_of(ring, x, y, 3.6 * k_mid),
		score, 1400)
	if not spot.is_empty():
		_put(key, title, spot, {"bat": true})
		ring.append(places[key])


func _home_ok(x: int, y: int, i: int, r0: float, r1: float, gap: float) -> bool:
	return from_c[i] >= r0 and from_c[i] <= r1 and walk(i) and bio[i] != Bio.DEEP and slope[i] < 0.25 \
		and clear_of(ring, x, y, gap) and clear_of(homes, x, y, gap)


func _add_home(spot: Dictionary, group: String) -> void:
	if spot.is_empty():
		return
	var key := "maison%d" % homes.size()
	_put(key, "Maison", spot, {"bat": true, "maison": true, "groupe": group})
	homes.append(places[key])
	_open_around(spot, 1, 2.0)


## Quelques maisons près de la place, un hameau, et des maisons isolées.
func _build_homes() -> void:
	var gap := o.house_spacing
	for k: int in o.homes_center:
		var way := (1.0 if k % 2 else -1.0) * side
		_add_home(_pick(func(x: int, y: int, i: int) -> bool: return _home_ok(x, y, i, 6.0 * k_mid, 13.0 * k_mid, 5.0 * gap * k_mid),
			func(x: int, y: int, i: int) -> float: return way * lat_of(x, y) - absf(from_c[i] - 9.0 * k_mid) * 0.3, 1200), "centre")
	var hamlet := _pick(func(x: int, y: int, i: int) -> bool:
		return _home_ok(x, y, i, 18.0 * k_far, 30.0 * k_far, 9.0 * gap * k_size) and slope[i] < 0.15,
		func(_x: int, _y: int, i: int) -> float: return -absf(from_c[i] - 22.0 * k_far) * 0.2, 1500)
	if not hamlet.is_empty():
		_add_home(hamlet, "hameau")
		for _k: int in o.homes_hamlet - 1:
			_add_home(_pick(func(x: int, y: int, i: int) -> bool:
				return gap_to(hamlet, x, y) <= 7.0 * gap * k_size and _home_ok(x, y, i, 12.0 * k_far, 30.0 * k_far, 4.5 * gap * k_size),
				func(_x: int, _y: int, _i: int) -> float: return 0.0, 800), "hameau")
	for _k: int in o.homes_isolated:
		_add_home(_pick(func(x: int, y: int, i: int) -> bool: return _home_ok(x, y, i, 24.0 * k_far, 44.0 * k_far, 15.0 * gap * k_far),
			func(x: int, y: int, _i: int) -> float: return minf(_nearest(homes, x, y, 99.0), 16.0) * 0.3, 1500), "isolee")
	for home: Dictionary in homes:
		if home.groupe == "centre":
			ring.append(home)


func _nearest(list: Array, x: float, y: float, start: float) -> float:
	for other: Dictionary in list:
		start = minf(start, gap_to(other, x, y))
	return start


## Un lieu reculé, dans une direction encore libre.
func _far_site(key: String, title: String, keep: Callable, r0: float, r1: float, extra: Dictionary = {}) -> void:
	_put(key, title, _pick(func(x: int, y: int, i: int) -> bool: return from_c[i] >= r0 and from_c[i] <= r1 and keep.call(x, y, i),
		func(x: int, y: int, i: int) -> float:
			var a := _angle_of(x, y)
			var free := 9.0
			for used: float in _used:
				free = minf(free, turn_between(a, used))
			var alone := o.spread * minf(_nearest(places.values(), x, y, 99.0), 20.0) if o.spread > 0.0 else 0.0
			return minf(free, 1.2) * 6.0 - absf(from_c[i] - (r0 + r1) / 2.0) * 0.08 + alone, 1500), extra)
	if places.has(key):
		_used.append(_angle_of(places[key].x, places[key].y))


func _pick_in_clearing(clearing: Dictionary) -> Dictionary:
	return _pick(func(x: int, y: int, i: int) -> bool: return is_open(i) and gap_to(clearing, x, y) <= clearing.r,
		func(x: int, y: int, _i: int) -> float: return -gap_to(clearing, x, y), 1500)


func _place_work() -> void:
	var by_forest := func(j: int) -> bool: return is_forest(j)
	var by_rock := func(j: int) -> bool: return bio[j] == Bio.ROCK
	_put("lisiere", "Lisière", _pick(func(x: int, y: int, i: int) -> bool:
		return walk(i) and not is_forest(i) and from_c[i] >= 10.0 * k_far and from_c[i] <= 22.0 * k_far and near(x, y, 1, by_forest),
		func(x: int, y: int, i: int) -> float:
			return -slope[i] * 8.0 - absf(from_c[i] - 14.0 * k_far) * 0.3 + (4.0 if side * lat_of(x, y) > 0.15 else 0.0), 2000))
	_put("mine", "Mine", _pick(func(x: int, y: int, i: int) -> bool:
		return walk(i) and from_c[i] >= far(40) and from_c[i] <= far(62) and rel_of(x, y) > 0.5 and near(x, y, 1, by_rock),
		func(x: int, y: int, i: int) -> float: return -absf(from_c[i] - far(48)) * 0.3 - absf(lat_of(x, y)) * 2.0), {"sombre": true})
	if places.has("mine"):
		var mine := places["mine"]
		_put("galerie", "Galerie du fond", _pick(func(x: int, y: int, i: int) -> bool:
			var d := gap_to(mine, x, y)
			return walk(i) and d >= 8.0 * k_far and d <= 18.0 * k_far and (rel_of(x, y) > 0.7 or near(x, y, 1, by_rock)),
			func(x: int, y: int, i: int) -> float: return hm[i] * 0.2 - absf(gap_to(mine, x, y) - 12.0 * k_far) * 0.2), {"sombre": true})
		var yard := {"x": mine.x + (cx - mine.x) * 0.32, "y": mine.y + (cy - mine.y) * 0.32}
		_put("carreau", "Carreau de la mine", _pick(func(x: int, y: int, i: int) -> bool:
			return walk(i) and bio[i] != Bio.DEEP and slope[i] < 0.4 and gap_to(yard, x, y) < 9.0 * k_size,
			func(x: int, y: int, i: int) -> float: return -slope[i] * 6.0 - gap_to(yard, x, y) * 0.3))
		_used.append(_angle_of(mine.x, mine.y))
	for clearing: Dictionary in [_clear_fields, _clear_walnut]:
		if not clearing.is_empty():
			_used.append(_angle_of(clearing.x, clearing.y))
	_used.append(_angle_of(_lake.x, _lake.y))
	var in_deep := func(_x: int, _y: int, i: int) -> bool: return bio[i] == Bio.DEEP
	_far_site("coupeA", "Coupe", func(_x: int, _y: int, i: int) -> bool: return bio[i] == Bio.FOREST, far(32), far(50))
	_far_site("piegesA", "Pièges", in_deep, far(36), far(56), {"sombre": true})
	_far_site("coupeB", "Coupe", func(_x: int, _y: int, i: int) -> bool: return is_forest(i), far(32), far(52), {"sombre": false})
	_far_site("piegesB", "Pièges", in_deep, far(36), far(58), {"sombre": true})
	if not _clear_walnut.is_empty():
		_put("noyeraie", "Noyeraie", _pick_in_clearing(_clear_walnut))
	if places.has("noyeraie"):
		_used.append(_angle_of(places["noyeraie"].x, places["noyeraie"].y))
	else:
		_far_site("noyeraie", "Noyeraie", func(x: int, y: int, i: int) -> bool: return is_open(i) and near(x, y, 2, by_forest), far(30), far(46))
	_far_site("ruine", "Cabane abandonnée", in_deep, far(30), far(56), {"sombre": true})
	if places.has("coupeB") and bio[at(places["coupeB"].x, places["coupeB"].y)] == Bio.DEEP:
		places["coupeB"].sombre = true
	_put("noyers", "Vieux noyers", _pick(func(x: int, y: int, i: int) -> bool:
		return walk(i) and not is_forest(i) and from_c[i] >= 13.0 * k_far and from_c[i] <= 22.0 * k_far and clear_of(ring, x, y, 3.0),
		func(x: int, y: int, _i: int) -> float: return -gap_to(places["cimetiere"], x, y) * 0.2 if places.has("cimetiere") else 0.0))
	_place_by_water()
	_place_fields()
	_far_site("autel", "Pierres levées", in_deep, 50.0 * k_far, 80.0 * k_far, {"sombre": true})
	if places.has("autel"):
		_open_around(places["autel"], 2, 5.0, false)
	if not _clear_far.is_empty():
		_put("prairie", "Prairie reculée", _pick_in_clearing(_clear_far))
	if not places.has("prairie"):
		_put("prairie", "Prairie reculée", _pick(func(x: int, y: int, i: int) -> bool:
			return is_open(i) and from_c[i] >= 32.0 * k_far and near(x, y, 3, by_forest),
			func(x: int, y: int, i: int) -> float:
				return from_c[i] * 0.1 + (minf(12.0, gap_to(places["autel"], x, y)) * 0.2 if places.has("autel") else 0.0), 2000))
	var fall := 0.0
	var spot := -1
	for k: int in range(3, river.size()):
		var drop := hm[river[k - 3]] - hm[river[k]]
		if water[river[k]] == Water.RIVER and drop > fall:
			fall = drop
			spot = river[k]
	if spot >= 0:
		@warning_ignore("integer_division")
		_put("cascade", "Cascade", {"x": spot % w, "y": spot / w}, {"chute": DetMath.round_up(fall)})


## Moulin et nasses sur la rivière, ponton du lac, étang.
func _place_by_water() -> void:
	var bank: Array[Dictionary] = []
	for k: int in river.size():
		var c := river[k]
		if water[c] != Water.RIVER:
			continue
		for d: int in 8:
			var nx := c % w + DX[d]
			@warning_ignore("integer_division")
			var ny := c / w + DY[d]
			if inside(nx, ny) and walk(at(nx, ny)):
				bank.append({"x": nx, "y": ny, "k": k})
				break
	var mill := {}
	var best := -INF
	for b: Dictionary in bank:
		var i := at(b.x, b.y)
		var s := -absf(from_c[i] - 16.0 * k_far) - slope[i] * 10.0
		if from_c[i] >= 11.0 * k_far and from_c[i] <= maxf(26.0 * k_far, 16.0) and s > best:
			best = s
			mill = b
	if not mill.is_empty():
		_put("moulin", "Moulin", mill, {"maisonIsolee": true})
		var up := bank.filter(func(b: Dictionary) -> bool:
			return b.k < mill.k - 6.0 * k_far and dist(b, mill) >= 8.0 * k_far and dist(b, mill) <= maxf(22.0 * k_far, 14.0))
		var down := bank.filter(func(b: Dictionary) -> bool:
			return b.k > mill.k + 6.0 * k_far and dist(b, mill) >= 8.0 * k_far and dist(b, mill) <= maxf(24.0 * k_far, 15.0))
		if up.is_empty():
			up = bank.filter(func(b: Dictionary) -> bool: return b.k < mill.k - 2)
		if down.is_empty():
			down = bank.filter(func(b: Dictionary) -> bool: return b.k > mill.k + 2)
		if not up.is_empty():
			_put("nassesHaut", "Nasses du haut", up[up.size() >> 1])
		if not down.is_empty():
			_put("nassesBas", "Nasses du bas", down[down.size() >> 1])
	var pier := {}
	best = INF
	var lake := INF
	for i: int in n:
		if water[i] == Water.LAKE:
			lake = minf(lake, hm[i])
	for i: int in n:
		@warning_ignore("integer_division")
		var y := i / w
		if walk(i) and water[i] == Water.NONE and near(i % w, y, 1, func(j: int) -> bool: return water[j] == Water.LAKE):
			var d := from_c[i] + dice.next() * 3.0
			if o.strata > 0.0: # pas en haut d'une falaise
				d += maxf(0.0, hm[i] - lake - 2.0) * 3.0
			if d < best:
				best = d
				pier = {"x": i % w, "y": y}
	_put("lac", "Ponton du lac", pier)
	if not pier.is_empty():
		_put("pecheurM", "Maison du pêcheur", _pick(func(x: int, y: int, i: int) -> bool:
			var d := gap_to(pier, x, y)
			return walk(i) and not is_forest(i) and d >= 2.0 and d <= 4.0 and water[i] == Water.NONE,
			func(_x: int, _y: int, _i: int) -> float: return 0.0, 400), {"bat": true, "maisonIsolee": true})
	var pond := {}
	best = INF
	for i: int in n:
		@warning_ignore("integer_division")
		var y := i / w
		if from_c[i] < best and walk(i) and near(i % w, y, 1, func(j: int) -> bool: return water[j] == Water.POND):
			best = from_c[i]
			pond = {"x": i % w, "y": y}
	_put("etang", "Étang", pond)


func _place_fields() -> void:
	var fields: Array[Dictionary] = []
	var plain := _clear_fields
	for key: String in ["champA", "champB"]:
		var spot: Dictionary
		if not plain.is_empty():
			spot = _pick(func(x: int, y: int, i: int) -> bool:
				return bio[i] == Bio.MEADOW and gap_to(plain, x, y) <= plain.r - 2.0 * k_size and clear_of(fields, x, y, 6.0 * k_size),
				func(x: int, y: int, i: int) -> float: return -slope[i] * 8.0 + minf(8.0, _nearest(fields, x, y, 9.0)), 1500)
			if spot.is_empty():
				spot = _pick(func(x: int, y: int, i: int) -> bool:
					return (bio[i] == Bio.MEADOW or bio[i] == Bio.FOREST) and gap_to(plain, x, y) <= plain.r + 1.0 and clear_of(fields, x, y, 4.5 * k_size),
					func(_x: int, _y: int, _i: int) -> float: return 0.0, 1500)
		else:
			spot = _pick(func(x: int, y: int, i: int) -> bool:
				return bio[i] == Bio.MEADOW and slope[i] < 0.14 and from_c[i] >= 17.0 * k_far and from_c[i] <= 38.0 * k_far \
					and clear_of(fields, x, y, 13.0 * k_far) and clear_of(ring, x, y, 7.0 * k_far),
				func(x: int, y: int, i: int) -> float: return -side * lat_of(x, y) * 2.0 - rel_of(x, y) - slope[i] * 8.0, 1500)
		if spot.is_empty():
			continue
		fields.append(spot)
		var rx := rr(3, 4.2) * k_size
		var ry := rr(2.2, 3.2) * k_size
		var a := rr(0, PI)
		var ca := DetMath.cosine(a)
		var sa := DetMath.sine(a)
		for dy: int in range(-7, 8):
			for dx: int in range(-7, 8):
				if not inside(spot.x + dx, spot.y + dy):
					continue
				var px := (dx * ca + dy * sa) / rx
				var py := (-dx * sa + dy * ca) / ry
				var i := at(spot.x + dx, spot.y + dy)
				if px * px + py * py <= 1.0 and (bio[i] == Bio.MEADOW or bio[i] == Bio.FOREST) and slope[i] < 0.3:
					bio[i] = Bio.FIELD
		_put(key, "Champ", spot)
	if not places.has("champA"):
		return
	var field := places["champA"]
	_put("ferme", "Ferme", _pick(func(x: int, y: int, i: int) -> bool:
		var d := gap_to(field, x, y)
		return walk(i) and bio[i] != Bio.FIELD and bio[i] != Bio.DEEP and d >= 3.0 * k_size and d <= 9.0 * k_size and clear_of(ring, x, y, 6.0),
		func(x: int, y: int, i: int) -> float:
			return -slope[i] * 6.0 - (3.0 if is_forest(i) else 0.0) - (gap_to(places["moulin"], x, y) * 0.05 if places.has("moulin") else 0.0), 1200),
		{"bat": true, "maisonIsolee": true})
	if places.has("ferme"):
		_open_around(places["ferme"], 1, 2.0)
