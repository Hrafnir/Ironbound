extends RefCounted
## Four watercolor sheets share one world coordinate system. Only their
## margins stretch. Roads, towns and the original valley keep their scale.
const Geo = preload("res://geography.gd")
const SHEETS := [
	preload("res://art/pinemoor.png"), preload("res://art/frostmarch.png"),
	preload("res://art/westroad.png"), preload("res://art/realm.png"),
]
const DIRECTIONS := [Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1), Vector2(1,1)]
const BAND := 110.0
const MARGIN := 3.0 * BAND
const PANEL := Geo.SIZE * 0.5


# Crossfade east to west, then north to south using normal source-over
# blending. The southwest alpha compensates for the final southeast layer
# so that all four maps have equal weights where the axes meet.
static func _opacity(side: int, x: float, y: float) -> float:
	match side:
		0: return 1.0
		1: return x
		2: return 1.0 if y >= 1.0 else y * (1.0 - x) / (1.0 - x*y)
		_: return x*y


static func _axis(lo: float, hi: float, direction: float, length: float) -> Array[Vector3]:
	var cuts := [lo]
	for mark in [-MARGIN,-BAND,-BAND*0.5,0.0,BAND*0.5,BAND,MARGIN]:
		if mark > lo and mark < hi:
			cuts.append(mark)
	cuts.append(hi)
	var line: Array[Vector3] = []
	for pos in cuts:
		# Vector components hold the world position, texture coordinate
		# and eastward (or southward) weight of this row or column.
		var inside: float = direction * pos
		if inside < MARGIN:
			inside = (inside+BAND)*0.75
		var uv := clampf(inside / length, 0.0, 1.0)
		line.append(Vector3(pos, uv if direction > 0 else 1.0-uv, smoothstep(-BAND, BAND, pos)))
	return line


func paint(host: CanvasItem, rect: Rect2, shape: Rect2) -> void:
	var scale := rect.size / shape.size
	if not Rect2(Geo.ORIGIN, Geo.SIZE).encloses(shape):
		# The overview is a few pixels wider than the painted world.
		host.draw_rect(rect, Color("1b211d"))
	for side in DIRECTIONS.size():
		var sign_at: Vector2 = DIRECTIONS[side]
		var corner := Vector2(-BAND if sign_at.x > 0 else Geo.ORIGIN.x, -BAND if sign_at.y > 0 else Geo.ORIGIN.y)
		var clip := Rect2(corner, PANEL + Vector2.ONE * BAND).intersection(shape)
		if not clip.has_area():
			continue
		var xs := _axis(clip.position.x, clip.end.x, sign_at.x, PANEL.x)
		var ys := _axis(clip.position.y, clip.end.y, sign_at.y, PANEL.y)
		for i in range(1, xs.size()):
			for j in range(1, ys.size()):
				var x0 := xs[i-1]
				var x1 := xs[i]
				var y0 := ys[j-1]
				var y1 := ys[j]
				var a := rect.position + (Vector2(x0.x,y0.x)-shape.position)*scale
				var b := rect.position + (Vector2(x1.x,y1.x)-shape.position)*scale
				if b.x <= a.x or b.y <= a.y:
					continue
				var xy := PackedVector2Array([a, Vector2(b.x,a.y), b, Vector2(a.x,b.y)])
				var uv := PackedVector2Array([Vector2(x0.y,y0.y), Vector2(x1.y,y0.y), Vector2(x1.y,y1.y), Vector2(x0.y,y1.y)])
				var tint := PackedColorArray([
					Color(1,1,1,_opacity(side,x0.z,y0.z)), Color(1,1,1,_opacity(side,x1.z,y0.z)),
					Color(1,1,1,_opacity(side,x1.z,y1.z)), Color(1,1,1,_opacity(side,x0.z,y1.z))])
				host.draw_polygon(xy, tint, uv, SHEETS[side])
