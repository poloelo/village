class_name MapNoise
extends RefCounted
## Hasard mulberry32 et bruit de Perlin de `docs/mapgen/gen.js`, à l'identique.


class Dice extends RefCounted:
	var state: int

	func _init(from: int) -> void:
		state = from & 0xFFFFFFFF

	func next() -> float:
		state = (state + 0x6D2B79F5) & 0xFFFFFFFF
		var t := ((state ^ (state >> 15)) * (1 | state)) & 0xFFFFFFFF
		t = ((t + (((t ^ (t >> 7)) * (61 | t)) & 0xFFFFFFFF)) ^ t) & 0xFFFFFFFF
		return (t ^ (t >> 14)) / 4294967296.0

	func between(a: float, b: float) -> float:
		return a + (b - a) * next()


var _perm: PackedInt32Array
var _gx: PackedFloat32Array
var _gy: PackedFloat32Array


func _init(dice: Dice) -> void:
	var p := PackedInt32Array(range(256))
	for i: int in range(255, 0, -1):
		var j := int(dice.next() * (i + 1))
		var t := p[i]
		p[i] = p[j]
		p[j] = t
	_perm = p + p
	_gx.resize(256)
	_gy.resize(256)
	for i: int in 256:
		var a := dice.next() * PI * 2.0
		_gx[i] = DetMath.cosine(a)
		_gy[i] = DetMath.sine(a)


func at(x: float, y: float) -> float:
	var fx := floorf(x)
	var fy := floorf(y)
	var xf := x - fx
	var yf := y - fy
	var ix := int(fx) & 255
	var iy := int(fy) & 255
	var low := _perm[iy]
	var high := _perm[iy + 1]
	var k := _perm[ix + low]
	var n00 := _gx[k] * xf + _gy[k] * yf
	k = _perm[ix + 1 + low]
	var n10 := _gx[k] * (xf - 1.0) + _gy[k] * yf
	k = _perm[ix + high]
	var n01 := _gx[k] * xf + _gy[k] * (yf - 1.0)
	k = _perm[ix + 1 + high]
	var n11 := _gx[k] * (xf - 1.0) + _gy[k] * (yf - 1.0)
	var u := xf * xf * xf * (xf * (xf * 6.0 - 15.0) + 10.0)
	var a := n00 + (n10 - n00) * u
	var b := n01 + (n11 - n01) * u
	return (a + (b - a) * (yf * yf * yf * (yf * (yf * 6.0 - 15.0) + 10.0))) * 1.41


func fbm(x: float, y: float, octaves: int) -> float:
	var sum := 0.0
	var size := 1.0
	var scale := 1.0
	var total := 0.0
	for _octave: int in octaves:
		sum += size * at(x * scale, y * scale)
		total += size
		size *= 0.5
		scale *= 2.03
	return sum / total
