class_name DetMath
extends RefCounted
## Fonctions mathématiques écrites en GDScript, d'après fdlibm. Celles du système peuvent différer
## d'un cheveu entre Windows et Linux ; ici, la même graine donne la même carte sur chaque machine.

const PIO2_1: float = 6746518852.0 / 4294967296.0 # fraction exacte : Godot arrondit mal les longs décimaux
const PIO2_1T: float = 6.07710050650619224932e-11
const LN2_HI: float = 6.93147180369123816490e-01
const LN2_LO: float = 1.90821492927058770002e-10


static func _kernel_sin(x: float, y: float) -> float:
	var z := x * x
	var v := z * x
	var r := 8.33333333332248946124e-03 + z * (-1.98412698298579493134e-04 + z * (2.75573137070700676789e-06
		+ z * (-2.50507602534068634195e-08 + z * 1.58969099521155010221e-10)))
	return x - ((z * (0.5 * y - v * r) - y) - v * -1.66666666666666324348e-01)


static func _kernel_cos(x: float, y: float) -> float:
	var z := x * x
	var r := z * (4.16666666666666019037e-02 + z * (-1.38888888888741095749e-03 + z * (2.48015872894767294178e-05
		+ z * (-2.75573143513906633035e-07 + z * (2.08757232129817482790e-09 + z * -1.13596475577881948265e-11)))))
	var hz := 0.5 * z
	var w := 1.0 - hz
	return w + (((1.0 - w) - hz) + (z * r - x * y))


static func _trig(x: float, shift: int) -> float:
	var n := int(floor(x * 6.36619772367581382433e-01 + 0.5))
	var r := x - n * PIO2_1
	var w := n * PIO2_1T
	var y0 := r - w
	var y1 := (r - y0) - w
	match (n + shift) & 3:
		0: return _kernel_sin(y0, y1)
		1: return _kernel_cos(y0, y1)
		2: return -_kernel_sin(y0, y1)
	return -_kernel_cos(y0, y1)


static func sine(x: float) -> float:
	return _trig(x, 0)


static func cosine(x: float) -> float:
	return _trig(x, 1)


static func expo(x: float) -> float:
	if x < -700.0:
		return 0.0
	var k := int(1.44269504088896338700e+00 * x + (0.5 if x >= 0.0 else -0.5)) if absf(x) > 0.34657359 else 0
	var hi := x - k * LN2_HI
	var lo := k * LN2_LO
	var r := hi - lo
	var t := r * r
	var c := r - t * (1.66666666666666019037e-01 + t * (-2.77777777770155933842e-03 + t * (6.61375632143793436117e-05
		+ t * (-1.65339022054652515390e-06 + t * 4.13813679705723846039e-08))))
	if k == 0:
		return 1.0 - ((r * c) / (c - 2.0) - r)
	var y := 1.0 - ((lo - (r * c) / (2.0 - c)) - hi)
	# Puissance de 2 exacte, sans passer par le système.
	var two := 2.0 if k > 0 else 0.5
	for _step: int in absi(k):
		y *= two
	return y


static func logn(x: float) -> float:
	var k := 0
	while x >= 1.41421356237309504880:
		x *= 0.5
		k += 1
	while x < 0.70710678118654752440:
		x *= 2.0
		k -= 1
	var f := x - 1.0
	var s := f / (2.0 + f)
	var z := s * s
	var r := z * (6.666666666666735130e-01 + z * (3.999999999940941908e-01 + z * (2.857142874366239149e-01
		+ z * (2.222219843214978396e-01 + z * (1.818357216161805012e-01 + z * (1.531383769920937332e-01 + z * 1.479819860511658591e-01))))))
	var half := 0.5 * f * f
	return k * LN2_HI - ((half - (s * (half + r) + k * LN2_LO)) - f)


static func power(x: float, y: float) -> float:
	return 0.0 if x <= 0.0 else expo(y * logn(x))


static func arc_tan(x: float) -> float:
	var a := absf(x)
	var hi := 0.0
	var lo := 0.0
	var reduced := true
	if a < 0.4375:
		reduced = false
	elif a < 0.6875:
		hi = 4.63647609000806093515e-01
		lo = 2.26987774529616870924e-17
		a = (2.0 * a - 1.0) / (2.0 + a)
	elif a < 1.1875:
		hi = 7.85398163397448278999e-01
		lo = 3.06161699786838301793e-17
		a = (a - 1.0) / (a + 1.0)
	elif a < 2.4375:
		hi = 9.82793723247329054082e-01
		lo = 1.39033110312309984516e-17
		a = (a - 1.5) / (1.0 + 1.5 * a)
	else:
		hi = 1.57079632679489655800e+00
		lo = 6.12323399573676603587e-17
		a = -1.0 / a
	var z := a * a
	var w := z * z
	var s1 := z * (3.33333333333329318027e-01 + w * (1.42857142725034663711e-01 + w * (9.09088713343650656196e-02
		+ w * (6.66107313738753120669e-02 + w * (4.97687799461593236017e-02 + w * 1.62858201153657823623e-02)))))
	var s2 := w * (-1.99999999998764832476e-01 + w * (-1.11111104054623557880e-01 + w * (-7.69187620504482999495e-02
		+ w * (-5.83357013379057348645e-02 + w * -3.65315727442169155270e-02))))
	var result := a - a * (s1 + s2) if not reduced else hi - ((a * (s1 + s2) - lo) - a)
	return -result if x < 0.0 else result


static func angle(y: float, x: float) -> float:
	const PI_LO := 1.2246467991473531772e-16
	if y == 0.0:
		return PI if x < 0.0 else 0.0
	if x == 0.0:
		return PI * 0.5 if y > 0.0 else -PI * 0.5
	var z := arc_tan(absf(y / x))
	if x > 0.0:
		return z if y > 0.0 else -z
	return PI - (z - PI_LO) if y > 0.0 else (z - PI_LO) - PI


## Comme Math.hypot de V8, au bit près.
static func hypot(a: float, b: float) -> float:
	a = absf(a)
	b = absf(b)
	var top := maxf(a, b)
	if top == 0.0:
		return 0.0
	var n := a / top
	var sum := n * n
	n = b / top
	return sqrt(sum + n * n) * top


## Math.round : une moitié s'arrondit toujours vers le haut.
static func round_up(x: float) -> int:
	var r := ceilf(x)
	return int(r - 1.0 if r - 0.5 > x else r)
