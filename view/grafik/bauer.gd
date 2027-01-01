class_name FormBauer
extends RefCounted
## Setzt Low-Poly-Modelle aus einfachen, nach aussen gewoelbten Teilen zusammen.
## Je Eckpunkt: Farbe, UV = Bewegung (Phase, Gewicht), UV2 = Leuchten und Stoff.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()

var color := Color.WHITE       # gilt fuer die naechsten Teile
var glow := 0.0
var stoff := 0.0               # 0 = Metall, 1 = Chitin und Gewebe
var weich := 0.8               # 0 = harte Facetten, 1 = ganz rund
var fein := false              # grosse Modelle: mehr Ringe und Seiten
var phase := 0.0               # Bewegung: Phase und Gewicht am Anfang und Ende eines Teils
var w0 := 0.0
var w1 := 0.0
var xf := Transform3D()        # Lage der naechsten Teile


func set_look(col: Color, leuchten := 0.0) -> FormBauer:
	color = col
	glow = leuchten
	return self


func still() -> void:
	phase = 0.0; w0 = 0.0; w1 = 0.0


## na bis nd: weiche Normalen der Eckpunkte. weich bestimmt, wie stark sie die Flaeche runden.
func _tri(a: Vector3, b: Vector3, d: Vector3, inside: Vector3, na: Vector3, nb: Vector3, nd: Vector3, wa: float, wb: float, wd: float, soft: float) -> void:
	var nn := (b - a).cross(d - a)
	if nn.length_squared() < 1e-12: return
	nn = nn.normalized()
	if nn.dot((a + b + d) / 3.0 - inside) < 0.0:
		nn = -nn
	else:
		# Godot erwartet Vorderseiten im Uhrzeigersinn
		var t := b; b = d; d = t
		t = nb; nb = nd; nd = t
		var tw := wb; wb = wd; wd = tw
	for e: Array in [[a, na, wa], [b, nb, wb], [d, nd, wd]]:
		v.append(xf * (e[0] as Vector3))
		n.append((xf.basis * nn.lerp(e[1], soft)).normalized())
		c.append(color)
		uv.append(Vector2(phase, e[2]))
		uv2.append(Vector2(glow, stoff))


## Rundet eine Linie: zwischen je zwei Punkten kommt ein weiterer auf der Kurve dazu.
static func _curve(p: Array) -> Array:
	var o := []
	for i in p.size():
		o.append(p[i])
		if i + 1 < p.size():
			var a: Variant = p[maxi(i - 1, 0)]; var d: Variant = p[mini(i + 2, p.size() - 1)]
			o.append((p[i] + p[i + 1]) * 0.5625 - (a + d) * 0.0625)
	return o


## Schlauch entlang einer Linie. radii: x = Breite, y = Hoehe je Punkt. 0 = Spitze.
func loft(path: Array, radii: Array, sides := 6, turn := 0.0) -> FormBauer:
	var rr := radii.map(func(r: Variant) -> Vector2: return r if r is Vector2 else Vector2(r, r))
	if fein and path.size() > 2:
		path = _curve(path)
		rr = _curve(rr).map(func(r: Vector2) -> Vector2: return r.max(Vector2.ZERO))
	if sides > 5: sides += 4 if fein else 1
	var last := path.size() - 1
	var p := []            # Punkte je Ring
	var s := []            # weiche Normalen je Ring
	for i in path.size():
		var dir: Vector3 = (path[mini(i + 1, last)] - path[maxi(i - 1, 0)]).normalized()
		var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
		var side := dir.cross(up).normalized()
		up = side.cross(dir).normalized()
		var ring := PackedVector3Array()
		var sm := PackedVector3Array()
		for k in sides:
			var a := TAU * k / sides + turn
			ring.append(path[i] + side * cos(a) * rr[i].x + up * sin(a) * rr[i].y)
			sm.append(Vector3.ZERO)
		p.append(ring)
		s.append(sm)
	for i in last:
		var mid: Vector3 = (path[i] + path[i + 1]) / 2.0
		for k in sides:
			var k2 := (k + 1) % sides
			var f: Vector3 = (p[i + 1][k2] - p[i][k]).cross(p[i + 1][k] - p[i][k2])
			if f.length_squared() < 1e-14: continue
			f = f.normalized()
			if f.dot((p[i][k] + p[i][k2] + p[i + 1][k] + p[i + 1][k2]) / 4.0 - mid) < 0.0: f = -f
			for q: Array in [[i, k], [i, k2], [i + 1, k], [i + 1, k2]]: s[q[0]][q[1]] += f
	# An den Enden leicht zur Kappe hin gerundet
	var d0: Vector3 = (path[0] - path[1]).normalized()
	var d1: Vector3 = (path[last] - path[last - 1]).normalized()
	for k in sides:
		s[0][k] += d0 * 0.9
		s[last][k] += d1 * 0.9
	for i in path.size():
		for k in sides: s[i][k] = s[i][k].normalized()
	for i in last:
		var mid: Vector3 = (path[i] + path[i + 1]) / 2.0
		var wa := lerpf(w0, w1, float(i) / last)
		var wb := lerpf(w0, w1, float(i + 1) / last)
		for k in sides:
			var k2 := (k + 1) % sides
			_tri(p[i][k], p[i][k2], p[i + 1][k2], mid, s[i][k], s[i][k2], s[i + 1][k2], wa, wa, wb, weich)
			_tri(p[i][k], p[i + 1][k2], p[i + 1][k], mid, s[i][k], s[i + 1][k2], s[i + 1][k], wa, wb, wb, weich)
	for e: Array in [[0, w0, (path[0] + path[1]) / 2.0], [last, w1, (path[last] + path[last - 1]) / 2.0]]:
		var g: PackedVector3Array = p[e[0]]
		var h: PackedVector3Array = s[e[0]]
		for k in range(1, sides - 1): _tri(g[0], g[k], g[k + 1], e[2], h[0], h[k], h[k + 1], e[1], e[1], e[1], weich * 0.5)
	return self


## Kasten mit abgerundeten Kanten, oben um den Faktor top verjuengt
func box(mid: Vector3, size: Vector3, top := 1.0) -> FormBauer:
	var h := size / 2.0
	var least := minf(size.x, minf(size.y, size.z))
	var b := minf(least * 0.24, 0.12)
	if least < 0.06: b = 0.0
	var nrm := func(axis: int, sg: Vector3) -> Vector3:
		if axis == 1: return Vector3(0, sg.y, 0)
		var lean := (1.0 - top) * (h.x if axis == 0 else h.z) / size.y
		return (Vector3(sg.x, lean, 0) if axis == 0 else Vector3(0, lean, sg.z)).normalized()
	var p := []            # je Ecke drei Punkte, einer auf jeder angrenzenden Flaeche
	var sg := []
	for i in 8:
		var g := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		sg.append(g)
		var three := []
		for a in 3:
			var q := h - Vector3(b, b, b)
			q[a] = h[a]
			q *= g
			var f := lerpf(1.0, top, q.y / size.y + 0.5)
			three.append(mid + Vector3(q.x * f, q.y, q.z * f))
		p.append(three)
	for a in 3:
		var u := 1 << ((a + 1) % 3)
		var w := 1 << ((a + 2) % 3)
		for e in [0, 1 << a]:
			var o: Vector3 = nrm.call(a, sg[e])
			_tri(p[e][a], p[e | u][a], p[e | u | w][a], mid, o, o, o, w0, w0, w0, 1.0)
			_tri(p[e][a], p[e | u | w][a], p[e | w][a], mid, o, o, o, w0, w0, w0, 1.0)
		if b == 0.0: continue
		# Kanten entlang dieser Achse
		var a1 := (a + 1) % 3
		var a2 := (a + 2) % 3
		for i in 8:
			if i & (1 << a): continue
			var j := i | (1 << a)
			var n1: Vector3 = nrm.call(a1, sg[i])
			var n2: Vector3 = nrm.call(a2, sg[i])
			_tri(p[i][a1], p[i][a2], p[j][a2], mid, n1, n2, n2, w0, w0, w0, 1.0)
			_tri(p[i][a1], p[j][a2], p[j][a1], mid, n1, n2, n1, w0, w0, w0, 1.0)
	if b > 0.0:
		for i in 8: _tri(p[i][0], p[i][1], p[i][2], mid, nrm.call(0, sg[i]), nrm.call(1, sg[i]), nrm.call(2, sg[i]), w0, w0, w0, 1.0)
	return self


## Stachel oder Klaue ueber mehrere Punkte, laeuft spitz zu
func spike(path: Array, r: float, sides := 4) -> FormBauer:
	var radii := []
	for i in path.size(): radii.append(r * (1.0 - float(i) / (path.size() - 1)))
	return loft(path, radii, sides)


## Teil auf beiden Seiten der Laengsachse
func both(build: Callable) -> FormBauer:
	for s: float in [-1.0, 1.0]: build.call(s)
	return self


func triangles() -> int:
	return v.size() / 3


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
