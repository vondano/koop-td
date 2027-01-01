class_name Team
extends Guss
## Oben rechts aus einem Stueck: Spieltempo, Kerne und Gold (mit Arbeitern auch das Einkommen), darunter die Mitspieler.
## Jede Anzeige hat ihren festen Platz und gleich breite Ziffern, damit nichts springt. Ein Klick auf das Gold
## eines Mitspielers schickt ihm etwas.

const HOCH := 54.0
const ZEILE := 59.0
const RAND := 14.0
const GOLD_BREIT := 128.0             # Platz fuer 99.999
const KERN_BREIT := 58.0              # fuer 999
const ZEILE_GOLD := 66.0              # Gold eines Mitspielers

var v: Node                           # view/main.gd
var leute: Array[Dictionary] = []     # je Mitspieler: nr, bild, leben, gold (Knopf) und was dasteht
var tempo: Array[Stufe] = []          # Spieltempo 1- bis 4-fach
var _kopf := {}
var _breit := [0.0, 0.0]              # Kopfzeile und Mitspieler
var _form := []


func setup(ansicht: Node) -> void:
	v = ansicht
	haenge(PRESET_TOP_RIGHT)
	for i in 4:
		var s := Stufe.new(i + 1)
		s.pressed.connect(func() -> void: v.set_speed(i + 1))
		add_child(s)
		tempo.append(s)


func neue_runde() -> void:
	for l in leute: for c: Control in [l.bild, l.leben, l.gold]: c.queue_free()
	leute.clear()
	_breit = [0.0, 0.0]
	_form = []
	if not v.multi(): return
	for i in v.sim.heroes.list.size():
		if i == v.me: continue
		var y := HOCH + leute.size() * ZEILE
		var b := UiTeile.Bildnis.new(i, 46, 15)
		b.zeige(i, v.sim.heroes.list[i].art)
		b.position = Vector2(-50, y + 1)
		var l := UiTeile.Balken.new(7, Netz.COLORS[i])
		l.position = Vector2(-50, y + 49)
		l.size = Vector2(46, 7)
		var g := Button.new()
		g.focus_mode = FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "disabled"]: g.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		g.pressed.connect(func() -> void: v.send({"type": "gold_geben", "an": i, "menge": 500.0 if Input.is_key_pressed(KEY_SHIFT) else 50.0}))
		for c: Control in [b, l, g]: add_child(c)
		leute.append({"nr": i, "bild": b, "leben": l, "gold": g, "zeile": {}})


## So weit reicht die Platte nach unten.
func unten() -> float:
	return HOCH + leute.size() * ZEILE


## Hier steigt auf, was die Arbeiter bringen: links neben der Platte.
func gold_platz() -> Vector2:
	return global_position + Vector2(-maxf(_breit[0], 360.0) - 78, 10)


func aktualisieren(delta: float) -> void:
	var sim: Sim = v.sim
	var a := sim.eco.list[v.me]
	var mit_arbeitern: bool = v.cfg.schalter.arbeiter > 0
	var kopf := {"gold": UiTeile.zahl(a.gold), "kerne": UiTeile.zahl(a.kerne)}
	if mit_arbeitern: kopf.merge({"minute": "+%s pro Minute" % UiTeile.zahl(sim.eco.income(sim, v.me)), "arbeiter": "Arbeiter: %d" % sim.eco.workers(sim, v.me)})
	var gilt: float = v.cfg.spiel.tempo
	kopf.tempo = "" if not v.multi() or is_equal_approx(gilt, sim.speeds[v.me]) else "gilt %s×" % v._num(snappedf(gilt, 0.1))
	var links := _kopf_links()
	for i in 4:
		tempo[i].position = Vector2(links - 142 + i * 34, 10 if kopf.tempo == "" else 4)
		tempo[i].setze(sim.speeds[v.me] == i + 1, "Spieltempo %d×, Tasten + und −" % (i + 1) + (". Es gilt der Durchschnitt aller Spieler" if v.multi() else ""))
	var neu := kopf != _kopf
	_kopf = kopf
	var breit := 0.0
	for l in leute:
		var i: int = l.nr
		var acc := sim.eco.list[i]
		var h := sim.heroes.list[i]
		var asked: float = v.team_rows[i].asked
		v.team_rows[i].asked = maxf(0.0, asked - delta)
		var z := {"name": v._name_of(i), "gold": UiTeile.zahl(acc.gold), "hell": l.gold.is_hovered() and not l.gold.disabled,
			"statt": "nicht da" if acc.away else "braucht Gold!" if asked > 0.0 else ""}
		if mit_arbeitern: z.merge({"minute": "+%s" % UiTeile.zahl(sim.eco.income(sim, i)), "arbeiter": str(sim.eco.workers(sim, i))})
		if z != l.zeile:
			l.zeile = z
			neu = true
		var tot := h.state == Heroes.State.DEAD
		l.bild.setze(h.level, ceili(h.timer) if tot and not acc.away else -1, acc.away, acc.vote and not acc.away and not sim.producing)
		l.bild.tooltip_text = "%s, %s" % [v._name_of(i), v.cfg.helden[h.art].name] + (" ist bereit" if l.bild.bereit else "") + (", %s" % v.cfg.rollen[acc.role].name if acc.role != "" else "")
		l.leben.setze(clampf(h.hp / Heroes.max_hp(sim, h), 0, 1) if h.present() and not acc.away else 0.0)
		l.gold.disabled = acc.away or a.gold < 1
		l.gold.mouse_default_cursor_shape = CURSOR_ARROW if l.gold.disabled else CURSOR_POINTING_HAND
		l.gold.tooltip_text = "50 Gold an %s schicken, mit Umschalt 500" % v._name_of(i)
		breit = maxf(breit, _zeile_breit(l) + 72)
	if not neu: return
	for w: Array in [[0, 152 - _kopf_links()], [1, breit]]:
		# Zahlen wechseln dauernd, die Kante soll dabei nicht zittern.
		if w[1] > _breit[w[0]] or w[1] < _breit[w[0]] - 34: _breit[w[0]] = ceilf(w[1] / 8.0) * 8.0
	_umriss()
	queue_redraw()


## Linke Kante der Zahlen im Kopf. Fest, damit nichts wandert; nur sehr grosse Betraege brauchen mehr.
func _kopf_links() -> float:
	var g := RAND + maxf(GOLD_BREIT, UiTeile.ziffern_breit(_kopf.get("gold", ""), 38)) + 44
	var k := maxf(KERN_BREIT, UiTeile.ziffern_breit(_kopf.get("kerne", ""), 38)) + 40
	var a := 20 + maxf(UiTeile.breite(_kopf.minute, 17), UiTeile.breite(_kopf.arbeiter, 17)) if _kopf.has("arbeiter") else 0.0
	return -(g + k + a) - 12


func _zeile_breit(l: Dictionary) -> float:
	var z: Dictionary = l.zeile
	var werte := UiTeile.breite(z.statt, 16) if z.statt != "" else maxf(ZEILE_GOLD, UiTeile.ziffern_breit(z.gold, 16) + 17)
	if z.statt == "" and z.has("arbeiter"): werte += 10 + UiTeile.breite(z.minute, 16) + 10 + 12 + UiTeile.breite(z.arbeiter, 16)
	return maxf(UiTeile.breite(z.name, 18), werte)


func _umriss() -> void:
	var o: float = _breit[0]
	var m: float = _breit[1]
	# Fast gleich breit: eine gerade Kante statt eines winzigen Absatzes
	if m > 0.0 and absf(o - m) < 24.0:
		o = maxf(o, m)
		m = o
	var neu := [o, m, leute.size()]
	if neu == _form: return
	_form = neu
	var u := unten()
	if leute.is_empty(): form([Vector2(20, -20), Vector2(20, HOCH), Vector2(-o, HOCH), Vector2(-o, -20)], 0, HOCH)
	elif o == m: form([Vector2(20, -20), Vector2(20, u + 2), Vector2(-o, u + 2), Vector2(-o, -20)], 0, u)
	else: form([Vector2(20, -20), Vector2(20, u + 2), Vector2(-m, u + 2), Vector2(-m, HOCH), Vector2(-o, HOCH), Vector2(-o, -20)], 0, u)


func _inhalt() -> void:
	if _kopf.is_empty(): return
	# Zahlen rechtsbuendig in ihrem Platz, die Zeichen davor stehen still.
	UiTeile.ziffern(self, _kopf.gold, Vector2(-RAND, 40), 38, UiTeile.GOLD)
	var x := -RAND - maxf(GOLD_BREIT, UiTeile.ziffern_breit(_kopf.gold, 38)) - 20
	UiTeile.muenze(self, Vector2(x, 27), 15)
	x -= 24
	UiTeile.ziffern(self, _kopf.kerne, Vector2(x, 40), 38, UiTeile.KERN)
	x -= maxf(KERN_BREIT, UiTeile.ziffern_breit(_kopf.kerne, 38)) + 18
	UiTeile.kern(self, Vector2(x, 27), 15)
	x -= 16
	draw_line(Vector2(_kopf_links() + 4, 10), Vector2(_kopf_links() + 4, 44), Color(0, 0, 0, 0.45), 2)
	if _kopf.tempo != "": UiTeile.duenn(self, _kopf.tempo, Vector2(_kopf_links() - 142, 49), 14, UiTeile.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 134)
	if _kopf.has("arbeiter"):
		x -= 6 + maxf(UiTeile.breite(_kopf.minute, 17), UiTeile.breite(_kopf.arbeiter, 17))
		UiTeile.text(self, _kopf.minute, Vector2(x, 25), 17, Color("c9c5ba"))
		UiTeile.text(self, _kopf.arbeiter, Vector2(x, 41), 17, Color("c9c5ba"))
	for n in leute.size(): _zeichne_zeile(leute[n], HOCH + n * ZEILE)


func _zeichne_zeile(l: Dictionary, y: float) -> void:
	var z: Dictionary = l.zeile
	if z.is_empty(): return      # gerade erst neue Runde
	var rechts := -59.0
	UiTeile.text(self, z.name, Vector2(rechts - UiTeile.breite(z.name, 18), y + 21), 18, Netz.COLORS[l.nr])
	y += 42
	if z.statt != "":
		UiTeile.text(self, z.statt, Vector2(rechts - UiTeile.breite(z.statt, 16), y), 16, UiTeile.MATT if z.statt == "nicht da" else UiTeile.GOLD)
		l.gold.size = Vector2.ZERO
		return
	var x := rechts
	if z.has("arbeiter"):
		x -= UiTeile.breite(z.arbeiter, 16)
		UiTeile.text(self, z.arbeiter, Vector2(x, y), 16, UiTeile.MATT)
		x -= 12
		draw_texture_rect(UiTeile.bild("arbeiter_%d.png" % (l.nr % 6)), Rect2(x, y - 15, 9, 18), false)
		x -= 10 + UiTeile.breite(z.minute, 16)
		UiTeile.text(self, z.minute, Vector2(x, y), 16, UiTeile.MATT)
		x -= 10
	var w := maxf(ZEILE_GOLD - 17, UiTeile.ziffern_breit(z.gold, 16))
	UiTeile.ziffern(self, z.gold, Vector2(x, y), 16, UiTeile.GOLD.lightened(0.5) if z.hell else UiTeile.GOLD)
	x -= w
	UiTeile.muenze(self, Vector2(x - 10, y - 6), 6.5)
	l.gold.position = Vector2(x - 20, y - 18)
	l.gold.size = Vector2(w + 24, 24)


## Ein Tempo zur Wahl
class Stufe extends Button:
	var nr := 1
	var an := false

	func _init(n: int) -> void:
		nr = n
		size = Vector2(32, 34)
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func setze(a: bool, tipp: String) -> void:
		if a == an and tipp == tooltip_text: return
		an = a
		tooltip_text = tipp
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var hell := 0.14 if is_hovered() else 0.0
		UiTeile.flaeche(self, r, 6, [[0.0, (Color("8b7434") if an else Color("4a4e50")).lightened(hell)], [1.0, (Color("4a3e1e") if an else Color("2b2e30")).lightened(hell)]])
		UiTeile.rahmen(self, r, 6, 2, UiTeile.GOLD if an else UiTeile.KANTE)
		UiTeile.text(self, "%d×" % nr, Vector2(0, 24), 20, UiTeile.HELL if an else UiTeile.MATT, HORIZONTAL_ALIGNMENT_CENTER, size.x)


## Oben in der Mitte: die Phase des Akts und der Boss, darunter ein paar Sekunden lang die letzte Ansage.
class Mitte extends Guss:
	const BREIT := 440.0
	const ZEILE := 62.0
	var daten: Array[Dictionary] = []   # titel, wert, farbe, text

	var ansage := {}                    # text, farbe, klar (1 = voll zu sehen)

	func setze(d: Array[Dictionary], a := {}) -> void:
		if d == daten and a == ansage: return
		var n := d.size() + (0 if a.is_empty() else 1)
		if n != daten.size() + (0 if ansage.is_empty() else 1):
			var h := d.size() * ZEILE + (0 if a.is_empty() else 40) + 6
			form([Vector2(-BREIT / 2, -20), Vector2(BREIT / 2, -20), Vector2(BREIT / 2, h), Vector2(-BREIT / 2, h)], 0, h)
		daten = d
		ansage = a
		visible = n > 0
		queue_redraw()

	func _inhalt() -> void:
		for i in daten.size():
			var y := i * ZEILE
			UiTeile.text(self, daten[i].titel, Vector2(-BREIT / 2, y + 24), 20, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, BREIT)
			if daten[i].has("wert"): UiTeile.balken(self, Rect2(-BREIT / 2 + 14, y + 31, BREIT - 28, 9), daten[i].wert, daten[i].farbe)
			UiTeile.duenn(self, daten[i].get("text", ""), Vector2(-BREIT / 2, y + (58 if daten[i].has("wert") else 49)), 17, Color("c9c5ba"), HORIZONTAL_ALIGNMENT_CENTER, BREIT)
		if ansage.is_empty(): return
		var gross := 26
		while gross > 16 and UiTeile.breite(ansage.text, gross) > BREIT - 24: gross -= 1
		UiTeile.text(self, ansage.text, Vector2(-BREIT / 2, daten.size() * ZEILE + 21 + gross * 0.36), gross, Color(ansage.farbe, ansage.klar), HORIZONTAL_ALIGNMENT_CENTER, BREIT)
