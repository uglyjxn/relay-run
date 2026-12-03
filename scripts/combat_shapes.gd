class_name CombatShapes
extends RefCounted
## Cache the existing bolt and C.D.S. cage primitives as small sprites for the Compatibility renderer.

const TEXELS: float = 8.0
const BOLT_RECT := Rect2(-10, -3, 16, 6)
const CAGE_RECT := Rect2(-7, -8, 17, 14)

var bolts: Array[Texture2D] = []
var cages: Array[Texture2D] = []


func bake() -> void:
	for i: int in 3:
		bolts.append(_bolt(i == 2, i == 1))
	for i: int in 4:
		cages.append(_cage(bool(i & 1), bool(i & 2), true))
	cages.append(_cage(false, false, false))


func _bolt(glow: bool, frost: bool) -> Texture2D:
	var img: Image = _image(BOLT_RECT)
	var outline := Color("1a1424")
	var tip: Color = Color.WHITE if glow else (Color("b1e2fa") if frost else Color("e4e8f0"))
	var fletching: Color = Color("ffd84a") if glow else Color("f08a3c")
	if glow:
		_rect(img, BOLT_RECT, Rect2(-9, -2.2, 14, 4.4), Color(1.0, 0.9, 0.55, 0.35))
	_rect(img, BOLT_RECT, Rect2(-7.5, -1.2, 12, 2.4), outline)
	_rect(img, BOLT_RECT, Rect2(-6.75, -0.45, 9, 0.9), Color("fff1b8") if glow else Color("d9a868"))
	_rect(img, BOLT_RECT, Rect2(1.5, -1.9, 3, 3.8), outline)
	_rect(img, BOLT_RECT, Rect2(2.25, -1.1, 1.5, 2.2), tip)
	_rect(img, BOLT_RECT, Rect2(3.75, -0.45, 0.9, 0.9), tip)
	_rect(img, BOLT_RECT, Rect2(-7.5, -2.1, 2.25, 1.2), fletching)
	_rect(img, BOLT_RECT, Rect2(-7.5, 0.9, 2.25, 1.2), fletching)
	return ImageTexture.create_from_image(img)


func _cage(spikes: bool, net: bool, armed: bool) -> Texture2D:
	var img: Image = _image(CAGE_RECT)
	if armed:
		_rect(img, CAGE_RECT, Rect2(-4.5, -4.0, 9, 7), Color(0.12, 0.08, 0.1))
		_rect(img, CAGE_RECT, Rect2(-3.5, -3.0, 7, 5), Color(0.29, 0.24, 0.32))
		for x: float in [-2.5, -0.5, 1.5]:
			_rect(img, CAGE_RECT, Rect2(x, -3, 1, 5), Color(0.9, 0.86, 0.92))
		_rect(img, CAGE_RECT, Rect2(-3.5, -3, 7, 1), Color(0.78, 0.63, 0.98))
		for x: float in [-3.0, 0.0, 3.0]:
			var height: float = 2.5 if spikes else 1.5
			var color: Color = Color(1.0, 0.5, 0.38) if spikes else Color(0.85, 0.85, 0.9)
			for row: int in int(height * TEXELS):
				var half_width: float = (row + 0.5) / (height * TEXELS)
				_rect(img, CAGE_RECT, Rect2(x - half_width, -4 - height + row / TEXELS, half_width * 2.0, 1.0 / TEXELS), color)
		_rect(img, CAGE_RECT, Rect2(2, 0, 2, 2), Color(1.0, 0.85, 0.3))
		if net:
			_line(img, Vector2(-4, 3), Vector2(4, -4), Color(0.89, 0.79, 0.54, 0.8))
	else:
		_rect(img, CAGE_RECT, Rect2(-6, -1.5, 12, 5), Color(0.12, 0.08, 0.1, 0.75))
		_rect(img, CAGE_RECT, Rect2(-5, -0.5, 10, 3), Color(0.45, 0.42, 0.48))
		for x: int in [-4, -2, 0, 2, 4]:
			_rect(img, CAGE_RECT, Rect2(x, -0.5, 1, 3), Color(0.62, 0.6, 0.66))
		_line(img, Vector2(5, -1), Vector2(8, -4), Color(0.62, 0.6, 0.66))
	return ImageTexture.create_from_image(img)


static func _image(rect: Rect2) -> Image:
	return Image.create(int(rect.size.x * TEXELS), int(rect.size.y * TEXELS), false, Image.FORMAT_RGBA8)


static func _rect(img: Image, bounds: Rect2, rect: Rect2, color: Color) -> void:
	var start := Vector2i(((rect.position - bounds.position) * TEXELS).round())
	var finish := Vector2i(((rect.end - bounds.position) * TEXELS).round())
	img.fill_rect(Rect2i(start, finish - start), color)


static func _line(img: Image, a: Vector2, b: Vector2, color: Color) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			var p: Vector2 = CAGE_RECT.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / TEXELS
			if Geometry2D.get_closest_point_to_segment(p, a, b).distance_squared_to(p) <= 0.25:
				var base: Color = img.get_pixel(x, y)
				img.set_pixel(x, y, base.blend(color))
