class_name Uhr
extends Guss
## Oben links: die Spielzeit und die Leaks (Gegner, die durchs Maze gekommen sind), darunter ausklappbar der Schaden aller Spieler. Es zaehlt, was Held,
## Tuerme und Einheiten eines Spielers den Gegnern wirklich an Leben nehmen (sim.harm).

const BREIT := 124.0
const HOCH := 78.0
const GRIFF := 24.0
const FENSTER := 5.0                  # DPS = Mittel ueber so viele Sekunden
const TAKT := 0.5                     # so oft wird gemessen

var v: Node                           # view/main.gd
var griff: UiTeile.Griff
var offen := false
var zeit := ""
var leaks := 0
var dps := PackedFloat64Array()
var gesamt := PackedFloat64Array()
var _proben: Array[Array] = []        # [Zeit, Schaden je Spieler]


func setup(ansicht: Node) -> void:
	v = ansicht
	haenge(PRESET_TOP_LEFT)
	griff = UiTeile.Griff.new(Vector2(BREIT - 10, GRIFF))
	griff.pressed.connect(func() -> void: klappe(not offen))
	add_child(griff)
	klappe(false)


func neue_runde() -> void:
	_proben.clear()
	dps.resize(v.sim.harm.size())
	dps.fill(0.0)
	gesamt = v.sim.harm.duplicate()
	klappe(offen)


func klappe(auf: bool) -> void:
	offen = auf
	griff.setze(Vector2.UP if offen else Vector2.DOWN)
	griff.tooltip_text = "Schaden ausblenden" if offen else "Schaden aller Spieler zeigen"
	_umriss()


func _spalten() -> Array[float]:
	var n := 60.0
	for i in gesamt.size(): n = maxf(n, UiTeile.breite(v._name_of(i) + ":", 18))
	return [n, 76.0, 84.0]


func _umriss() -> void:
	var b := BREIT
	var h := HOCH + GRIFF + 2
	if offen:
		var s := _spalten()
		b = s[0] + s[1] + s[2] + 30
		h = HOCH + 40 + gesamt.size() * 25 + GRIFF + 6
		form([Vector2(-20, -20), Vector2(BREIT, -20), Vector2(BREIT, HOCH), Vector2(b, HOCH), Vector2(b, h), Vector2(-20, h)], 0, h)
	else: form([Vector2(-20, -20), Vector2(b, -20), Vector2(b, h), Vector2(-20, h)], 0, h)
	griff.position = Vector2(4, h - GRIFF - 5)
	griff.size.x = b - 10


func aktualisieren() -> void:
	var t: String = v._clock(v.sim.clock())
	var neu: bool = t != zeit or leaks != v.sim.leaks
	zeit = t
	leaks = v.sim.leaks
	if _messe() and offen:
		neu = true
		_umriss()                       # Namen koennen sich geaendert haben
	if neu: queue_redraw()


func _messe() -> bool:
	var jetzt: float = v.sim.time
	if not _proben.is_empty():
		if jetzt < _proben[-1][0] or v.sim.harm.size() != _proben[-1][1].size(): _proben.clear()
		elif jetzt < _proben[-1][0] + TAKT: return false
	gesamt = v.sim.harm.duplicate()
	dps.resize(gesamt.size())
	_proben.append([jetzt, gesamt])
	while _proben.size() > 2 and _proben[0][0] < jetzt - FENSTER - 0.01: _proben.pop_front()
	var spanne: float = jetzt - _proben[0][0]
	for i in dps.size(): dps[i] = (gesamt[i] - _proben[0][1][i]) / spanne if spanne > 0.0 else 0.0
	return true


func _inhalt() -> void:
	UiTeile.text(self, zeit, Vector2(0, 41), 40, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, BREIT - 4)
	UiTeile.text(self, "Leaks %s" % UiTeile.zahl(leaks), Vector2(0, 67), 19, UiTeile.MATT if leaks == 0 else Color("ff8a7a"), HORIZONTAL_ALIGNMENT_CENTER, BREIT - 4)
	if not offen: return
	var s := _spalten()
	var x := 14.0
	var y := HOCH + 24
	UiTeile.duenn(self, "DPS", Vector2(x + s[0], y), 15, UiTeile.MATT, HORIZONTAL_ALIGNMENT_RIGHT, s[1])
	UiTeile.duenn(self, "Gesamt", Vector2(x + s[0] + s[1], y), 15, UiTeile.MATT, HORIZONTAL_ALIGNMENT_RIGHT, s[2])
	for i in gesamt.size():
		y += 25
		UiTeile.text(self, v._name_of(i) + ":", Vector2(x, y), 18, Netz.COLORS[i % Netz.COLORS.size()])
		UiTeile.text(self, UiTeile.zahl(dps[i]) if dps[i] < 1e5 else UiTeile.kurz(dps[i]), Vector2(x + s[0], y), 18, UiTeile.HELL, HORIZONTAL_ALIGNMENT_RIGHT, s[1])
		UiTeile.text(self, UiTeile.zahl(gesamt[i]) if gesamt[i] < 1e4 else UiTeile.kurz(gesamt[i]), Vector2(x + s[0] + s[1], y), 18, Color("c9c5ba"), HORIZONTAL_ALIGNMENT_RIGHT, s[2])
