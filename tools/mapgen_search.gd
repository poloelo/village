extends SceneTree
## Cherche les meilleures graines avec les réglages enregistrés (`carte_reglages.tres`).
## godot --headless --path . --script res://tools/mapgen_search.gd -- --count 300 [--from 1] [--top 15] [--reference]
## --reference : les réglages de docs/mapgen/gen.js.


func _init() -> void:
	var settings := MapGenSettings.web_page() if OS.get_cmdline_user_args().has("--reference") else load("res://carte_reglages.tres") as MapGenSettings
	var count := _number("--count", 300)
	var first := _number("--from", 1)
	var search := MapSearch.new()
	var start := Time.get_ticks_msec()
	search.start(settings, PackedInt32Array(range(first, first + count)))
	while not search.is_done():
		OS.delay_msec(500)
		if Time.get_ticks_msec() - start > 10000 and (Time.get_ticks_msec() - start) % 10000 < 500:
			print("... %d sur %d" % [search.progress(), count])
	var found := search.finish()
	var bad := found.filter(func(row: Dictionary) -> bool: return not row.missing.is_empty() or not row.broken.is_empty()).size()
	print("%d graines en %d s, dont %d où il manque un lieu ou une ronde" % [count, (Time.get_ticks_msec() - start) / 1000.0, bad])
	for row: Dictionary in found.slice(0, _number("--top", 15)):
		var weak: Array = MapScore.TITLES.keys().filter(func(key: String) -> bool: return row.marks[key] < 0.7)
		print("graine %5d   %5.1f   %s" % [row.seed, row.score, "points faibles : " + ", ".join(weak.map(func(key: String) -> String: return MapScore.TITLES[key])) if not weak.is_empty() else ""])
	quit()


func _number(key: String, fallback: int) -> int:
	var args := OS.get_cmdline_user_args()
	return int(args[args.find(key) + 1]) if args.has(key) else fallback
