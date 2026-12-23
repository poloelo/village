extends RefCounted
## Plan du village, en mètres. Le nord est vers -z. Partagé par textures.gd et build.gd.

const EDGE: float = 42.0 ## rayon jouable, fermé par un mur invisible
const FOREST: float = 78.0 ## la forêt se voit jusque-là
const GROUND: float = 160.0 ## côté du sol peint
const PIXELS: int = 1280

## nom, position, angle, largeur, profondeur, porte nord, porte sud, cheminée, mur, toit (0 ou 1)
const HOUSES: Array[Array] = [
	["Maison1", Vector3(-13, 0, -10), 38.0, 6.6, 5.2, -1.2, 1.2, true, 0, 0],
	["Auberge", Vector3(1, 0, -16), 0.0, 9.0, 6.0, -2.4, 0.6, true, 1, 0],
	["Maison2", Vector3(14, 0, -9), -42.0, 6.2, 5.0, 1.1, -1.1, false, 0, 1],
	["Maison3", Vector3(17.5, 0, 4), 92.0, 6.8, 5.2, -1.3, 1.0, true, 1, 0],
	["Maison4", Vector3(12, 0, 16), 24.0, 6.4, 5.0, 1.2, -0.8, false, 0, 0],
	["Maison5", Vector3(-12, 0, 13), -32.0, 6.8, 5.4, -1.0, 1.4, true, 1, 1],
	["Maison6", Vector3(-19, 0, 1.5), 86.0, 6.0, 4.8, 1.0, -1.0, false, 0, 0],
	["Maison7", Vector3(-25, 0, -13), 14.0, 6.2, 5.0, -1.1, 1.1, true, 1, 0],
	["Maison8", Vector3(27, 0, -6), 70.0, 6.4, 5.0, 1.2, -1.2, true, 0, 0],
	["Maison9", Vector3(26, 0, 14), -58.0, 6.0, 5.0, -1.0, 1.0, false, 1, 1],
]
const CHAPEL := [Vector3(16, 0, -26), -14.0]

## points, largeur
const PATHS: Array[Array] = [
	[[Vector2(-4, -42), Vector2(-6, -32), Vector2(-7, -22), Vector2(-5, -11), Vector2(0, -3)], 2.6],
	[[Vector2(0, 0), Vector2(0, 10), Vector2(1, 20), Vector2(-2, 31), Vector2(3, 42)], 2.8],
	[[Vector2(-42, -4), Vector2(-31, -6), Vector2(-23, -6), Vector2(-14, -3), Vector2(0, 0)], 2.4],
	[[Vector2(0, 0), Vector2(10, -1.5), Vector2(21, -1), Vector2(31, 3), Vector2(42, 1)], 2.4],
	[[Vector2(5, -7), Vector2(9, -15), Vector2(14, -20)], 1.7],
	[[Vector2(5, 5), Vector2(14, 10), Vector2(20, 13)], 1.6],
	[[Vector2(-4, 5), Vector2(-9, 9)], 1.6],
	[[Vector2(-23, -6), Vector2(-24, -9.5)], 1.4],
]
const SQUARE: float = 7.6
## rectangles : milieu, demi-taille
const WHEAT: Array[Array] = [[Vector2(-26, 19), Vector2(5.5, 6.5)]]
const GARDEN := [Vector2(20, 25), Vector2(4.5, 3.5)]


static func to_path(at: Vector2) -> float:
	var best := at.length() - SQUARE
	for path: Array in PATHS:
		for k: int in (path[0] as Array).size() - 1:
			best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, path[0][k], path[0][k + 1])) - path[1] * 0.5)
	return best


## Distance au bâtiment le plus proche.
static func to_house(at: Vector2) -> float:
	var best := INF
	for row: Array in HOUSES + [["", CHAPEL[0], CHAPEL[1], 11.5, 10.0]]:
		var local: Vector3 = Basis(Vector3.UP, deg_to_rad(row[2])).inverse() * (Vector3(at.x, 0, at.y) - row[1])
		best = minf(best, Vector2(maxf(absf(local.x) - row[3] * 0.5, 0), maxf(absf(local.z) - row[4] * 0.5, 0)).length())
	return best


static func to_field(at: Vector2) -> float:
	var best := INF
	for field: Array in WHEAT + [GARDEN]:
		var far: Vector2 = (at - field[0]).abs() - field[1]
		best = minf(best, Vector2(maxf(far.x, 0), maxf(far.y, 0)).length() if maxf(far.x, far.y) > 0 else maxf(far.x, far.y))
	return best


static func height(at: Vector2) -> float:
	var up := smoothstep(EDGE + 1.0, FOREST, at.length())
	return up * (5.0 + 2.2 * sin(at.x * 0.09 + 1.0) * cos(at.y * 0.08))
