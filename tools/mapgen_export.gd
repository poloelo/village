extends SceneTree
## Export JSON de cartes générées, au format de la page web.
## godot --headless --path . --script res://tools/mapgen_export.gd -- --seeds 385,169 --out DOSSIER [--reference]
## --reference : les réglages de docs/mapgen/gen.js ; sinon la carte compacte.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[args.find("--out") + 1]
	for text: String in args[args.find("--seeds") + 1].split(","):
		var settings := MapGenSettings.web_page() if args.has("--reference") else MapGenSettings.new()
		settings.map_seed = int(text)
		var start := Time.get_ticks_msec()
		var map := MapGenerator.make(settings)
		print("graine %s : note %.1f, %d ms" % [text, map.score, Time.get_ticks_msec() - start])
		FileAccess.open(folder.path_join("carte_%s.json" % text), FileAccess.WRITE).store_string(JSON.stringify(map.to_json()))
	quit()
