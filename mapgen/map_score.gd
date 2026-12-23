class_name MapScore
extends MapPaths
## Postes de guet, rondes, lanternes et note sur 14 critères.

const JOBS: Array[Dictionary] = [
	{"id": "bucheron", "nom": "Bûcheron", "s1": ["coupeA", "coupeB"], "s2": ["lisiere"], "s3": "bucher"},
	{"id": "chasseur", "nom": "Chasseur", "s1": ["piegesA", "piegesB"], "s2": ["lisiere"], "s3": "garde"},
	{"id": "mineur", "nom": "Mineur", "s1": ["mine", "galerie"], "s2": ["carreau"], "s3": "forge"},
	{"id": "allumeur", "nom": "Allumeur", "s1": ["noyeraie", "noyers"], "s2": ["moulin"], "s3": "place"},
	{"id": "pecheur", "nom": "Pêcheur", "s1": ["lac", "etang"], "s2": ["nassesBas", "nassesHaut"], "s3": "garde"},
	{"id": "fermier", "nom": "Fermier", "s1": ["champA", "champB"], "s2": ["moulin"], "s3": "garde"}]
const TITLES: Dictionary[String, String] = {"foret": "Forêt", "degrade": "Forêt en dégradé", "clairieres": "Clairières", "relief": "Relief",
	"angles": "Angles morts", "rondes": "Rondes justes", "isolement": "Premières étapes isolées", "sombre": "Zones sombres de jour",
	"traversee": "Grandes forêts à traverser", "carrefours": "Carrefours", "guet": "Postes de guet", "lanternes": "Lanternes",
	"prison": "Prison visible", "maisons": "Maisons dispersées"}
const NEEDED: Array[String] = ["nassesBas", "nassesHaut", "mine", "lac", "moulin", "lisiere", "champA", "champB", "coupeA", "coupeB",
	"piegesA", "piegesB", "noyeraie", "etang", "carreau", "galerie", "forge", "garde", "prison", "eglise"]
const PLACE_NAMES: Dictionary[String, String] = {"nassesBas": "nasses du bas", "nassesHaut": "nasses du haut", "mine": "mine", "lac": "ponton du lac",
	"moulin": "moulin", "lisiere": "lisière", "champA": "champ 1", "champB": "champ 2", "coupeA": "coupe 1", "coupeB": "coupe 2", "piegesA": "pièges 1",
	"piegesB": "pièges 2", "noyeraie": "noyeraie", "etang": "étang", "carreau": "carreau de la mine", "galerie": "galerie du fond", "forge": "forge",
	"garde": "garde-manger", "prison": "prison", "eglise": "église"}
const LIGHT_R: float = 5.0 ## cases

var rounds: Array[Dictionary] = []
var posts: Array[Dictionary] = []
var lanterns: Array[Dictionary] = []
var measures: Dictionary[String, float] = {}
var marks: Dictionary[String, float] = {} ## note de chaque critère, de 0 à 1
var score: float = 0.0 ## sur 100
var missing: Array[String] = []
var broken: Array[String] = []


## Ligne de vue : le relief la coupe, la forêt aussi (arbres de 14 m), sauf tout près de chaque bout.
func sees(ax: int, ay: int, bx: int, by: int, eye_a: float, eye_b: float) -> bool:
	var za := hm[ay * w + ax] + eye_a
	var zb := hm[by * w + bx] + eye_b
	var length := DetMath.hypot(bx - ax, by - ay)
	var count := ceili(length * 2.0)
	for s: int in range(1, count):
		var t := float(s) / count
		var i := int(ay + (by - ay) * t + 0.5) * w + int(ax + (bx - ax) * t + 0.5)
		var top: float = hm[i]
		if (bio[i] == Bio.FOREST or bio[i] == Bio.DEEP) and not bare[i] and t * length > 1.5 and (1.0 - t) * length > 1.5:
			top += TREE_M
		if top > za + (zb - za) * t:
			return false
	return true


func _place_posts() -> void:
	var targets: Array[Dictionary] = []
	var known := {}
	for job: Dictionary in JOBS:
		for key: String in job.s1 + job.s2:
			if places.has(key) and not known.has(key):
				known[key] = true
				targets.append(places[key])
	targets.append_array(homes)
	var spots: Array[Dictionary] = []
	var step := 2 if k_far < 0.8 else 3
	for y: int in range(2, h - 2, step):
		for x: int in range(2, w - 2, step):
			var i := y * w + x
			var d := from_c[i]
			if d < 6.0 * k_mid or d > 64.0 * k_far or bio[i] == Bio.DEEP or bio[i] == Bio.FIELD or bio[i] == Bio.MARSH:
				continue
			if not walk(i):
				continue
			var here := hm[i]
			if o.natural_posts == 1 and (not near(x, y, 2, func(j: int) -> bool: return hm[j] - here >= 9.0)
					or near(x, y, 2, func(j: int) -> bool: return here - hm[j] >= 5.0)):
				continue
			if o.natural_posts == 2 and not near(x, y, 2, func(j: int) -> bool: return here - hm[j] >= 4.5):
				continue
			var seen := 0
			var seen_far := 0
			for t: Dictionary in targets:
				if sees(x, y, t.x, t.y, o.far_post_eye, 1.7):
					seen_far += 1
					if d <= 16.0 * k_mid and sees(x, y, t.x, t.y, o.post_eye, 1.7):
						seen += 1
			spots.append({"x": x, "y": y, "d": d, "seen": seen, "seen_far": seen_far, "alt": here, "k": spots.size()})
	var by_view := func(field: String) -> Callable:
		return func(a: Dictionary, b: Dictionary) -> bool:
			if a[field] != b[field]:
				return a[field] > b[field]
			return a.alt > b.alt or (a.alt == b.alt and a.k < b.k)
	spots.sort_custom(by_view.call("seen"))
	var close := {}
	for spot: Dictionary in spots:
		if spot.d <= 16.0 * k_mid:
			close = spot
			break
	for k: int in spots.size(): # à égalité, gen.js garde l'ordre du premier tri
		spots[k].k = k
	spots.sort_custom(by_view.call("seen_far"))
	var away: Array[Dictionary] = []
	for spot: Dictionary in spots:
		if away.size() >= o.far_posts:
			break
		if spot.d < 32.0 * k_far or (not away.is_empty() and dist(spot, away[0]) < 22.0 * k_far):
			continue
		if near(spot.x, spot.y, 3, is_forest) and not sees(cx, cy, spot.x, spot.y, 1.7, 1.7):
			away.append(spot)
	for name: String in ["guetProche", "guetLoin", "guetLoin2"]:
		measures[name] = 0.0
	if not close.is_empty():
		_add_post("guetProche", "Poste de guet", close, "proche", float(close.seen) / targets.size())
	for k: int in away.size():
		_add_post(["guetLoin", "guetLoin2"][k], "Guet reculé", away[k], "loin", float(away[k].seen_far) / targets.size())
	if o.natural_posts > 0:
		for key: String in ["guetProche", "guetLoin", "guetLoin2"]:
			_build("place", key, 2)


func _add_post(key: String, title: String, spot: Dictionary, kind: String, share: float) -> void:
	_put(key, title, spot, {} if kind == "proche" else {"sombre": true})
	measures[key] = share
	var made := {"type": "guet", "x": spot.x, "y": spot.y, "poste": kind, "voit": DetMath.round_up(share * 100.0) / 100.0}
	posts.append(made)
	structures.append(made)


func _walk_rounds() -> void:
	for job: Dictionary in JOBS:
		var options: Array = []
		for k: int in job.s1.size():
			var keys: Array[String] = ["place", job.s1[k], job.s2[mini(k, job.s2.size() - 1)], job.s3]
			var legs: Array[PackedInt32Array] = []
			var time := 0.0
			var first := 0.0
			for leg: int in 3:
				if not places.has(keys[leg]) or not places.has(keys[leg + 1]):
					break
				var found := _find_path(places[keys[leg]], places[keys[leg + 1]], false)
				if found.is_empty():
					break
				legs.append(found.path)
				time += found.t
				if leg == 0:
					first = found.t
			if legs.size() < 3:
				if not broken.has(job.nom):
					broken.append(job.nom)
				options.append(null)
			else:
				options.append({"stops": keys.slice(1), "legs": legs, "t": time, "t1": first})
		rounds.append({"id": job.id, "nom": job.nom, "options": options})


func _place_lanterns() -> void:
	var lit := _lit_buildings()
	var spots: Array[Dictionary] = []
	for i: int in n:
		if road[i] == 1 and not bridge[i] and from_c[i] > 4.0 * k_mid and from_c[i] <= 15.0 * k_mid:
			@warning_ignore("integer_division")
			spots.append({"x": i % w, "y": i / w})
	var covered := {}
	for _k: int in o.lanterns:
		var best := {}
		var best_gain := -1.0
		for j: int in range(0, spots.size(), 2):
			var spot := spots[j]
			if not clear_of(lanterns, spot.x, spot.y, o.lantern_gap):
				continue
			var gain := 0.02 * from_c[at(spot.x, spot.y)]
			var count := 0
			for b: Dictionary in lit:
				if not covered.has(b.key) and dist(b, spot) <= LIGHT_R:
					count += 1
			if count + gain > best_gain:
				best_gain = count + gain
				best = spot
		if best.is_empty():
			break
		lanterns.append(best)
		for b: Dictionary in lit:
			if dist(b, best) <= LIGHT_R:
				covered[b.key] = true


func _lit_buildings() -> Array[Dictionary]:
	return ring # la forge, la taverne, le garde-manger, la prison, l'église et les maisons du centre


func _is_lit(p: Dictionary) -> bool:
	return from_c[at(p.x, p.y)] <= 6.0 * k_mid or lanterns.any(func(l: Dictionary) -> bool: return dist(l, p) <= LIGHT_R)


## Nombre de taches d'au moins `min_size` cases, avec leur centre.
func _patches(wanted: Callable, min_size: float) -> Array[Vector2]:
	var seen := PackedByteArray()
	seen.resize(n)
	var found: Array[Vector2] = []
	for start: int in n:
		if seen[start] or not wanted.call(start):
			continue
		var stack := PackedInt32Array([start])
		seen[start] = 1
		var count := 0
		var sx := 0
		var sy := 0
		while not stack.is_empty():
			var c := stack[-1]
			stack.resize(stack.size() - 1)
			var x := c % w
			@warning_ignore("integer_division")
			var y := c / w
			count += 1
			sx += x
			sy += y
			for d: int in 4:
				if inside(x + DX[d], y + DY[d]):
					var j := at(x + DX[d], y + DY[d])
					if not seen[j] and wanted.call(j):
						seen[j] = 1
						stack.append(j)
		if count >= min_size:
			found.append(Vector2(float(sx) / count, float(sy) / count))
	return found


func _rate() -> void:
	var m := measures
	_measure_forest(m)
	_measure_rounds(m)
	_measure_village(m)
	m["structures"] = structures.size()
	m["d_elev"] = hm[at(places["mine"].x, places["mine"].y)] - hm[at(places["lac"].x, places["lac"].y)] if places.has("mine") and places.has("lac") else 0.0
	var s := marks
	s["foret"] = 0.35 * band(m.forest, 0.78, 0.9, 0.12) + 0.35 * band(m.deep, 0.38, 0.52, 0.1) + 0.3 * band(m.deep_patches, 4, 20, 3)
	s["degrade"] = (band(m.ring1, 0.15, o.near_forest_max, 0.2) + band(m.ring2, 0.7, 0.92, 0.2) + band(m.ring3, 0.88, 0.99, 0.15)) / 3.0
	s["clairieres"] = 0.6 * band(m.clearings, 2, 4, 2) + 0.4 * m.clear_far
	s["relief"] = (band(m.d_elev, 50.0 * o.vertical, 400, 40.0 * o.vertical) + band(m.terrace, 0, 0.06, 0.08) + band(m.steep, 0.12, 0.35, 0.15)
		+ band(m.structures, 6, 14, 4)) / 4.0
	s["angles"] = band(m.hidden_area, 0.55, 0.85, 0.25)
	s["rondes"] = m.round_mark
	s["isolement"] = 0.5 * band(m.first_gap, 22.0 * k_far, 999, 12.0 * k_far) + 0.5 * band(m.hidden_first, 4, 6, 3)
	s["sombre"] = band(m.dark_first, 2, 3, 2)
	s["traversee"] = 0.5 * band(m.leg_forest, 0.5, 1, 0.25) + 0.5 * band(m.leg_time, o.leg_min, 130, 25)
	s["carrefours"] = band(m.pairs, 5, 15, 4)
	s["guet"] = (band(m.guetProche, o.post_near_min, 0.45, 0.12) + band(m.guetLoin, o.post_far_min, 0.7, 0.15) + band(m.guetLoin2, o.post_far2_min, 0.7, 0.15)) / 3.0
	s["lanternes"] = 0.6 * band(m.lit, 0.85, 1, 0.4) + 0.4 * band(m.dark_homes, 0.75, 1, 0.5)
	s["prison"] = m.prison_seen
	s["maisons"] = (band(m.home_gap, 8.0 * k_size, 18, 4.0 * k_size) + band(m.homes_far, 4, 6, 2) + band(m.homes_seen, 0.4, 0.75, 0.3)) / 3.0
	var weight := 0.0
	var sum := 0.0
	for key: String in TITLES:
		weight += o.weights[key]
		sum += o.weights[key] * s[key]
	for key: String in NEEDED:
		if not places.has(key):
			missing.append(key)
	score = 100.0 * sum / weight
	if not missing.is_empty() or not broken.is_empty():
		score *= 0.3
	score = DetMath.round_up(score * 10.0) / 10.0


func _measure_forest(m: Dictionary[String, float]) -> void:
	var land := 0
	var wooded := 0
	var deep := 0
	var steep := 0
	var flat := 0.0
	var flat_n := 0
	var ring_n: Array[int] = [0, 0, 0]
	var ring_f: Array[int] = [0, 0, 0]
	for i: int in n:
		if not walk(i):
			continue
		var tree := is_forest(i)
		var d := from_c[i]
		land += 1
		wooded += int(tree)
		deep += int(bio[i] == Bio.DEEP)
		steep += int(slope[i] > 0.25)
		if d <= 7.0 * k_mid:
			flat += slope[i]
			flat_n += 1
		if d >= 8.0 * k_far:
			var r := 0 if d < 16.0 * k_far else (1 if d < 28.0 * k_far else 2)
			ring_n[r] += 1
			ring_f[r] += int(tree)
	m["forest"] = float(wooded) / land
	m["deep"] = float(deep) / land
	m["steep"] = float(steep) / land
	m["terrace"] = flat / flat_n if flat_n else 1.0
	for r: int in 3:
		m["ring%d" % (r + 1)] = float(ring_f[r]) / ring_n[r] if ring_n[r] else 0.0
	m["deep_patches"] = _patches(func(i: int) -> bool: return bio[i] == Bio.DEEP, 15.0 * k_far * k_far).size()
	var plains := 0
	var reach := 0.0
	for middle: Vector2 in _patches(func(i: int) -> bool: return bio[i] == Bio.MEADOW and from_c[i] >= 22.0 * k_far, 45.0 * k_far * k_far):
		var d := DetMath.hypot(middle.x - cx, middle.y - cy)
		if d >= 26.0 * k_far:
			plains += 1
			reach = maxf(reach, d)
	m["clearings"] = plains
	m["clear_far"] = float(reach >= 38.0 * k_far)
	var hidden := 0
	var count := 0
	for y: int in range(0, h, 2):
		for x: int in range(0, w, 2):
			var i := y * w + x
			if from_c[i] < 8.0 * k_far or from_c[i] > 30.0 * k_far or not walk(i):
				continue
			count += 1
			hidden += int(not sees(cx, cy, x, y, 1.7, 1.7))
	m["hidden_area"] = 1.0 - float(count - hidden) / count if count else 0.0


func _measure_rounds(m: Dictionary[String, float]) -> void:
	var second := CELL_M / o.road_speed
	var times: Array[float] = []
	var firsts: Array[Dictionary] = []
	var cells: Array[Dictionary] = []
	var forest := 0
	var steps := 0
	var leg_time := 0.0
	for job: Dictionary in rounds:
		var used := {}
		cells.append(used)
		if job.options[0] == null:
			continue
		var option: Dictionary = job.options[0]
		times.append(option.t * second)
		firsts.append(places[option.stops[0]])
		leg_time += option.t1 * second
		for leg: PackedInt32Array in option.legs:
			for c: int in leg:
				if from_c[c] > 9.0 * k_far:
					used[c] = true
		for c: int in option.legs[0]:
			if from_c[c] >= 8.0 * k_far:
				steps += 1
				forest += int(is_forest(c))
	var count := times.size()
	m["leg_forest"] = float(forest) / steps if steps else 0.0
	m["leg_time"] = leg_time / count if count else 0.0
	var total := 0.0
	var good := 0.0
	for t: float in times:
		total += t
		good += band(t, o.round_min, o.round_max, 50.0)
	var mean := total / maxi(1, count)
	var spread := 0.0
	for t: float in times:
		spread += (t - mean) * (t - mean)
	m["round_time"] = mean
	m["round_spread"] = sqrt(spread / maxi(1, count)) / mean if mean > 0.0 else 1.0
	m["round_mark"] = 0.0 if count < 6 else 0.6 * (good / count) + 0.4 * band(m["round_spread"], 0, 0.12, 0.18)
	var gap := INF
	for a: int in firsts.size():
		for b: int in range(a + 1, firsts.size()):
			gap = minf(gap, dist(firsts[a], firsts[b]))
	m["first_gap"] = 0.0 if gap == INF else gap
	m["hidden_first"] = firsts.filter(func(p: Dictionary) -> bool: return not sees(cx, cy, p.x, p.y, 1.7, 1.5)).size()
	m["dark_first"] = firsts.filter(func(p: Dictionary) -> bool: return p.get("sombre", false) or bio[at(p.x, p.y)] == Bio.DEEP).size()
	var pairs := 0
	for a: int in cells.size():
		for b: int in range(a + 1, cells.size()):
			var shared := 0
			for c: int in cells[a]:
				shared += int(cells[b].has(c))
			pairs += int(shared >= 3)
	m["pairs"] = pairs


func _measure_village(m: Dictionary[String, float]) -> void:
	var lit := _lit_buildings()
	m["lit"] = float(lit.filter(_is_lit).size()) / lit.size() if not lit.is_empty() else 0.0
	var alone: Array[Dictionary] = homes.filter(func(p: Dictionary) -> bool: return p.groupe == "isolee")
	for key: String in ["moulin", "ferme", "pecheurM", "lisiere"]:
		if places.has(key):
			alone.append(places[key])
	m["dark_homes"] = 1.0 - float(alone.filter(_is_lit).size()) / alone.size() if not alone.is_empty() else 1.0
	m["prison_seen"] = float(places.has("prison") and sees(cx, cy, places["prison"].x, places["prison"].y, 1.7, 2.0))
	var gaps := 0.0
	var away := 0
	var seen := 0
	for a: Dictionary in homes:
		var closest := 99.0
		var watched := sees(cx, cy, a.x, a.y, 1.7, 1.7)
		for b: Dictionary in homes:
			if a.key == b.key:
				continue
			var d := dist(a, b)
			closest = minf(closest, d)
			watched = watched or (d < 14.0 * k_size and sees(a.x, a.y, b.x, b.y, 1.7, 1.7))
		gaps += closest
		away += int(from_c[at(a.x, a.y)] > 13.0 * k_mid)
		seen += int(watched)
	m["home_gap"] = gaps / homes.size() if not homes.is_empty() else 0.0
	m["homes_far"] = away
	m["homes_seen"] = float(seen) / homes.size() if not homes.is_empty() else 0.0
