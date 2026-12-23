class_name MapGenerator
extends MapScore
## Fabrique une carte : `MapGenerator.make(réglages)`. Même graine et mêmes réglages, même carte.


static func make(settings: MapGenSettings) -> MapGenerator:
	var map := MapGenerator.new()
	map._start(settings)
	map._raise()
	map._cut_strata()
	map._trace_crests()
	map._add_structures()
	map._dig_lake()
	map._run_river()
	map._measure()
	map._paint_biomes()
	map._build_village()
	map._place_work()
	map._build_paths()
	map._place_posts()
	map._walk_rounds()
	map._place_lanterns()
	map._rate()
	return map


## Au format JSON de la page web, plus les réglages et la note de chaque critère.
func to_json() -> Dictionary:
	var top := 0.0
	for v: float in hm:
		top = maxf(top, v)
	var codes := {}
	for code: String in Bio:
		codes[code] = Bio[code]
	var around := func(value: Variant) -> Variant: return DetMath.round_up(value * 100.0) / 100.0 if value is float else value
	return {
		"graine": str(o.map_seed), "note": score, "case_m": int(CELL_M), "largeur": w, "hauteur": h,
		"altitude_max_m": DetMath.round_up(top),
		"hauteurs_0_255": Array(hm).map(func(v: float) -> int: return DetMath.round_up(v / top * 255.0)),
		"biomes": Array(bio), "biomes_codes": codes,
		"lieux": places.values().map(func(p: Dictionary) -> Dictionary:
			return {"id": p.key, "nom": p.nom, "x": p.x, "y": p.y, "altitude_m": DetMath.round_up(hm[at(p.x, p.y)] * 10.0) / 10.0}),
		"routes": roads.map(_cells), "sentiers": trails.map(_cells), "riviere": _cells(river),
		"lanternes": lanterns.map(func(l: Dictionary) -> Array: return [l.x, l.y]),
		"structures": structures.map(func(s: Dictionary) -> Dictionary:
			var made := {}
			for key: String in s:
				made[key] = around.call(s[key])
			return made),
		"passages": passages.map(func(p: Dictionary) -> Dictionary:
			return {"type": p.type, "de": _cells(PackedInt32Array([p.a]))[0], "a": _cells(PackedInt32Array([p.b]))[0], "m": DetMath.round_up(p.m)}),
		"rondes": rounds.map(func(r: Dictionary) -> Dictionary:
			return {"metier": r.nom, "options": r.options.map(func(option: Variant) -> Variant:
				return null if option == null else {"etapes": option.stops, "secondes": DetMath.round_up(option.t * CELL_M / o.road_speed)})}),
		"reglages": o.to_js(), "criteres": marks,
	}


func _cells(path: PackedInt32Array) -> Array:
	@warning_ignore("integer_division")
	return Array(path).map(func(c: int) -> Array: return [c % w, c / w])
