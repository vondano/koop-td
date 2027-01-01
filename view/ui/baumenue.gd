class_name Baumenue
extends Guss
## Baumenue unten rechts. Es zeigt nur, was man hat: Mauer und Geschuetz, dann die gewaehlten
## Turmlinien, dann die Synergie-Tuerme und ganz rechts Abreissen. Neues kommt hinten dazu, nichts springt.
## Ein Klick auf eine Linie klappt ihre Stufen nach oben auf: freie haengen danach an der Maus und bleiben als
## Vorauswahl im Platz stehen, die mit Schloss schaltet ein Klick frei. Auf dem Schloss stehen die Kerne.
## Laesst sich etwas freischalten, kommt ein Platz mit gruenem Plus dazu, auf den ein grosser gruener Rahmen
## zufliegt (Ruf). Er oeffnet ueber dem Baumenue eine Reihe zur Auswahl mit einer Karte zu jedem Eintrag.
## In der Angriffsphase stehen hier Einheiten statt Tuerme: Ein Klick kauft eine, Rechtsklick fuenf. Fehlt Gold,
## warten sie in einer Reihe mit den vorgemerkten Tuermen, das kleine Kreuz bestellt sie ab. Zur
## naechsten Verteidigung ist jede davon ein bezahlter Turm, die goldene Zahl sagt, wie viele noch frei sind.

const HOCH := 115.0
const REIHE := 110.0                  # Hoehe der Auswahlreihe
const WAHL := "wahl"                  # offen: die Auswahlreihe
const MEHR := "mehr"                  # offen: Arbeiter und Bank, nur wenn eingeschaltet
const ABRISS := "abreissen"
const PLUS := "plus"                  # Platz fuer alles, was sich gerade freischalten laesst
const TASTEN := [KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]   # 1 bis 8 die Plaetze, 0 Abreissen
const SCHRITT := Vector2(91, 107)     # von Platz zu Platz
const GRUND_TEXT := {"mauer": "Versperrt den Weg und macht das Maze länger.", "geschuetz": "Schnelle Schüsse auf einzelne Ziele."}
const MEHRERE := 5                    # so viele kauft ein Klick mit Umschalt
const ZU_NACH := 0.35                 # so lange (s) ist die Maus weg, bis die Spalte zugeht
const KARTE_BLEIBT := 0.12           # so lange (s) bleibt die Karte stehen, damit sie auf dem Weg zum Nachbarn nicht flackert
const ZU_NACH_TASTE := 2.0            # dasselbe, wenn die Spalte per Taste aufging

var v: Node                           # view/main.gd
var da: Array[String] = []            # was gerade im Menue steht, von links nach rechts
var plaetze := {}                     # Eintrag aus da -> Platz
var spalte: Array[UiTeile.Platz] = [] # von unten nach oben
var reihe: Array[UiTeile.Platz] = []  # Auswahl ueber dem Menue
var info: Infobox
var karte: Karte
var heben: Heben                      # hebt alle aelteren Tuerme der gewaehlten Linie an
var auswahl: Turmkasten               # ausgewaehlter Turm, sitzt oben auf der Leiste
var offen := ""                       # Turmlinie, WAHL oder MEHR, "" = nichts aufgeklappt
var _gezeigt := ""                    # Eintrag der Auswahl, zu dem die Karte gehoert
var _gezeigt_ms := 0                  # zuletzt lag die Maus darauf (ms)
var _form := []
var _maus_da := false                 # die Maus war seit dem Aufklappen auf dem Baumenue
var _weg_seit := 0                    # seitdem ist sie es nicht mehr (ms)
var ruf: Ruf
var _gerufen: Array[String] = []      # wofuer der Rahmen zuletzt geflogen ist


func setup(ansicht: Node) -> void:
	v = ansicht
	haenge(PRESET_BOTTOM_RIGHT)
	for i in 6:
		var p := UiTeile.Platz.new()
		p.pressed.connect(_waehle.bind(i))
		p.rechts.connect(_viele_stufe.bind(i))
		p.abbestellt.connect(_ab_stufe.bind(i))
		p.hide()
		add_child(p)
		spalte.append(p)
	for i in 6:
		var p := UiTeile.Platz.new()
		p.pressed.connect(_nimm_wahl.bind(i))
		p.hide()
		add_child(p)
		reihe.append(p)
	auswahl = Turmkasten.new()
	auswahl.setup(v)
	auswahl.hide()
	add_child(auswahl)
	info = Infobox.new()
	add_child(info)
	karte = Karte.new()
	add_child(karte)
	heben = Heben.new()
	heben.pressed.connect(hebe)
	heben.hide()
	add_child(heben)
	ruf = Ruf.new()
	add_child(ruf)


func neue_runde() -> void:
	schliesse()
	_gerufen.clear()
	ruf.hide()


## Aus Tuermen wurden Einheiten oder umgekehrt: Nichts davon haengt noch an der Maus.
func neue_phase() -> void:
	schliesse()
	if v.tool_name != ABRISS: v.set_tool("")


# --- Eingabe -----------------------------------------------------------------

func schliesse() -> void:
	offen = ""


func oeffne(k: String) -> void:
	v.select(Vector2i(-1, -1))
	offen = k
	_gezeigt = ""
	_maus_da = false
	_weg_seit = Time.get_ticks_msec()


## Fuehrt zu dem Upgrade dieser Linie: ihre Spalte, die Auswahl oder der Grund, warum es noch nicht geht
func fuehre(linie: String) -> void:
	if v.sim.eco.level(v.me, linie) > 0: oeffne(linie)
	elif v.sim.eco.step_block(v.sim, v.me, linie) == "": oeffne(WAHL)
	else: v.say(_warum(linie), 4)


## Gibt es hier gerade Einheiten statt Tuerme?
func angriff() -> bool:
	return v.sim.attacking()


## Kauft die Einheit zu diesem Turm
func kaufe(teil: String, zahl := 1) -> void:
	for i in MEHRERE if Input.is_key_pressed(KEY_SHIFT) else zahl: v.send({"type": "kaufen", "kind": teil})


## Rechtsklick auf einen Platz: gleich fuenf
func _viele(k: String) -> void:
	if not angriff() or k in [PLUS, MEHR, ABRISS] or v.stages(k).is_empty(): return
	if v.cfg.bauteile[v.line_kind(k)].has("einheit"): kaufe(v.line_kind(k), MEHRERE)


func _viele_stufe(i: int) -> void:
	var alles := _eintraege()
	if i < alles.size() and alles[i].art == "kaufen": kaufe(alles[i].teil, MEHRERE)


## Bestellt ab, was von diesem Platz noch wartet.
func _ab(k: String) -> void:
	for t: String in v.stages(k): if v.sim.eco.ordered(v.me, t) > 0: v.send({"type": "abbestellen", "kind": t})


func _ab_stufe(i: int) -> void:
	var alles := _eintraege()
	if i < alles.size() and alles[i].art == "kaufen": v.send({"type": "abbestellen", "kind": alles[i].teil})


## Klick auf einen Platz
func druecke(k: String) -> void:
	if k != PLUS and angriff() and v.cfg.bauteile.get(v.line_kind(k) if v.cfg.upgrades.has(k) else k, {}).has("einheit") and not v.stages(k).is_empty():
		if v.cfg.upgrades.has(k) and offen != k: oeffne(k)
		kaufe(v.line_kind(k))
	elif offen == k: schliesse()
	elif k == PLUS:
		var auf := offen == WAHL
		var w := neu()
		v.set_tool("")
		# Gibt es nichts auszusuchen, schaltet der Klick gleich frei.
		if w.size() == 1: v.send({"type": "upgrade", "teil": w[0]})
		elif auf: schliesse()
		else: oeffne(WAHL)
	elif k in [WAHL, MEHR]:
		v.set_tool("")
		oeffne(k)
	elif v.cfg.upgrades.has(k):
		oeffne(k)
		# Was schon bezahlt ist, kommt zuerst an die Maus.
		if v.sim.eco.stock(v.me, v.line_kind(k)) == 0:
			for t: String in v.stages(k): if v.sim.eco.stock(v.me, t) > 0: v.line_tools[k] = t
		v.set_tool(v.line_kind(k))
	elif k != ABRISS and v.stages(k).is_empty():
		# Synergie-Turm mit Schloss
		v.set_tool("")
		if _wahl().is_empty(): v.say(_warum(k))
		else: oeffne(WAHL)
	else:
		schliesse()
		v.set_tool(k)


## Zahlentaste. Noch einmal wechselt bei einer Linie zur naechstkleineren freien Stufe.
func taste(nr: int) -> void:
	if nr == 0:
		druecke(ABRISS)
		return
	var k := ""
	for d in da: if _nummer(d) == nr: k = d
	if k in ["", ABRISS, MEHR]: return
	var frei: Array[String] = v.stages(k)
	if frei.size() > 1 and v.tool_name == v.line_kind(k) and not angriff():
		nimm(k, frei[posmod(frei.find(v.tool_name) - 1, frei.size())])
		_weg_seit = Time.get_ticks_msec()
		return
	druecke(k)


## Diese Stufe wird ab jetzt gebaut und bleibt im Platz stehen.
func nimm(linie: String, teil: String) -> void:
	v.line_tools[linie] = teil
	v.set_tool(teil)


## Hebt alle eigenen Tuerme dieser Linie auf die Stufe an der Maus. Was zu teuer ist, wird vorgemerkt.
func hebe() -> void:
	if not heben.visible: return
	v.send({"type": "linie_hoch", "kind": v.tool_name})


## Klick in die Spalte
func _waehle(i: int) -> void:
	var alles := _eintraege()
	if i >= alles.size(): return
	var e: Dictionary = alles[i]
	match e.art:
		"kaufen":
			v.line_tools[offen] = e.teil
			kaufe(e.teil)
		"bauen":
			nimm(offen, e.teil)
			schliesse()
		"stufe":
			if e.block != "": v.say(e.block)
			else: v.send({"type": "upgrade", "teil": offen})
		"arbeiter": v._buy_worker()
		"bank": v._bank()
		"bitte": v.send({"type": "gold_bitte"})


## Klick in die Auswahlreihe
func _nimm_wahl(i: int) -> void:
	var w := neu()
	if i < w.size(): v.send({"type": "upgrade", "teil": w[i]})


## Ein Upgrade ist da. Was gerade dafuer offen war, geht weiter: der neue Turm haengt an der Maus.
func gekauft(was: String, teil: String) -> void:
	v.line_tools.erase(was)           # der Platz springt auf die neue Stufe
	if offen == WAHL: schliesse()
	elif offen != was: return
	if not angriff(): v.set_tool(teil)


# --- Inhalt ------------------------------------------------------------------

## Plaetze von links nach rechts
func _plaetze() -> Array[String]:
	var sim: Sim = v.sim
	var a := sim.eco.list[v.me]
	var linien: Array = a.levels.keys()
	var out: Array[String] = []
	out.assign(v.GRUND + linien + a.synergien)
	# Sobald die Linien feststehen, sieht man schon, wohin es geht. Reichen die Kerne, wird daraus das Plus.
	if not neu().is_empty() and not v.cfg.upgrades.has(neu()[0]): pass
	elif linien.size() >= 2 and a.synergien.is_empty(): out.append(Economy.pair(v.cfg, linien[0], linien[1]))
	elif linien.size() >= Economy.LINIEN and a.synergien.size() == 1: out.append(Economy.pair(v.cfg, linien[0], linien[2]))
	if not neu().is_empty(): out.append(PLUS)
	if not angriff(): out.append(ABRISS)
	for s: String in ["arbeiter", "bank", "gold_anfragen"]: if v.cfg.schalter[s] > 0 and not MEHR in out: out.append(MEHR)
	return out


## Zahlentaste zu diesem Platz
func _nummer(k: String) -> int:
	return da.find(k) + 1


## In dieser Zeit laesst sich etwas freischalten.
func _geoeffnet() -> bool:
	return not v.sim.ended() and v.sim.stage != Sim.Stage.CARDS


## Was sich jetzt neu waehlen laesst: Linien oder Synergie-Tuerme, leer = nichts oder zu wenig Kerne
func _wahl() -> Array[String]:
	var out: Array[String] = []
	var o: Array[String] = v.sim.eco.options(v.sim, v.me)
	if o.is_empty() or not _geoeffnet(): return out
	if v.sim.eco.level(v.me, o[0]) > 0 or v.sim.eco.step_block(v.sim, v.me, o[0]) != "": return out
	return o


## Alles, was sich jetzt freischalten laesst: neue Linien oder Synergie-Tuerme, sonst die naechsten Stufen
func neu() -> Array[String]:
	var out := _wahl()
	if out.is_empty():
		for l: String in v.sim.eco.options(v.sim, v.me): if v.sim.eco.level(v.me, l) > 0 and bereit(l): out.append(l)
	return out


## Warum das noch nicht geht, mit der Zahl der fehlenden Kerne
func _warum(was: String) -> String:
	var why: String = v.sim.eco.step_block(v.sim, v.me, was)
	if why != "Nicht genug Kerne": return why
	return "Dafür fehlen noch %s" % Ansage.kerne(v.sim.eco.cost(v.sim, v.me, was) - v.sim.eco.list[v.me].kerne)


## Kann der Spieler die naechste Stufe dieser Linie jetzt freischalten?
func bereit(k: String) -> bool:
	return _geoeffnet() and v.sim.eco.step_block(v.sim, v.me, k) == ""


## Die offene Spalte von unten nach oben. Je Eintrag: art, platz (fuer Platz.setze), an und info
func _eintraege() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if offen in ["", WAHL]: return out
	var sim: Sim = v.sim
	var me: int = v.me
	var a := sim.eco.list[me]
	if offen != MEHR:
		var hat := sim.eco.level(me, offen)
		for i in Economy.VOLL:
			var st: Dictionary = v.cfg.upgrades[offen].stufen[i]
			var e := _turm(st.schaltet_frei, "Stufe %d" % (i + 1), st.text)
			if i >= hat: _stufe(e, i + 1, hat)
			out.append(e)
		return out
	if v.cfg.schalter.arbeiter > 0: out.append(_arbeiter())
	if v.cfg.schalter.bank > 0:
		var tilgt := a.debt > 0.0
		var summe := ceilf(a.debt) if tilgt else sim.eco.credit_limit(sim, me)
		out.append({"art": "bank", "an": false, "platz": {"preis": summe, "teuer": tilgt and a.gold < 1.0}, "info": {"name": "Schulden tilgen" if tilgt else "Kredit aufnehmen", "art": "Bank",
			"werte": [["Zins", "%d %%" % roundi(v.cfg.wirtschaft.zins * 100)], ["Grenze", UiTeile.kurz(sim.eco.credit_limit(sim, me))], ["Schulden", UiTeile.kurz(a.debt)]],
			"text": "Bis alles bezahlt ist, geht die Hälfte aller Einnahmen an die Bank.", "fuss": ["Tilgen" if tilgt else "Aufnehmen", [["gold", UiTeile.zahl(summe), false]]]}})
	if v.cfg.schalter.gold_anfragen > 0 and v.multi():
		out.append({"art": "bitte", "an": false, "platz": {"text": "Anfragen"}, "info": {"name": "Gold anfragen", "art": "", "werte": [["", ""], ["", ""], ["", ""]], "text": "Deine Mitspieler sehen, dass du Gold brauchst.", "fuss": ["Anfragen", []]}})
	return out


## Gold pro Minute zu kaufen. Zurzeit abgeschaltet ("schalter" in balance.json)
func _arbeiter() -> Dictionary:
	var sim: Sim = v.sim
	var me: int = v.me
	var a := sim.eco.list[me]
	var kosten := sim.eco.worker_price(sim, me)
	var ertrag: float = sim.eco.worker_yield(sim, me) / maxi(1, sim.eco.workers(sim, me)) if sim.eco.workers(sim, me) > 0 else v.cfg.wirtschaft.arbeiter_ertrag * sim.eco.scale() * (1.0 + sim.eco.effect(sim, me, "arbeiter_ertrag"))
	var andere := sim.eco.active() - 1
	var fuer_mich: float = ertrag * (0.5 if andere > 0 else 1.0)
	return {"art": "arbeiter", "an": false, "platz": {"bild": UiTeile.bild("einkommen.svg"), "preis": kosten, "teuer": a.gold < kosten, "taste": "B"},
		"info": {"name": "Arbeiter", "art": "Gold pro Minute", "werte": [["für dich", "+%s" % v._num(snappedf(fuer_mich, 0.1))],
			["je Mitspieler", "+%s" % v._num(snappedf(ertrag * 0.5 / andere, 0.1))] if andere > 0 else ["lohnt sich nach", "%s min" % v._num(snappedf(kosten / maxf(0.1, fuer_mich), 0.1))],
			["hast du", str(sim.eco.workers(sim, me))]],
			"text": "Fördert dauerhaft Gold. Jeder weitere Arbeiter kostet etwas mehr.", "fuss": ["Kaufen", [["gold", UiTeile.zahl(kosten), a.gold < kosten]]]}}


## Ein Turm, der sich bauen laesst
func _turm(k: String, art: String, text: String) -> Dictionary:
	if angriff(): return _einheit(k, art)
	var preis: float = v.sim.eco.due(v.sim, v.me, k)
	var teuer: bool = v.sim.eco.list[v.me].gold < preis
	return {"art": "bauen", "teil": k, "an": v.line_kind(v.group(k)) == k, "platz": {"bild": UiTeile.bild(k + ".png"), "preis": preis, "teuer": teuer, "zahl": v.sim.eco.stock(v.me, k)},
		"info": {"name": v.cfg.bauteile[k].name, "art": art, "werte": werte(k, v.me), "text": text, "fuss": ["Bauen", [["gold", UiTeile.zahl(preis), teuer]]]}}


## Dasselbe in der Angriffsphase: die Einheit, die dieser Turm schickt
func _einheit(k: String, art: String) -> Dictionary:
	var d: Dictionary = v.cfg.bauteile[k]
	if not d.has("einheit"): return {"art": "kaufen", "teil": k, "an": false, "platz": {}, "info": {}}
	var preis: float = v.sim.eco.price(v.sim, v.me, k)
	var teuer: bool = v.sim.eco.list[v.me].gold < preis
	var ty: Dictionary = v.cfg.einheiten[d.einheit]
	var w: Dictionary = v.sim.units.values(v.sim, d.einheit, v.me, k)
	var zahl := int(d.get("einheit_zahl", 1))
	return {"art": "kaufen", "teil": k, "an": v.line_kind(v.group(k)) == k, "platz": {"bild": einheit_bild(k), "preis": preis, "teuer": teuer, "zahl": v.sim.eco.stock(v.me, k), "wartet": v.sim.eco.ordered(v.me, k)},
		"info": {"name": ("%d× " % zahl if zahl > 1 else "") + ty.name, "art": art,
			"werte": [["Leben", UiTeile.kurz(w.hp)], ["Sprengung" if ty.art == "spreng" else "Schaden/s", UiTeile.kurz(w.dps)], ["Reichweite", v._num(snappedf(w.reach, 0.1)) + " m"]],
			"text": (ty.text + ". " if ty.has("text") else "") + "Kommt alle %s s. Zur Verteidigung wird daraus: %s." % [v._num(d.einheit_alle_s), d.name], "fuss": ["Bestellen, rechts: %d" % MEHRERE, [["gold", UiTeile.zahl(preis), teuer]]]}}


func einheit_bild(k: String) -> Texture2D:
	return UiTeile.bild("einheit_%s%s.png" % [v.cfg.bauteile[k].einheit, "_3" if v.cfg.bauteile[k].get("stufe", 0) == 3 else ""])


## Eine Stufe, die noch nicht frei ist
func _stufe(e: Dictionary, nr: int, hat: int) -> void:
	var kosten: int = v.sim.eco.line_cost(v.sim, v.me, offen, nr)
	var dran := nr == hat + 1
	e.art = "stufe"
	e.block = "Erst die Stufe darunter freischalten" if not dran else "" if bereit(offen) else _warum(offen)
	e.an = false
	e.platz.merge({"teuer": false, "schloss": true, "kerne": kosten, "frei": dran and bereit(offen)}, true)
	e.info.fuss = ["Freischalten" if dran else "Erst Stufe darunter", [["kern", str(kosten), v.sim.eco.list[v.me].kerne < kosten]]]


## Die drei wichtigsten Werte eines Bauteils, mit allen Boni dieses Spielers
func werte(k: String, spieler: int) -> Array:
	var d: Dictionary = v.cfg.bauteile[k]
	var n := func(x: float) -> String: return v._num(snappedf(x, 0.1))
	var schaden: String = n.call(v.sim.tower_damage(spieler, k))
	var weit: String = n.call(v.sim.tower_range(spieler, k)) + " m"
	match d.get("art", k):
		"mauer": return [["Einheit alle", n.call(d.einheit_alle_s) + " s"], ["", ""], ["", ""]]
		"andockturm": return [["Schaden", "+%d %%" % roundi(v.cfg.held.andock_schaden * 100)], ["Reichweite", "+%d %%" % roundi(v.cfg.held.andock_reichweite * 100)], ["gilt für", "Held"]]
		"frost": return [["Bremst um", "%d %%" % roundi(d.bremsen * 100)], ["Reichweite", weit], ["friert ein", "%d %%/s" % roundi(d.frost_chance / d.schuss_alle_s * 100)] if d.has("frost_chance") else ["wirkt", "dauernd"]]
		"falle":
			if d.has("bremsen"): return [["Bremst um", "%d %%" % roundi(d.bremsen * 100)], ["Umkreis", n.call(d.flaeche) + " m"], ["friert ein", "%d %%/s" % roundi(d.frost_chance / d.schuss_alle_s * 100)]]
			return [["Schaden/s", schaden], ["Umkreis", n.call(d.flaeche) + " m"], ["Auslösen alle", n.call(d.schuss_alle_s) + " s"]]
		"flamme": return [["Schaden/s", n.call(v.sim.tower_damage(spieler, k) / d.schuss_alle_s)], ["Reichweite", weit], ["trifft", "alle davor"]]
	return [["Schaden", schaden], ["Reichweite", weit], ["Schuss alle", v._num(d.schuss_alle_s) + " s"]]


# --- Jedes Bild --------------------------------------------------------------

## Linke Kante des Platzes i von n
func _x(i: int, n: int) -> float:
	return -6.0 - 84.0 - SCHRITT.x * (n - 1 - i)


func _maus_drauf() -> bool:
	var c := get_viewport().gui_get_hovered_control()
	return c == self or c != null and is_ancestor_of(c)


## Ist ein Turm gewaehlt und die Maus weg vom Baumenue, geht die Spalte von selbst zu.
func _von_selbst_zu() -> void:
	if offen == "" or not v.cfg.bauteile.has(v.tool_name) and not (angriff() and v.cfg.upgrades.has(offen)): return
	if _maus_drauf():
		_maus_da = true
		_weg_seit = Time.get_ticks_msec()
	elif Time.get_ticks_msec() - _weg_seit > (ZU_NACH if _maus_da else ZU_NACH_TASTE) * 1000.0: schliesse()


func aktualisieren(oben_frei: float) -> void:
	_von_selbst_zu()
	_stelle_auf()
	var wahl := neu()
	_rufe(wahl)
	if offen == WAHL and wahl.is_empty() or v.cfg.upgrades.has(offen) and not offen in da: schliesse()
	info.hide()
	karte.hide()
	for i in da.size(): _fuelle(da[i], i)
	var inhalt := _eintraege()
	var x := _x(maxi(0, da.find(offen)), da.size())
	for i in spalte.size():
		var p := spalte[i]
		p.visible = i < inhalt.size()
		if not p.visible: continue
		p.position = Vector2(x, -105 - SCHRITT.y * (i + 1))
		p.setze(inhalt[i].platz, inhalt[i].an)
		if p.is_hovered():
			var y := p.position.y + (100 - Infobox.MASS.y) / 2.0
			var tief := -HOCH - Infobox.MASS.y + 3
			_info(inhalt[i].info, Vector2(x - 14 - Infobox.MASS.x - 6, clampf(y, minf(oben_frei - global_position.y, tief), tief)))
	_heben(inhalt.size(), x)
	if offen != WAHL: wahl.clear()
	_reihe(wahl)
	_umriss(inhalt.size(), x)


## Haengt ein Turm an der Maus, von dessen Linie noch kleinere Stufen stehen, bietet ein Knopf an, alle anzuheben.
func _heben(stufen: int, x: float) -> void:
	heben.hide()
	if angriff() or v.sim.ended() or not v.cfg.bauteile.has(v.tool_name) or info.visible or offen == WAHL: return
	var alte: Array[Vector2i] = v.sim.older(v.tool_name, v.me)
	if alte.is_empty(): return
	var preis := 0.0
	for c in alte: preis += v.sim.swap_cost(c, v.tool_name, v.me)
	var rechts := x - 12.0 if stufen > 0 else -6.0
	var hoch: float = -HOCH - 12.0 - Heben.MASS.y
	# Stehen die Knoepfe der Mitte ueber dem Baumenue, rueckt er darueber.
	if not v.ober.naechstes.unten and not v.ober.naechstes.was.is_empty(): hoch -= Naechstes.MASS.y + 14.0
	heben.position = Vector2(rechts - Heben.MASS.x, hoch)
	heben.setze({"zahl": alte.size(), "name": v.cfg.bauteile[v.tool_name].name, "preis": preis, "teuer": preis > v.sim.eco.list[v.me].gold})
	heben.show()


## Linke Kante des Baumenues, vom rechten Bildrand aus
func links() -> float:
	return _x(0, da.size()) - 10.0


## Gibt es etwas Neues, fliegt ein grosser gruener Rahmen auf den Platz mit dem Plus.
func _rufe(wahl: Array[String]) -> void:
	if wahl.is_empty() or wahl == _gerufen or not plaetze.has(PLUS): return
	_gerufen = wahl.duplicate()
	ruf.los(plaetze[PLUS])


## Plaetze anlegen und wegraeumen, wenn eine Linie dazukommt oder die Runde wechselt
func _stelle_auf() -> void:
	var soll := _plaetze()
	if soll == da: return
	# Das Plus schiebt alles zur Seite. Solange die Maus hier ist, wartet es, sonst klickt man daneben.
	if PLUS in soll and soll.size() == da.size() + 1 and soll.filter(func(k: String) -> bool: return k != PLUS) == da and _maus_drauf(): return
	da = soll
	for k: String in plaetze.keys():
		if k in da: continue
		plaetze[k].queue_free()
		plaetze.erase(k)
	for k in da:
		if plaetze.has(k): continue
		var p := UiTeile.Platz.new()
		p.pressed.connect(druecke.bind(k))
		p.rechts.connect(_viele.bind(k))
		p.abbestellt.connect(_ab.bind(k))
		add_child(p)
		move_child(p, 0)
		plaetze[k] = p


func _fuelle(k: String, i: int) -> void:
	var p: UiTeile.Platz = plaetze[k]
	var a: Economy.Account = v.sim.eco.list[v.me]
	p.position = Vector2(_x(i, da.size()), -105)
	var d := {}
	if k == ABRISS: d = {"kreuz": true, "text": "Abreißen", "taste": "0"}
	elif k == PLUS:
		var w := neu()
		d = {"plus": true, "text": "Neu" if w.is_empty() else "Linie" if _wahl() == w and v.cfg.upgrades.has(w[0]) else "Synergie" if _wahl() == w else "Stufe %d" % (v.sim.eco.level(v.me, w[0]) + 1), "taste": "G"}
		if w.size() == 1 and p.is_hovered() and not auswahl.visible: _karte(w[0])
	elif k == MEHR: d = {"bild": UiTeile.bild("einkommen.svg"), "text": "Mehr"}
	else:
		var teil: String = v.line_kind(k)
		d = {"bild": einheit_bild(teil) if angriff() and v.cfg.bauteile[teil].has("einheit") else UiTeile.bild(teil + ".png"), "taste": str(_nummer(k))}
		var linie: bool = v.cfg.upgrades.has(k)
		if v.stages(k).is_empty():
			d.merge({"schloss": true, "text": "Synergie", "kerne": v.sim.eco.cost(v.sim, v.me, k), "frei": bereit(k)})
			if p.is_hovered() and offen == "" and not auswahl.visible: _karte(k)
		else:
			d.preis = v.sim.eco.due(v.sim, v.me, teil)
			var alle := 0
			var wartet := 0
			for t: String in v.stages(k):
				alle += v.sim.eco.stock(v.me, t)
				wartet += v.sim.eco.ordered(v.me, t)
			d.zahl = alle
			d.wartet = wartet
			d.teuer = a.gold < d.preis
			if linie and v.sim.eco.level(v.me, k) < Economy.VOLL: d.merge({"kerne": v.sim.eco.cost(v.sim, v.me, k), "frei": bereit(k)})
			if p.is_hovered() and offen == "" and not auswahl.visible:
				var art: String = "Von Anfang an" if k in v.GRUND else v.cfg.upgrades[k].name if linie else "Synergie"
				var t: String = GRUND_TEXT[k] if k in v.GRUND else v.cfg.upgrades[k].stufen[v.cfg.bauteile[teil].stufe - 1].text if linie else v.cfg.bauteile[k].text
				_info(_turm(teil, art, t).info, Vector2(clampf(p.position.x + 42 - Infobox.MASS.x / 2, -9999, -Infobox.MASS.x - 6), -HOCH - Infobox.MASS.y - 6))
	p.setze(d, v.tool_name == k or offen == k or k == PLUS and offen == WAHL or v.cfg.bauteile.has(v.tool_name) and v.group(v.tool_name) == k)


func _info(d: Dictionary, wo: Vector2) -> void:
	info.zeige(d)
	info.position = wo
	info.show()


## Auswahl ueber dem Menue. Die Karte darueber steht immer am selben Fleck, aber nur solange die Maus auf einem Eintrag liegt.
func _reihe(wahl: Array[String]) -> void:
	for i in reihe.size():
		var p := reihe[i]
		p.visible = i < wahl.size()
		if not p.visible: continue
		var linie: bool = v.cfg.upgrades.has(wahl[i])
		p.position = Vector2(_x(i, wahl.size()), -HOCH - 105)
		if p.is_hovered():
			_gezeigt = wahl[i]
			_gezeigt_ms = Time.get_ticks_msec()
		var hat: int = v.sim.eco.level(v.me, wahl[i]) if linie else 0
		var teil: String = v.cfg.upgrades[wahl[i]].stufen[hat].schaltet_frei if linie else wahl[i]
		p.setze({"bild": UiTeile.bild(teil + ".png"), "text": v.cfg.bauteile[teil].name if hat > 0 or not linie else v.cfg.upgrades[wahl[i]].name, "schloss": true,
			"kerne": v.sim.eco.cost(v.sim, v.me, wahl[i]), "frei": true, "punkte": _wer_hat(wahl[i])})
	if _gezeigt in wahl and Time.get_ticks_msec() - _gezeigt_ms <= KARTE_BLEIBT * 1000.0: _karte(_gezeigt, HOCH + REIHE)


## Farben der Mitspieler, die diese Turmlinie schon genommen haben
func _wer_hat(linie: String) -> Array:
	var out := []
	if not v.cfg.upgrades.has(linie): return out
	for p: int in v.sim.eco.list.size():
		var a: Economy.Account = v.sim.eco.list[p]
		if p != v.me and not a.away and a.levels.get(linie, 0) > 0: out.append(Netz.COLORS[p])
	return out


func _karte(was: String, hoch := HOCH) -> void:
	var d := {"kerne": v.sim.eco.cost(v.sim, v.me, was), "reicht": v.sim.eco.step_block(v.sim, v.me, was) == "", "bilder": []}
	var einheit: String
	if v.cfg.upgrades.has(was):
		var l: Dictionary = v.cfg.upgrades[was]
		d.merge({"name": l.name, "art": "Turmlinie", "text": l.text, "fuss": "Freischalten" if v.sim.eco.level(v.me, was) == 0 else "Stufe %d freischalten" % (v.sim.eco.level(v.me, was) + 1)})
		for st: Dictionary in l.stufen: d.bilder.append([UiTeile.bild(st.schaltet_frei + ".png"), v.cfg.bauteile[st.schaltet_frei].name, st.text])
		einheit = v.cfg.bauteile[l.stufen[0].schaltet_frei].einheit
	else:
		var k: Dictionary = v.cfg.bauteile[was]
		d.merge({"name": k.name, "art": "Synergie-Turm", "text": k.text + ".", "fuss": "Freischalten" if d.reicht else "Beide Linien auf Stufe 3"})
		for l: String in k.aus: d.bilder.append([UiTeile.bild(v.cfg.upgrades[l].stufen[2].schaltet_frei + ".png"), v.cfg.upgrades[l].name, "Stufe 3" if v.sim.eco.level(v.me, l) >= 3 else "Stufe %d von 3" % v.sim.eco.level(v.me, l)])
		d.bilder.append([UiTeile.bild(was + ".png"), k.name, "%s Gold je Turm" % UiTeile.zahl(v.sim.eco.price(v.sim, v.me, was))])
		if not d.reicht and not v.sim.eco.options(v.sim, v.me).is_empty() and v.sim.eco.options(v.sim, v.me)[0] == was: d.fuss = "Noch nicht genug Kerne"
		einheit = k.einheit
	d.einheit = v.cfg.einheiten[einheit].name
	d.synergie = not v.cfg.upgrades.has(was)
	karte.zeige(d)
	karte.position = Vector2(-Karte.MASS.x - 6, -hoch - Karte.MASS.y - 6)
	karte.show()


func _umriss(stufen: int, x: float) -> void:
	auswahl.position = Vector2(-auswahl.size.x - 14, -HOCH - auswahl.size.y - 4)
	var wahl := reihe.filter(func(p: UiTeile.Platz) -> bool: return p.visible).size()
	var neu := [da.size(), stufen, x, wahl, auswahl.size if auswahl.visible else Vector2.ZERO]
	if neu == _form: return
	_form = neu
	var links := _x(0, da.size()) - 10
	var p := PackedVector2Array([Vector2(links, 20), Vector2(links, -HOCH)])
	var l := 0.0
	var r := 20.0
	var t := 0.0
	if stufen > 0:
		l = x - 8
		r = x + 92
		t = -105 - SCHRITT.y * stufen - 10
	elif wahl > 0:
		l = _x(0, wahl) - 10
		t = -HOCH - REIHE
	elif auswahl.visible:
		l = -auswahl.size.x - 28
		t = -HOCH - auswahl.size.y - 14
	if t < 0.0:
		p.append_array([Vector2(l, -HOCH), Vector2(l, t)])
		if r > -10.0: p.append(Vector2(20, t))
		else: p.append_array([Vector2(r, t), Vector2(r, -HOCH), Vector2(20, -HOCH)])
	else: p.append(Vector2(20, -HOCH))
	p.append(Vector2(20, 20))
	form(p, -HOCH, 0)


func _inhalt() -> void:
	if _form.is_empty() or _form[1] == 0: return
	var oben: float = -105 - SCHRITT.y * _form[1] - 3
	UiTeile.flaeche(self, Rect2(_form[2] - 3, oben, 90, -oben - 2), 11, [[0.0, Color("101112")], [0.03, Color("17191a")], [1.0, Color("1d1f20")]])


## Grosser gruener Rahmen, der sich aus dem ganzen Bild schnell auf einen Platz zusammenzieht
class Ruf extends Control:
	const DAUER := 1.0
	var ziel: Control
	var t := 1.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		top_level = true
		z_index = 5
		hide()

	func los(auf: Control) -> void:
		ziel = auf
		t = 0.0
		show()

	func _process(delta: float) -> void:
		if not visible: return
		t += minf(delta, 0.05) / DAUER
		if t >= 1.0 or not is_instance_valid(ziel): hide()
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(ziel): return
		var gross := get_viewport_rect()
		var von := Rect2(gross.size * Vector2(0.14, 0.12), gross.size * Vector2(0.72, 0.7))
		var nach := Rect2(ziel.global_position, ziel.size)
		# Ein Rahmen vorneweg, drei Schatten hinterher. Erst steht er kurz, dann schnellt er los.
		for i in range(3, -1, -1):
			var s := clampf((t - 0.05 * i - 0.18) / 0.62, 0.0, 1.0)
			s = s * s * (3.0 - 2.0 * s)
			s *= s
			var r := Rect2(von.position.lerp(nach.position, s), von.size.lerp(nach.size, s))
			var a: float = minf(1.0, t / 0.1) * (1.0 - smoothstep(0.86, 1.0, t)) * [1.0, 0.45, 0.25, 0.12][i]
			if i == 0: draw_rect(r, Color(UiTeile.Platz.PLUS, 0.16 * a))
			UiTeile.rahmen(self, r, 14, int(lerpf(12.0, 5.0, s)), Color(UiTeile.Platz.PLUS, a))


## Kasten neben der Spalte, immer gleich gross: Name, drei Werte, ein Satz, darunter was der Klick tut
class Infobox extends Control:
	const MASS := Vector2(300, 190)
	var daten := {}

	func _init() -> void:
		size = MASS
		mouse_filter = MOUSE_FILTER_IGNORE
		hide()

	func zeige(d: Dictionary) -> void:
		if d == daten: return
		daten = d
		queue_redraw()

	func _draw() -> void:
		if daten.is_empty(): return
		var b := size.x - 28
		UiTeile.platte(self, Rect2(Vector2.ZERO, size))
		var art := UiTeile.breite(daten.art, 16, false)
		var gross := 21
		while gross > 15 and UiTeile.breite(daten.name, gross) > b - art - 10: gross -= 1
		UiTeile.text(self, daten.name, Vector2(14, 31), gross)
		UiTeile.duenn(self, daten.art, Vector2(14, 31), 16, UiTeile.MATT, HORIZONTAL_ALIGNMENT_RIGHT, b)
		var w := (b - 12) / 3.0
		for i in 3:
			var r := Rect2(14 + i * (w + 6), 42, w, 46)
			UiTeile.flaeche(self, r, 6, [[0.0, Color("141516bb")], [1.0, Color("141516aa")]])
			UiTeile.text(self, daten.werte[i][1], r.position + Vector2(0, 22), 20, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, w)
			UiTeile.duenn(self, daten.werte[i][0], r.position + Vector2(0, 39), 14, UiTeile.MATT, HORIZONTAL_ALIGNMENT_CENTER, w)
		draw_multiline_string(UiTeile.schrift(), Vector2(14, 111), daten.text, HORIZONTAL_ALIGNMENT_LEFT, b, 17, 2, Color("cfcbc0"))
		draw_line(Vector2(14, 153), Vector2(size.x - 14, 153), Color(1, 1, 1, 0.13), 1)
		UiTeile.text(self, daten.fuss[0], Vector2(14, 176), 18, UiTeile.MATT if daten.fuss[0].begins_with("Erst") else Color("8fe0a2"))
		var x := size.x - 14
		for i in range(daten.fuss[1].size() - 1, -1, -1):
			var f: Array = daten.fuss[1][i]
			x -= UiTeile.breite(f[1], 18)
			UiTeile.text(self, f[1], Vector2(x, 176), 18, UiTeile.ROT if f[2] else UiTeile.GOLD if f[0] == "gold" else UiTeile.KERN)
			x -= 12
			if f[0] == "gold": UiTeile.muenze(self, Vector2(x, 170), 7)
			else: UiTeile.kern(self, Vector2(x, 170), 8)
			x -= 18


## Karte zu einer Turmlinie oder einem Synergie-Turm in der Auswahl, immer gleich gross
class Karte extends Control:
	const MASS := Vector2(400, 326)
	var daten := {}

	func _init() -> void:
		size = MASS
		mouse_filter = MOUSE_FILTER_IGNORE
		hide()

	func zeige(d: Dictionary) -> void:
		if d == daten: return
		daten = d
		queue_redraw()

	func _draw() -> void:
		if daten.is_empty(): return
		var b := size.x - 28
		UiTeile.platte(self, Rect2(Vector2.ZERO, size))
		UiTeile.text(self, daten.name, Vector2(14, 34), 25)
		UiTeile.duenn(self, daten.art, Vector2(14, 34), 17, UiTeile.MATT, HORIZONTAL_ALIGNMENT_RIGHT, b)
		draw_multiline_string(UiTeile.schrift(), Vector2(14, 60), daten.text, HORIZONTAL_ALIGNMENT_LEFT, b, 17, 2, Color("cfcbc0"))
		var w := (b - 16) / 3.0
		for i in 3:
			var r := Rect2(14 + i * (w + 8), 92, w, 158)
			UiTeile.flaeche(self, r, 7, [[0.0, Color("141516bb")], [1.0, Color("141516aa")]])
			var t: Texture2D = daten.bilder[i][0]
			var s := t.get_size() * minf(62.0 / t.get_height(), 80.0 / t.get_width())
			draw_texture_rect(t, Rect2(r.position + Vector2((w - s.x) / 2, 7 + (62 - s.y) / 2), s), false)
			var gross := 16
			while gross > 11 and UiTeile.breite(daten.bilder[i][1], gross) > w - 8: gross -= 1
			UiTeile.text(self, daten.bilder[i][1], r.position + Vector2(0, 88), gross, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, w)
			draw_multiline_string(UiTeile.schrift(), r.position + Vector2(5, 106), daten.bilder[i][2], HORIZONTAL_ALIGNMENT_CENTER, w - 10, 14, 4, UiTeile.MATT)
			if i < 2: UiTeile.text(self, ("+" if i == 0 else "=") if daten.synergie else "›", Vector2(r.end.x - 6, 132), 24, UiTeile.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 20, 4)
		UiTeile.duenn(self, "Schickt im Angriff: %s" % daten.einheit, Vector2(14, 272), 16)
		draw_line(Vector2(14, 284), Vector2(size.x - 14, 284), Color(1, 1, 1, 0.13), 1)
		UiTeile.text(self, daten.fuss, Vector2(14, 311), 20, Color("8fe0a2") if daten.reicht else UiTeile.MATT)
		var n := str(daten.kerne)
		var x := size.x - 14 - UiTeile.breite(n, 22)
		UiTeile.text(self, n, Vector2(x, 312), 22, UiTeile.KERN)
		UiTeile.kern(self, Vector2(x - 15, 304), 10)


## Knopf: alle aelteren Tuerme dieser Linie auf einmal aufwerten
class Heben extends Button:
	const MASS := Vector2(290, 62)
	var daten := {}

	func _init() -> void:
		size = MASS
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tooltip_text = "Hebt alle deine älteren Türme dieser Linie auf diese Stufe. Wofür das Gold nicht reicht, das wird vorgemerkt. Synergie-Türme bleiben, wie sie sind."
		for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func setze(d: Dictionary) -> void:
		if d == daten: return
		daten = d
		queue_redraw()

	func _draw() -> void:
		if daten.is_empty(): return
		var r := Rect2(Vector2.ZERO, size)
		var hell := 0.12 if is_hovered() else 0.0
		UiTeile.rahmen(self, r, 10, 1, UiTeile.KANTE, 7)
		UiTeile.flaeche(self, r, 10, [[0.0, Color("3f9a55").lightened(0.28 + hell)], [0.06, Color("3f9a55").lightened(hell)], [1.0, Color("276638").lightened(hell)]])
		UiTeile.rahmen(self, r, 10, 2, UiTeile.HELL if hell > 0.0 else UiTeile.KANTE)
		UiTeile.taste(self, Vector2(8, 7), "H")
		UiTeile.text(self, "Alle aufwerten" if daten.zahl > 1 else "Turm aufwerten", Vector2(44, 27), 21, Color.WHITE)
		UiTeile.duenn(self, "%d × %s" % [daten.zahl, daten.name], Vector2(14, 50), 17, Color("e6efe8"))
		var t := UiTeile.zahl(ceilf(daten.preis))
		UiTeile.ziffern(self, t, Vector2(size.x - 14, 28), 21, Color("ffcf8a") if daten.teuer else UiTeile.HELL)
		UiTeile.muenze(self, Vector2(size.x - 14 - UiTeile.ziffern_breit(t, 21) - 14, 21), 9)
		if daten.teuer: UiTeile.duenn(self, "Rest vorgemerkt", Vector2(0, 50), 15, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14)
