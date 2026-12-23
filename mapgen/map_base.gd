class_name MapBase
extends RefCounted
## Données et outils communs du générateur. Chaque étape étend la précédente :
## MapBase, MapTerrain, MapBiomes, MapPlaces, MapPaths, MapScore, MapGenerator.
## Portage de `docs/mapgen/gen_strates.js` : l'ordre des tirages et des calculs compte, ne pas le changer.

enum Bio { MEADOW, FOREST, DEEP, ROCK, WATER, FIELD, VILLAGE, ALPAGE, MARSH }
enum Water { NONE, LAKE, RIVER, POND }

const CELL_M: float = 5.0
const TREE_M: float = 14.0
const SPEED: Array[float] = [0.8, 0.62, 0.45, 0.0, 0.0, 0.75, 1.0, 0.75, 0.4] ## cases par seconde hors chemin
const DX: Array[int] = [1, -1, 0, 0, 1, 1, -1, -1]
const DY: Array[int] = [0, 0, 1, -1, 1, -1, 1, -1]
const DL: Array[float] = [1.0, 1.0, 1.0, 1.0, SQRT2, SQRT2, SQRT2, SQRT2]
const SQRT2: float = 1.4142135623730951
const TURN: float = PI * 2.0

var o: MapGenSettings
var dice: MapNoise.Dice
var na: MapNoise
var nb: MapNoise
var nc: MapNoise
var nd: MapNoise
var w: int
var h: int
var n: int
var k_far: float ## rapproche les lieux
var k_size: float ## taille des lieux
var k_mid: float ## centre du village
var ux: float ## vers le haut de la montagne
var uy: float
var vx: float
var vy: float
var side: float
var cx: int
var cy: int
var rock_line: float
var m2h: float

var high := PackedFloat32Array() ## hauteur, sans unité
var hm := PackedFloat32Array() ## hauteur en m
var slope := PackedFloat32Array()
var from_c := PackedFloat64Array() ## cases jusqu'à la place
var water := PackedByteArray()
var bio := PackedByteArray()
var wall := PackedByteArray() ## crêtes
var bare := PackedByteArray() ## bord d'à-pic, sans arbre
var road := PackedByteArray() ## 1 route, 2 sentier
var bridge := PackedByteArray()
var river := PackedInt32Array()
var structures: Array[Dictionary] = []
var crests: Array[Dictionary] = []
var places: Dictionary[String, Dictionary] = {}
var ring: Array[Dictionary] = []
var homes: Array[Dictionary] = []

var _heap_k := PackedInt32Array()
var _heap_p := PackedFloat64Array()
var _heap_n: int = 0


func at(x: int, y: int) -> int:
	return y * w + x


func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func rr(a: float, b: float) -> float:
	return a + (b - a) * dice.next()


func rel_of(x: float, y: float) -> float:
	return ((x - cx) * ux + (y - cy) * uy) / (54.0 * k_far)


func lat_of(x: float, y: float) -> float:
	return ((x - cx) * vx + (y - cy) * vy) / (44.0 * k_far)


func far(r: float) -> float:
	return k_far * (o.work_min + (r - 32.0) * (o.work_max - o.work_min) / 26.0)


func is_forest(i: int) -> bool:
	return bio[i] == Bio.FOREST or bio[i] == Bio.DEEP


func is_open(i: int) -> bool:
	return bio[i] == Bio.MEADOW or bio[i] == Bio.ALPAGE


func walk(i: int) -> bool:
	return bio[i] != Bio.WATER and bio[i] != Bio.ROCK


func near(x: int, y: int, r: int, wanted: Callable) -> bool:
	for ny: int in range(maxi(y - r, 0), mini(y + r, h - 1) + 1):
		for nx: int in range(maxi(x - r, 0), mini(x + r, w - 1) + 1):
			if wanted.call(ny * w + nx):
				return true
	return false


static func dist(a: Dictionary, b: Dictionary) -> float:
	return DetMath.hypot(a.x - b.x, a.y - b.y)


static func gap_to(a: Dictionary, x: float, y: float) -> float:
	return DetMath.hypot(a.x - x, a.y - y)


## Tous plus loin que `gap` de cette case.
static func clear_of(list: Array[Dictionary], x: float, y: float, gap: float) -> bool:
	for other: Dictionary in list:
		if not DetMath.hypot(other.x - x, other.y - y) >= gap:
			return false
	return true


static func turn_between(a: float, b: float) -> float:
	var d := fmod(absf(a - b), TURN)
	return TURN - d if d > PI else d


## 1 dans [low, top], puis descend jusqu'à 0 à `soft` de distance.
static func band(x: float, low: float, top: float, soft: float) -> float:
	if x < low:
		return clampf(1.0 - (low - x) / soft, 0.0, 1.0)
	return clampf(1.0 - (x - top) / soft, 0.0, 1.0) if x > top else 1.0


# --- File de priorité, même ordre que gen.js en cas d'égalité ---

func heap_clear() -> void:
	_heap_n = 0


func heap_is_empty() -> bool:
	return _heap_n == 0


func heap_push(key: int, cost: float) -> void:
	_heap_n += 1
	if _heap_n >= _heap_k.size():
		_heap_k.resize(_heap_n * 2 + 64)
		_heap_p.resize(_heap_n * 2 + 64)
	var i := _heap_n
	while i > 1:
		var j := i >> 1
		if _heap_p[j] <= cost:
			break
		_heap_k[i] = _heap_k[j]
		_heap_p[i] = _heap_p[j]
		i = j
	_heap_k[i] = key
	_heap_p[i] = cost


func heap_pop() -> int:
	var top := _heap_k[1]
	var key := _heap_k[_heap_n]
	var cost := _heap_p[_heap_n]
	_heap_n -= 1
	var i := 1
	while true:
		var m := i * 2
		if m > _heap_n:
			break
		if m < _heap_n and _heap_p[m + 1] < _heap_p[m]:
			m += 1
		if _heap_p[m] >= cost:
			break
		_heap_k[i] = _heap_k[m]
		_heap_p[i] = _heap_p[m]
		i = m
	_heap_k[i] = key
	_heap_p[i] = cost
	return top
