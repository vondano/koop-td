class_name UiTeile
extends RefCounted
## Bausteine der Oberflaeche: gegossene Platten, Balken, Plaetze im Baumenue, Heldenbilder. Alles gezeichnet, Symbole aus view/ui/symbole.

const GOLD := Color("f0b429")
const BLAU := Color("4cc4ff")
const ROT := Color("ff5545")
const GRUEN := Color("7ddc5a")
const KERN := Color("5fd0ff")
const OFFEN := Color("6fe07a")        # Schloss, das sich jetzt oeffnen laesst
const HELL := Color("ece7dc")
const MATT := Color("b3afa5")
const LOCH := Color("141516")
const KANTE := Color("101112")

static var _bilder := {}
static var _grau := {}
static var _schrift: Array[Font] = []
static var _verlaeufe := {}
static var _rahmen := {}
static var _zellen := {}


static func bild(n: String) -> Texture2D:
	if not _bilder.has(n): _bilder[n] = load("res://view/ui/symbole/" + n)
	return _bilder[n]


## Dasselbe Bild ohne Farbe
static func bild_grau(t: Texture2D) -> Texture2D:
	if not _grau.has(t):
		var b := t.get_image()
		if b.is_compressed(): b.decompress()
		b.clear_mipmaps()
		b.convert(Image.FORMAT_RGBA8)
		b.adjust_bcs(1.0, 1.0, 0.0)
		_grau[t] = ImageTexture.create_from_image(b)
	return _grau[t]


static func schrift(fett := false) -> Font:
	if _schrift.is_empty(): _schrift = [load("res://view/ui/schrift.woff2"), load("res://view/ui/schrift_fett.woff2")]
	return _schrift[1 if fett else 0]


## Tausenderpunkte: 1240 -> 1.240
static func zahl(v: float) -> String:
	var s := str(absi(int(v)))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ".")
		i -= 3
	return ("-" if v <= -1.0 else "") + s


## Kurz genug zum Lesen im Vorbeifliegen: 950, 1,2K, 48K, 3,1M
static func kurz(v: float) -> String:
	v = roundf(v)
	for s: Array in [[1e6, "M"], [1e3, "K"]]:
		if v < s[0] * (0.9995 if s[0] > 1e3 else 1.0): continue
		var n: float = v / s[0]
		return (str(roundi(n)) if n >= 9.95 else str(snappedf(n, 0.1)).trim_suffix(".0").replace(".", ",")) + s[1]
	return str(int(v))


static func text(c: CanvasItem, t: String, at: Vector2, size: int, color := HELL, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, rand := 0) -> void:
	var f := schrift(true)
	if rand > 0: c.draw_string_outline(f, at, t, align, width, size, rand, Color(0, 0, 0, 0.85))
	c.draw_string(f, at, t, align, width, size, color)


## Breite einer Ziffer: alle bekommen so viel Platz wie die breiteste.
static func _zelle(size: int) -> float:
	if not _zellen.has(size):
		var w := 0.0
		for i in 10: w = maxf(w, breite(str(i), size))
		_zellen[size] = w
	return _zellen[size]


static func ziffern_breit(t: String, size: int) -> float:
	var w := 0.0
	for i in t.length(): w += _zelle(size) if t[i].is_valid_int() else breite(t[i], size)
	return w


## Zahl mit gleich breiten Ziffern, rechts endet sie genau bei at
static func ziffern(c: CanvasItem, t: String, at: Vector2, size: int, color := HELL) -> void:
	var x := at.x
	for i in range(t.length() - 1, -1, -1):
		var w := breite(t[i], size)
		var zelle := _zelle(size) if t[i].is_valid_int() else w
		x -= zelle
		c.draw_string(schrift(true), Vector2(x + (zelle - w) / 2.0, at.y), t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func rund(r: Rect2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	radius = minf(radius, minf(r.size.x, r.size.y) / 2.0)
	var mids := [r.end - Vector2.ONE * radius, Vector2(r.position.x + radius, r.end.y - radius), r.position + Vector2.ONE * radius, Vector2(r.end.x - radius, r.position.y + radius)]
	for i in 4:
		for k in 7:
			var v: Vector2 = mids[i] + Vector2.from_angle((i + k / 6.0) * PI / 2) * radius
			# Doppelte Punkte vertraegt das Zeichnen nicht
			if out.is_empty() or (v.distance_squared_to(out[-1]) > 0.01 and v.distance_squared_to(out[0]) > 0.01): out.append(v)
	return out


static func _verlauf(farben: Array) -> Texture2D:
	var key := str(farben)
	if not _verlaeufe.has(key):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array(farben.map(func(e: Array) -> float: return e[0]))
		g.colors = PackedColorArray(farben.map(func(e: Array) -> Color: return e[1]))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 4; t.height = 64
		t.fill_from = Vector2.ZERO; t.fill_to = Vector2(0, 1)
		_verlaeufe[key] = t
	return _verlaeufe[key]


## Runde Flaeche mit Farbverlauf von oben nach unten: [[0.0, Farbe], [1.0, Farbe]]
static func flaeche(c: CanvasItem, r: Rect2, radius: float, farben: Array) -> void:
	bildflaeche(c, r, radius, _verlauf(farben))


static func bildflaeche(c: CanvasItem, r: Rect2, radius: float, t: Texture2D, color := Color.WHITE, teil := Rect2(0, 0, 1, 1)) -> void:
	if r.size.x < 1.0 or r.size.y < 1.0: return
	var p := rund(r, radius)
	var uv := PackedVector2Array()
	for v in p: uv.append(teil.position + (v - r.position) / r.size * teil.size)
	c.draw_colored_polygon(p, color, uv, t)


static func rahmen(c: CanvasItem, r: Rect2, radius: float, breite: int, color: Color, schatten := 0) -> void:
	var key := [radius, breite, color, schatten]
	if not _rahmen.has(key):
		var b := StyleBoxFlat.new()
		b.draw_center = false
		b.border_color = color
		b.set_border_width_all(breite)
		b.set_corner_radius_all(int(radius))
		b.shadow_color = Color(0, 0, 0, 0.45)
		b.shadow_size = schatten
		b.shadow_offset = Vector2(0, schatten / 3.0)
		_rahmen[key] = b
	c.draw_style_box(_rahmen[key], r)


static func platte(c: CanvasItem, r: Rect2, rost := true) -> void:
	rahmen(c, r, 12, 2, KANTE, 9)
	flaeche(c, r.grow(-1), 11, [[0.0, Color("4a4e50")], [0.34, Color("313436")], [1.0, Color("25282a")]])
	if rost:
		var t := bild("rost.png")
		bildflaeche(c, r.grow(-2), 10, t, Color.WHITE, Rect2(0, 0, minf(1.0, r.size.x / t.get_width()), minf(1.0, r.size.y / t.get_height())))
	c.draw_line(r.position + Vector2(11, 3), Vector2(r.end.x - 11, r.position.y + 3), Color("7f8587aa"), 2)
	rahmen(c, r, 12, 2, KANTE)


static func balken(c: CanvasItem, r: Rect2, anteil: float, farbe: Color, leer := KANTE) -> void:
	flaeche(c, r, 5, [[0.0, leer.darkened(0.25)], [1.0, leer]])
	var w := r.size.x * clampf(anteil, 0.0, 1.0)
	if w >= 2.0: flaeche(c, Rect2(r.position, Vector2(w, r.size.y)), 4, [[0.0, farbe.lightened(0.35)], [0.16, farbe], [0.75, farbe], [1.0, farbe.darkened(0.3)]])
	rahmen(c, r.grow(1), 6, 1, Color(0, 0, 0, 0.8))


static func muenze(c: CanvasItem, at: Vector2, r: float, grau := false) -> void:
	c.draw_circle(at, r, Color("4a4a4a") if grau else Color("7a4e08"), true, -1, true)
	c.draw_circle(at, r * 0.86, Color("8a8a88") if grau else Color("e0a020"), true, -1, true)
	c.draw_circle(at - Vector2(r, r) * 0.2, r * 0.5, Color("b8b7b3") if grau else Color("ffd876"), true, -1, true)


## Kern, die Waehrung fuer Upgrades
static func kern(c: CanvasItem, m: Vector2, r: float) -> void:
	for l: Array in [[1.0, KERN.darkened(0.6)], [0.84, KERN.darkened(0.15)], [0.45, KERN.lightened(0.6)]]:
		var p := PackedVector2Array()
		for i in 6: p.append(m + Vector2(0, -r * l[0]).rotated(TAU / 6 * i))
		c.draw_colored_polygon(p, l[1])
		p.append(p[0])
		c.draw_polyline(p, l[1], 1.0, true)


## Vieleck mit runden Ecken, auch nach innen
static func weich(ecken: PackedVector2Array, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in ecken.size():
		var q := ecken[i]
		var a := ecken[i - 1] - q
		var b := ecken[(i + 1) % ecken.size()] - q
		var von := q + a.normalized() * minf(radius, a.length() / 2.0)
		var bis := q + b.normalized() * minf(radius, b.length() / 2.0)
		for k in 7:
			var t := k / 6.0
			var p := von.lerp(q, t).lerp(q.lerp(bis, t), t)
			if out.is_empty() or (p.distance_squared_to(out[-1]) > 0.01 and p.distance_squared_to(out[0]) > 0.01): out.append(p)
	return out


static func breite(t: String, size: int, fett := true) -> float:
	return schrift(fett).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func duenn(c: CanvasItem, t: String, at: Vector2, size: int, color := MATT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string(schrift(), at, t, align, width, size, color)


## Pfeilspitze um m, richtung zeigt, wohin
static func winkel(c: CanvasItem, m: Vector2, richtung: Vector2, r: float, color := HELL) -> void:
	var quer := richtung.orthogonal()
	c.draw_polyline(PackedVector2Array([m + quer * r - richtung * r * 0.45, m + richtung * r * 0.45, m - quer * r - richtung * r * 0.45]), color, 4, true)


## Schloss auf allem, was noch nicht frei ist. Gruen: laesst sich jetzt freischalten. Darauf stehen die Kerne, die es kostet.
static func schloss(c: CanvasItem, m: Vector2, gruen := false, g := 1.0, kerne := 0) -> void:
	var farbe := OFFEN if gruen else HELL
	for rand: float in [2.5, 0.0]:       # erst der dunkle Rand, dann das Schloss
		var f := KANTE if rand > 0.0 else farbe
		var r := Rect2(m + Vector2(-13, -6) * g, Vector2(26, 21) * g).grow(rand)
		c.draw_arc(m + Vector2(0, -7) * g, 8 * g, PI, TAU, 16, f, 4 * g + rand * 2, true)
		flaeche(c, r, 4 * g, [[0.0, f], [1.0, f if rand > 0.0 else f.darkened(0.25)]])
	if kerne > 0:
		var gross := int(21 * g)
		text(c, str(kerne), m + Vector2(-20 * g, 4.5 * g + gross * 0.36), gross, KANTE, HORIZONTAL_ALIGNMENT_CENTER, 40 * g)
		return
	c.draw_circle(m + Vector2(0, 3) * g, 3.2 * g, KANTE, true, -1, true)
	c.draw_line(m + Vector2(0, 3) * g, m + Vector2(0, 9) * g, KANTE, 2.6 * g)


static func kreuz(c: CanvasItem, m: Vector2, r: float, color := ROT) -> void:
	for l: Array in [[Vector2(-1, -0.9), Vector2(1, 0.9)], [Vector2(1, -0.9), Vector2(-1, 0.9)]]:
		c.draw_line(m + l[0] * r, m + l[1] * r, color, r * 0.5, true)
		for e: Vector2 in l: c.draw_circle(m + e * r, r * 0.25, color, true, -1, true)


static func taste(c: CanvasItem, at: Vector2, t: String) -> void:
	var r := Rect2(at, Vector2(21, 21))
	flaeche(c, Rect2(at + Vector2(0, 2), r.size), 5, [[0.0, Color("8d8878")], [1.0, Color("8d8878")]])
	flaeche(c, r, 5, [[0.0, Color("f2ecdd")], [1.0, Color("ddd6c5")]])
	text(c, t, at + Vector2(0, 17), 17, Color("191a1b"), HORIZONTAL_ALIGNMENT_CENTER, 21)


## Behaelter, der seinen Inhalt auf eine Platte setzt
class Platte extends PanelContainer:
	func _init(x := 14.0, y := 9.0) -> void:
		var b := StyleBoxEmpty.new()
		b.content_margin_left = x; b.content_margin_right = x
		b.content_margin_top = y; b.content_margin_bottom = y
		add_theme_stylebox_override("panel", b)

	func _draw() -> void:
		UiTeile.platte(self, Rect2(Vector2.ZERO, size))


class Balken extends Control:
	var anteil := 1.0
	var farbe := UiTeile.ROT
	var inhalt := ""
	var gross := 22

	func _init(hoehe: float, c: Color) -> void:
		farbe = c
		custom_minimum_size.y = hoehe
		mouse_filter = MOUSE_FILTER_IGNORE

	func setze(v: float, t := "") -> void:
		if is_equal_approx(v, anteil) and t == inhalt: return
		anteil = v
		inhalt = t
		queue_redraw()

	func _draw() -> void:
		UiTeile.balken(self, Rect2(Vector2.ZERO, size), anteil, farbe)
		if inhalt != "": UiTeile.text(self, inhalt, Vector2(0, size.y / 2 + gross * 0.36), gross, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, size.x, 5)


## Q, E und R: Kacheln wie im Baumenue, auch anklickbar. Golden, wenn bereit, sonst laeuft die Uhr ab. Ladungen
## stehen unten rechts, solange noch welche da sind, fuellt sich nur der Kreis.
class Faehigkeit extends Button:
	var symbol: Texture2D
	var kuerzel := ""
	var rest := 0.0
	var dauer := 1.0
	var ladungen := -1               # -1 = keine Anzeige
	var aktiv := 0.0                 # wirkt gerade, so viel ist noch uebrig (0 bis 1)
	var gewaehlt := false            # es wird gerade damit gezielt

	func _init(k: String, bild_name: String, tipp: String) -> void:
		kuerzel = k
		symbol = UiTeile.bild(bild_name)
		custom_minimum_size = Vector2(100, 100)
		tooltip_text = tipp
		focus_mode = FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func zeige(bild_name: String) -> void:
		symbol = UiTeile.bild(bild_name)
		queue_redraw()

	func setze(s: float, voll: float, n := -1, wirkt := 0.0) -> void:
		s = maxf(0.0, s)
		if s == rest and n == ladungen and wirkt == aktiv: return
		rest = s
		dauer = maxf(voll, 0.01)
		ladungen = n
		aktiv = wirkt
		queue_redraw()

	func waehle(an: bool) -> void:
		if an == gewaehlt: return
		gewaehlt = an
		queue_redraw()

	func _draw() -> void:
		var m := size / 2
		var r := Rect2(Vector2.ZERO, size)
		var bereit := rest <= 0.0 or ladungen > 0 or aktiv > 0.0
		var oben := Color("8b7434") if bereit else Color("5b5f60")
		if is_hovered() and bereit: oben = oben.lightened(0.15)
		UiTeile.flaeche(self, r, 9, [[0.0, oben], [1.0, Color("38301b") if bereit else Color("2b2e30")]])
		draw_texture_rect(symbol, Rect2(m - Vector2(33, 33), Vector2(66, 66)), false, Color.WHITE if bereit else Color(1, 1, 1, 0.4))
		if not bereit:
			var p := PackedVector2Array([m])
			var weit := clampf(rest / dauer, 0.01, 1.0) * TAU
			for i in 33: p.append(m + Vector2.from_angle(-PI / 2 - weit * i / 32.0) * 43)
			if weit < TAU - 0.05: draw_colored_polygon(p, Color(0, 0, 0, 0.6))
			else: draw_circle(m, 43, Color(0, 0, 0, 0.6), true, -1, true)
			UiTeile.text(self, str(ceili(rest)), Vector2(0, m.y + 15), 42, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, size.x, 6)
		elif aktiv > 0.0: _bogen(m, aktiv, Color("ff5a30"))
		elif rest > 0.0: _bogen(m, 1.0 - rest / dauer, Color("fff0b8"))
		var hell := is_hovered() and bereit
		UiTeile.rahmen(self, r, 9, 3 if gewaehlt or hell else 2, UiTeile.HELL if gewaehlt or hell else UiTeile.GOLD if bereit else UiTeile.KANTE)
		if ladungen >= 0:
			var b := Vector2(size.x - 18, size.y - 18)
			draw_circle(b, 16, UiTeile.KANTE, true, -1, true)
			draw_circle(b, 14, Color("3b3f42"), true, -1, true)
			UiTeile.text(self, str(ladungen), b + Vector2(-15, 8), 23, UiTeile.HELL if ladungen > 0 else UiTeile.ROT, HORIZONTAL_ALIGNMENT_CENTER, 30)
		UiTeile.taste(self, Vector2(5, 4), kuerzel)

	## Kreis, der sich im Uhrzeigersinn fuellt
	func _bogen(m: Vector2, anteil: float, farbe: Color) -> void:
		draw_arc(m, 42, 0, TAU, 48, Color(0, 0, 0, 0.45), 5, true)
		if anteil > 0.01: draw_arc(m, 42, -PI / 2, -PI / 2 + TAU * minf(anteil, 1.0), 48, farbe, 5, true)


## Ein Platz im Baumenue: Bild, darunter Preis oder Name. setze() bekommt, was zu sehen ist:
## bild, text oder preis, farbe, taste, teuer, schloss (noch nicht frei), kerne (Preis auf dem Schloss, ohne schloss
## der der naechsten Stufe), frei (dafuer reichen die Kerne), kreuz,
## zahl (so viele sind gekauft), punkte (Farben der Mitspieler, die das schon haben)
class Platz extends Button:
	signal rechts                    # Rechtsklick
	signal abbestellt                # Klick auf das kleine Kreuz neben den wartenden Einheiten
	const MASS := Vector2(84, 100)
	const WARTET := Color("ffb13b")
	const PLUS := Color("37d267")
	var daten := {}
	var puls := 0.0                  # Platz mit Plus: 0 bis 1, laeuft im Kreis

	func _process(delta: float) -> void:
		if not daten.has("plus") or not is_visible_in_tree(): return
		puls = fmod(puls + delta / 1.1, 1.0)
		queue_redraw()

	## Wo die wartenden Einheiten stehen, leer = keine
	func _wartefeld() -> Rect2:
		return Rect2(4, 47, 30 + UiTeile.breite("+%d" % daten.wartet, 18), 23) if daten.get("wartet", 0) > 0 else Rect2()

	func _gui_input(ev: InputEvent) -> void:
		if not (ev is InputEventMouseButton and ev.pressed): return
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			rechts.emit()
			accept_event()
		elif ev.button_index == MOUSE_BUTTON_LEFT and _wartefeld().has_point(ev.position):
			abbestellt.emit()
			accept_event()

	func _init() -> void:
		size = MASS
		focus_mode = FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func setze(d: Dictionary, an := false) -> void:
		d.an = an
		if d == daten: return
		daten = d
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var an: bool = daten.get("an", false)
		var zu: bool = daten.get("schloss", false)
		var frei: bool = daten.get("frei", false)
		var teuer: bool = daten.get("teuer", false)
		var oben := Color("8b7434") if an else Color("5b5f60")
		if is_hovered(): oben = oben.lightened(0.15)
		UiTeile.flaeche(self, r, 9, [[0.0, oben], [1.0, Color("38301b") if an else Color("2b2e30")]])
		if daten.has("plus"):
			var hell := 0.5 + 0.5 * cos(puls * TAU)
			UiTeile.flaeche(self, r, 9, [[0.0, Color("1f5a33").lerp(Color("2f9a52"), hell)], [1.0, Color("12301d").lerp(Color("1d5a33"), hell)]])
			# Ein Rahmen loest sich im Takt und verblasst nach aussen.
			UiTeile.rahmen(self, r.grow(3.0 + 13.0 * puls), 12, 3, Color(PLUS, 0.85 * (1.0 - puls)))
			var g := 21.0 + 3.0 * hell
			for rand: float in [3.0, 0.0]:
				var f := UiTeile.KANTE if rand > 0.0 else Color.WHITE.lerp(PLUS, 0.25)
				draw_rect(Rect2(Vector2(42 - g, 38 - 6), Vector2(g * 2, 12)).grow(rand), f)
				draw_rect(Rect2(Vector2(42 - 6, 38 - g), Vector2(12, g * 2)).grow(rand), f)
		var b: Texture2D = daten.get("bild")
		if b:
			var s := b.get_size() * minf(62.0 / b.get_height(), 74.0 / b.get_width())
			var ton := Color(0.38, 0.38, 0.4) if zu else Color(0.55, 0.55, 0.57) if teuer else Color.WHITE
			draw_texture_rect(UiTeile.bild_grau(b) if zu or teuer else b, Rect2(Vector2((size.x - s.x) / 2, 9 + (62 - s.y) / 2), s), false, ton)
		if daten.has("kreuz"): UiTeile.kreuz(self, Vector2(42, 45), 18)
		if zu: UiTeile.schloss(self, Vector2(size.x / 2, 43), frei, 1.25, daten.get("kerne", 0))
		UiTeile.flaeche(self, Rect2(2, 73, size.x - 4, 25), 7, [[0.0, Color("141516dd")], [1.0, Color("141516dd")]])
		if daten.has("preis"):
			var t := UiTeile.zahl(daten.preis)
			var x := (size.x - UiTeile.breite(t, 18) - 18) / 2
			UiTeile.muenze(self, Vector2(x + 7, 86), 7, zu)
			UiTeile.text(self, t, Vector2(x + 18, 92), 18, UiTeile.ROT if teuer else Color("a09c93") if zu else UiTeile.GOLD)
		else:
			var gross := 16
			while gross > 11 and UiTeile.breite(daten.get("text", ""), gross) > size.x - 8: gross -= 1
			UiTeile.text(self, daten.get("text", ""), Vector2(0, 92), gross, daten.get("farbe", UiTeile.HELL), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		var hell := is_hovered() and not an
		UiTeile.rahmen(self, r, 9, 3 if an or hell else 2, UiTeile.GOLD if an else UiTeile.HELL if hell else UiTeile.KANTE)
		if daten.get("taste", "") != "": UiTeile.taste(self, Vector2(5, 4), daten.taste)
		if daten.get("kerne", 0) > 0 and not zu: UiTeile.schloss(self, Vector2(size.x - 17, 21), frei, 0.8, daten.kerne)
		if daten.get("zahl", 0) > 0: UiTeile.text(self, "×%d" % daten.zahl, Vector2(0, 69), 21, UiTeile.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 7, 6)
		if daten.get("wartet", 0) > 0:
			var w := _wartefeld()
			UiTeile.flaeche(self, w, 6, [[0.0, Color("141516ee")], [1.0, Color("141516ee")]])
			UiTeile.rahmen(self, w, 6, 1, WARTET)
			UiTeile.text(self, "+%d" % daten.wartet, w.position + Vector2(5, 18), 18, WARTET)
			UiTeile.kreuz(self, w.position + Vector2(w.size.x - 11, 11.5), 5, UiTeile.ROT)
		var punkte: Array = daten.get("punkte", [])
		for i in punkte.size():
			var m := Vector2(size.x / 2 + (i - (punkte.size() - 1) / 2.0) * 13, 10)
			draw_circle(m, 6, UiTeile.KANTE, true, -1, true)
			draw_circle(m, 4.5, punkte[i], true, -1, true)


## Schmaler Knopf zum Ein- und Ausklappen, immer an derselben Stelle
class Griff extends Button:
	var richtung := Vector2.DOWN
	var gruen := false

	func _init(masse: Vector2) -> void:
		size = masse
		focus_mode = FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func setze(r: Vector2, g := false) -> void:
		if r == richtung and g == gruen: return
		richtung = r
		gruen = g
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var hell := 0.12 if is_hovered() else 0.0
		if gruen: UiTeile.rahmen(self, r, 7, 1, UiTeile.GRUEN, 7)
		var farben: Array = [Color("4fb866"), Color("276638")] if gruen else [Color("5b5f60"), Color("3b3f42")]
		UiTeile.flaeche(self, r, 7, [[0.0, farben[0].lightened(0.25 + hell)], [0.05, farben[0].lightened(hell)], [1.0, farben[1].lightened(hell)]])
		UiTeile.rahmen(self, r, 7, 1, UiTeile.KANTE)
		UiTeile.winkel(self, size / 2, richtung, 9)


## Bild eines Helden, das Level steht als Zahl in der Ecke
class Bildnis extends Control:
	var symbol: Texture2D
	var level := 0
	var schrift_hoch := 28
	var flach := false              # eingeklappt: oben und unten gleich viel abgeschnitten
	var sekunden := -1              # tot: so lange noch
	var weg := false                # nicht im Spiel
	var bereit := false             # wartet auf den Beginn der Angriffsphase

	func _init(nummer: int, kante: float, s: int) -> void:
		zeige(nummer)
		size = Vector2(kante, kante)
		schrift_hoch = s
		mouse_filter = MOUSE_FILTER_PASS

	func zeige(nummer: int, art := "soldat") -> void:
		symbol = UiTeile.bild("held_%d.png" % (nummer % 6) if art == "soldat" else "held_%s_%d.png" % [art, nummer % 6])
		queue_redraw()

	func setze(l: int, s: int, fort := false, b := false) -> void:
		if l == level and s == sekunden and fort == weg and b == bereit: return
		level = l
		sekunden = s
		weg = fort
		bereit = b
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var rund := 8.0 if size.x > 100.0 else 6.0
		UiTeile.flaeche(self, r, rund, [[0.0, Color("5d7685")], [1.0, Color("1b2023")]])
		var hoch := size.y / size.x
		UiTeile.bildflaeche(self, r, rund, symbol, Color(0.28, 0.29, 0.31) if sekunden >= 0 or weg else Color.WHITE, Rect2(0, (1.0 - hoch) / 2.0, 1, hoch))
		if bereit:
			UiTeile.flaeche(self, r, rund, [[0.0, Color("2fae5599")], [1.0, Color("2fae5599")]])
			var m := size / 2
			var k := size.x / 46.0
			draw_polyline(PackedVector2Array([m + Vector2(-11, 1) * k, m + Vector2(-3, 9) * k, m + Vector2(12, -8) * k]), UiTeile.KANTE, 9 * k, true)
			draw_polyline(PackedVector2Array([m + Vector2(-11, 1) * k, m + Vector2(-3, 9) * k, m + Vector2(12, -8) * k]), Color.WHITE, 6 * k, true)
		if sekunden >= 0: UiTeile.text(self, str(sekunden), Vector2(0, size.y / 2 + schrift_hoch * 0.7), schrift_hoch * 2 if size.y > 100 else mini(schrift_hoch * 2, 38), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x, 5)
		UiTeile.rahmen(self, r, rund, 2, UiTeile.GRUEN if bereit else UiTeile.KANTE)
		if level > 0:
			var t := str(level)
			var k := Vector2(UiTeile.breite(t, schrift_hoch) + schrift_hoch * 0.6, schrift_hoch * 1.12)
			var at := Vector2(0, size.y - k.y) if flach else Vector2.ZERO
			UiTeile.flaeche(self, Rect2(at, k), rund * 0.8, [[0.0, Color("141516e0")], [1.0, Color("141516e0")]])
			UiTeile.text(self, t, at + Vector2(0, k.y * 0.5 + schrift_hoch * 0.36), schrift_hoch, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, k.x)
