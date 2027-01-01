class_name Naechstes
extends Control
## Unten in der Mitte, buendig mit dem Bildrand: was als Naechstes ansteht und sich anklicken laesst. In der
## Verteidigung der Ruf nach einem Mini-Boss und, sobald es geht, der Start der Angriffsphase. Ist zwischen Held
## und Baumenue kein Platz, rueckt der Knopf darueber. Upgrades stehen im Baumenue, dort im Platz mit dem Plus.

const MASS := Vector2(292, 78)
const LUECKE := 12.0
const RAND := 10.0                   # so viel Luft bleibt zu Held und Baumenue

var v: Node                           # view/main.gd
var knoepfe: Array[Knopf] = []
var unten := true                     # sitzt am Bildrand und nicht ueber dem Baumenue
var was: Array[Dictionary] = []       # art, titel, text, taste, farbe (gruen, rot, blau), wert (Balken, -1 = keiner), kerne


func setup(ansicht: Node) -> void:
	v = ansicht
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	size = Vector2.ZERO
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in 2:
		var k := Knopf.new()
		k.pressed.connect(func() -> void: if i < was.size(): druecke(was[i].art))
		k.hide()
		add_child(k)
		knoepfe.append(k)


## So hoch ist unten in der Mitte belegt
func hoch() -> float:
	return Baumenue.HOCH + (10.0 if unten or was.is_empty() else MASS.y + 14.0)


func aktualisieren() -> void:
	was = _was()
	var n := was.size()
	var breit := n * MASS.x + (n - 1) * LUECKE
	# Platz zwischen Held und Baumenue, von der Mitte des Bilds aus gerechnet
	var halb: float = v.ober.size.x / 2.0
	var links: float = Heldblock.BREIT + RAND - halb
	var rechts: float = halb + v.ober.bau.links() - RAND
	unten = rechts - links >= breit
	var x := clampf(-breit / 2.0, links, maxf(links, rechts - breit)) if unten else maxf(-breit / 2.0, links)
	for i in 2:
		knoepfe[i].visible = i < n
		if i >= n: continue
		knoepfe[i].position = Vector2(x + i * (MASS.x + LUECKE), -MASS.y if unten else -Baumenue.HOCH - MASS.y - 10.0)
		was[i].unten = unten
		knoepfe[i].setze(was[i])


func _was() -> Array[Dictionary]:
	var sim: Sim = v.sim
	var eco := sim.eco
	var a := eco.list[v.me]
	var out: Array[Dictionary] = []
	if sim.ended() or sim.stage in [Sim.Stage.CARDS, Sim.Stage.WARN, Sim.Stage.BOSS]: return out
	if sim.stage == Sim.Stage.BUILD:
		var frei := eco.stock_left(v.me)
		if a.vote: out.append(_wartet())
		else: out.append({"art": "bereit", "titel": "Bereit für den Boss", "text": "Noch %s setzen" % ("1 Turm" if frei == 1 else "%d Türme" % frei) if frei > 0 else "Klicken, dann greift er an", "taste": "U", "farbe": "gruen"})
		return out
	if not sim.defending(): return out
	if sim.waiting:
		if a.vote: out.append(_wartet())
		else: out.append({"art": "bereit", "titel": "Bereit", "text": "Klicken, dann geht es los", "taste": "U", "farbe": "gruen"})
		return out
	if a.vote: out.append(_wartet())
	elif eco.phase_free(sim, v.me): out.append({"art": "bereit", "titel": "Angriffsphase starten", "text": "Klicken, wenn du bereit bist", "taste": "U", "farbe": "gruen"})
	# Bleibt auch stehen, wenn die Angriffsphase schon bereit ist. G gehoert dem Plus im Baumenue, solange es da ist.
	if sim.minis.call_block(sim, v.me) == "":
		out.append({"art": "mini", "titel": "Mini-Boss rufen", "text": "%d %% Leben" % roundi(sim.minis.call_power(sim) * 100), "taste": "G" if v.ober.bau.neu().is_empty() else "", "farbe": "rot", "kerne": 1, "plus": true})
	return out


func _wartet() -> Dictionary:
	var eco: Economy = v.sim.eco
	var ja := 0
	for a in eco.list: if not a.away and a.vote: ja += 1
	return {"art": "zurueck", "titel": "Warten auf Mitspieler", "text": "%d von %d bereit · Klick nimmt zurück" % [ja, eco.active()], "taste": "U", "farbe": "matt", "wert": ja / float(maxi(1, eco.active()))}


## Taste zu einem Knopf, der gerade zu sehen ist
func taste(t: String) -> bool:
	for w in was: if w.taste == t:
		druecke(w.art)
		return true
	return false


func druecke(art: String) -> void:
	match art:
		"bereit": v.send({"type": "einheiten_upgrade", "an": true})
		"zurueck": v.send({"type": "einheiten_upgrade", "an": false})
		"mini": v.send({"type": "mini_rufen"})


class Knopf extends Button:
	const FARBEN := {"gruen": [Color("3f9a55"), Color("276638")], "blau": [Color("2f7fa8"), Color("1c4a66")], "rot": [Color("8a4030"), Color("4a241d")], "matt": [Color("34513c"), Color("233529")]}
	var daten := {}

	func _init() -> void:
		size = MASS
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func setze(d: Dictionary) -> void:
		if d == daten: return
		daten = d
		tooltip_text = "Jeder gerufene Mini-Boss hat mehr Leben als der letzte und bringt jedem Spieler 1 Kern. Es dürfen mehrere zugleich leben." if d.art == "mini" else ""
		queue_redraw()

	func _draw() -> void:
		if daten.is_empty(): return
		# Am Bildrand laeuft die Platte nach unten hinaus, so bleibt dort kein Spalt.
		var r := Rect2(Vector2.ZERO, size + Vector2(0, 14 if daten.get("unten", false) else 0))
		var hell := 0.1 if is_hovered() else 0.0
		var f: Array = FARBEN[daten.farbe]
		if daten.farbe in ["gruen", "blau"]: UiTeile.rahmen(self, r, 10, 1, UiTeile.GRUEN if daten.farbe == "gruen" else UiTeile.KERN, 7)
		else: UiTeile.rahmen(self, r, 10, 1, UiTeile.KANTE, 7)
		UiTeile.flaeche(self, r, 10, [[0.0, f[0].lightened(0.28 + hell)], [0.05, f[0].lightened(hell)], [1.0, f[1].lightened(hell)]])
		UiTeile.rahmen(self, r, 10, 2, UiTeile.HELL if hell > 0.0 else UiTeile.KANTE)
		var gross := 24
		while gross > 15 and UiTeile.breite(daten.titel, gross) > size.x - 62: gross -= 1
		UiTeile.text(self, daten.titel, Vector2(0, 34), gross, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if daten.has("wert"): UiTeile.balken(self, Rect2(20, 42, size.x - 40, 8), daten.wert, Color("4fb866"))
		var y := 60.0 if not daten.has("wert") else 68.0
		var w := UiTeile.breite(daten.text, 18, false)
		var kerne: int = daten.get("kerne", 0)
		var t := ("+%d" if daten.get("plus", false) else "%d") % kerne
		var ganz := w + (16.0 + UiTeile.breite(t, 20) + 22.0 if kerne > 0 else 0.0)
		var x := (size.x - ganz) / 2.0
		UiTeile.duenn(self, daten.text, Vector2(x, y), 18, Color("e6efe8"))
		if kerne > 0:
			UiTeile.text(self, t, Vector2(x + w + 16, y + 1), 20, UiTeile.KERN)
			UiTeile.kern(self, Vector2(x + ganz - 9, y - 6), 9)
		if daten.taste != "": UiTeile.taste(self, Vector2(8, 7), daten.taste)
