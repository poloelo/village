extends SceneTree
## Fabrique les objets de décoration dans `decor/objets/`, avec objets_maker.gd.
## godot --headless --path . --script res://tools/village/objets.gd
## Attention : écrase ces scènes.

const Maker := preload("res://tools/village/objets_maker.gd")
const Plants := preload("res://tools/flore/sous_bois.gd")


func _init() -> void:
	var m := Maker.new()
	for made: StaticBody3D in [m.bench(), m.table(), m.wattle(), m.rails(), m.signpost("Panneau1", 3), m.signpost("Panneau2", 2), m.board(), m.bunting(), m.lights(),
			m.laundry(), m.garden("Potager", 0), m.garden("Courges", 1), m.pumpkins(), m.sacks(), m.crates(), m.wheelbarrow(), m.planter("Bac1", 2), m.planter("Bac2", 1), m.planter("Bac3", 3),
			m.pots(), m.trough(), m.tools(), m.campfire(), m.boat(), m.rods(), m.cross(), m.cairn(), m.candles(), m.cobbles(), m.chopping()]:
		Plants.save(made, "res://decor/objets/")
	quit()
