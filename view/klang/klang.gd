class_name Klang
extends Node
## Aller Ton des Spiels. Liest nur aus der Simulation und aendert nie etwas an ihr.
## Bei Hunderten Einheiten bekommt nicht jeder Schuss einen Ton: Was in einem Bild gleich
## klingt, wird zu einem Ton an der naechsten Stelle zusammengefasst, danach hat dieser Ton
## eine kurze Sperre. Die Menge selbst hoert man als Dauerton (Gefecht, Schwarm).

const ORDNER := "res://view/klang/toene/"
const STIMMEN := 36             # so viele Toene klingen hoechstens zugleich
const LEISER := -9.0            # so weit weicht der Kampf etwas Grossem (dB)
const BUSSE := [["Effekte", "Master"], ["Kampf", "Effekte"], ["Bedienung", "Effekte"], ["Umgebung", "Master"]]

## Ton -> [Fassungen, Lautstaerke dB, Sperre s, zugleich, Vorrang, ueberall hoerbar 0..1]
const TOENE := {
	"mg": [6, -11.0, 0.045, 8, 1, 0.0],
	"einheit_mg": [6, -19.0, 0.11, 3, 0, 0.0],
	"held_mg": [4, -7.0, 0.07, 5, 3, 0.0],
	"haubitze": [3, -6.0, 0.22, 4, 3, 0.0],
	"einschlag": [3, -6.0, 0.16, 5, 2, 0.0],
	"knall": [3, -12.0, 0.13, 4, 1, 0.0],
	"explosion": [2, -5.0, 0.2, 4, 4, 0.25],
	"atom": [1, -1.0, 0.8, 2, 6, 0.5],
	"rail_laden": [1, -15.0, 0.3, 2, 1, 0.0],
	"rail": [2, -6.0, 0.14, 4, 3, 0.0],
	"einheit_rail": [2, -17.0, 0.2, 3, 0, 0.0],
	"blitz": [2, -4.0, 0.25, 3, 4, 0.1],
	"kette": [3, -17.0, 0.12, 3, 0, 0.0],
	"frost": [2, -15.0, 0.6, 2, 1, 0.0],
	"brand": [2, -9.0, 0.18, 4, 2, 0.0],
	"sog": [1, -6.0, 1.0, 2, 4, 0.0],
	"alien_tod": [6, -13.0, 0.07, 7, 1, 0.0],
	"alien_schrei": [4, -15.0, 0.9, 2, 1, 0.0],
	"gross_tod": [1, -6.0, 0.3, 2, 4, 0.1],
	"saeure": [3, -11.0, 0.12, 4, 1, 0.0],
	"boss_bruell": [1, 0.0, 2.0, 1, 9, 0.9],
	"boss_ausholen": [1, -4.0, 0.5, 1, 8, 0.35],
	"boss_schlag": [1, -1.0, 0.5, 1, 9, 0.35],
	"boss_tod": [1, 0.0, 2.0, 1, 9, 0.9],
	"mini_bruell": [2, -5.0, 1.0, 2, 6, 0.45],
	"strom_aus": [1, -7.0, 0.5, 2, 5, 0.15],
	"schild": [1, -9.0, 0.5, 2, 4, 0.0],
	"gift": [1, -8.0, 0.5, 2, 4, 0.0],
	"erde": [1, -9.0, 0.4, 2, 3, 0.0],
	"ausbruch": [1, -3.0, 0.5, 2, 6, 0.2],
	"wurf": [1, -10.0, 0.1, 2, 4, 0.0],
	"klinge": [3, -9.0, 0.08, 4, 3, 0.0],
	"snipe": [2, -3.0, 0.15, 3, 5, 0.1],
	"praezise": [2, -8.0, 0.08, 4, 3, 0.0],
	"atom_ziel": [1, -6.0, 1.0, 2, 7, 0.6],
	"staerken": [1, -7.0, 0.3, 2, 5, 0.0],
	"schwaechen": [1, -7.0, 0.3, 2, 5, 0.0],
	"schrot": [3, -5.0, 0.1, 4, 4, 0.0],
	"welle": [1, -4.0, 0.2, 2, 5, 0.1],
	"feuerkugel": [2, -10.0, 0.08, 4, 3, 0.0],
	"meteor": [2, -6.0, 0.12, 5, 4, 0.1],
	"puls": [3, -11.0, 0.08, 4, 2, 0.0],
	"berserker": [1, -5.0, 0.5, 2, 6, 0.0],
	"held_tot": [1, -3.0, 0.5, 2, 7, 0.3],
	"teleport": [1, -6.0, 0.4, 2, 5, 0.0],
	"bauen": [3, -7.0, 0.09, 3, 5, 0.3],
	"abreissen": [1, -8.0, 0.12, 2, 5, 0.3],
}

## Toene ohne Ort, immer gleich laut: Ton -> [Fassungen, Lautstaerke dB, Sperre s]
const MELDUNGEN := {
	"klick": [2, -12.0, 0.04], "klick_leise": [1, -14.0, 0.04], "geht_nicht": [1, -12.0, 0.25], "vormerken": [1, -14.0, 0.1],
	"upgrade": [1, -7.0, 0.3], "bereit": [1, -7.0, 0.3], "level": [1, -9.0, 0.5], "wieder_da": [1, -9.0, 0.5],
	"alarm": [1, -7.0, 3.0], "gut": [1, -7.0, 0.5], "schlecht": [1, -7.0, 0.5], "sieg": [1, -4.0, 2.0], "niederlage": [1, -4.0, 2.0],
}

## Dauertoene, die mit der Menge lauter werden: Ton -> Lautstaerke dB bei voller Menge
const DAUER := {"gefecht": -12.0, "schwarm": -14.0, "flamme": -14.0, "laser": -17.0, "mg": -11.5}

## Bis so viele Schuesse je Sekunde hoert man jeden Turm fuer sich, ab MG_VIELE ist es nur noch ein Rauschen.
const MG_EINZELN := 9.0
const MG_VIELE := 55.0

const VERKLINGT := 0.88         # je Takt, also nach 0,4 s auf ein Drittel

class Stimme extends RefCounted:
	var p: AudioStreamPlayer2D
	var ton := ""
	var rang := 0
	var seit := 0.0

class Dauerton extends RefCounted:
	var p: AudioStreamPlayer2D
	var laut := 0.0             # jetzt, 0 bis 1
	var soll := 0.0             # Menge, ab 1 ist es voll
	var ort := 0.0              # links -1, rechts 1

var rechts := Vector2.RIGHT     # was im Bild rechts ist, dreht sich mit der Kamera
var focus := Vector2.ZERO       # Mitte des Bilds und Abstand der Kamera
var zoom := 48.0
var zeit := 0.0
var gespielt := {}              # Ton -> wie oft, fuer die Tests
var stimmen: Array[Stimme] = []
var dauer := {}
var _toene := {}                # Ton -> Fassungen
var _letzte := {}               # Ton -> zuletzt gespielte Fassung
var _frei_ab := {}
var _wunsch := {}               # Ton -> [groesste Naehe, Summe, Ort, Zusatz dB]
var _meldungen: Array[AudioStreamPlayer] = []
var _gebiete: Array[AudioStreamPlayer] = []
var _ruhe := 0.0                # so lange weicht der Kampf noch
var _leiser := 0.0
var _filter: AudioEffectLowPassFilter
var _rng := RandomNumberGenerator.new()     # eigener Zufall, die Simulation merkt nichts davon


func _init() -> void:
	name = "Klang"
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	_busse()
	for t: String in TOENE: _lade(t, {"praezise": "snipe"}.get(t, t.trim_prefix("einheit_")), TOENE[t][0], "%s_%d", TOENE[t][0] == 1)
	for t: String in MELDUNGEN: _lade(t, t, MELDUNGEN[t][0], "%s_%d", MELDUNGEN[t][0] == 1)
	for i in STIMMEN:
		var s := Stimme.new()
		s.p = _am_ort("Kampf")
		stimmen.append(s)
	for t: String in DAUER:
		var d := Dauerton.new()
		d.p = _am_ort("Kampf")
		d.p.stream = _endlos(t + "_dauer")
		dauer[t] = d
	for i in 6: _meldungen.append(_ueberall("Bedienung"))
	for i in 3:
		var u := _ueberall("Umgebung")
		u.stream = _endlos("umgebung_%d" % (i + 1))
		u.volume_db = -60.0
		_gebiete.append(u)
	get_tree().node_added.connect(_neuer_knoten)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_neuer_knoten)
	for l: Array in [_meldungen, _gebiete]: for p: AudioStreamPlayer in l: p.stop()
	for s in stimmen: s.p.stop()
	for t: String in dauer: dauer[t].p.stop()


## Einmal je Programm, die Busse ueberleben die Ansicht
func _busse() -> void:
	for b: Array in BUSSE:
		if AudioServer.get_bus_index(b[0]) >= 0: continue
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, b[0])
		AudioServer.set_bus_send(i, b[1])
		if b[0] == "Kampf":
			AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
			# In einer langen Runde droehnt zu viel Bass, und die Schuesse sollen darueber stehen.
			var q := AudioEffectEQ6.new()
			for v: Array in [[0, -5.0], [1, -3.0], [3, 1.5], [4, 4.0]]: q.set_band_gain_db(v[0], v[1])
			AudioServer.add_bus_effect(i, q)
			var k := AudioEffectCompressor.new()
			k.threshold = -14.0
			k.ratio = 3.0
			k.gain = 5.0
			k.attack_us = 4000.0
			k.release_ms = 160.0
			AudioServer.add_bus_effect(i, k)
	if AudioServer.get_bus_effect_count(0) == 0:
		var l := AudioEffectHardLimiter.new()
		l.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, l)
	_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Kampf"), 0)


func _lade(ton: String, datei: String, n: int, muster: String, einzeln: bool) -> void:
	var l: Array[AudioStream] = []
	for i in n:
		var f := ORDNER + muster % [datei, i + 1] + ".wav"
		l.append(load(ORDNER + datei + ".wav" if einzeln and not ResourceLoader.exists(f) else f))
	_toene[ton] = l


func _endlos(datei: String) -> AudioStream:
	var s: AudioStreamOggVorbis = load(ORDNER + datei + ".ogg")
	s.loop = true
	return s


func _am_ort(bus: String) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.bus = bus
	p.attenuation = 0.0          # die Entfernung rechnet _naehe() aus, hier zaehlt nur links und rechts
	p.max_distance = 1e6
	p.panning_strength = 0.8
	add_child(p)
	return p


func _ueberall(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


## Jeder Knopf klickt, egal welches Fenster ihn baut.
func _neuer_knoten(n: Node) -> void:
	if n is BaseButton: n.pressed.connect(melde.bind("klick"))


# --- Lautstaerke -------------------------------------------------------------

## 0 bis 1, das Ohr hoert in dB: die Mitte des Reglers klingt etwa halb so laut.
static func regler_db(v: float) -> float:
	return -80.0 if v <= 0.005 else 33.0 * (sqrt(v) - 1.0) * 1.1


func stelle(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index("Master" if bus == "Gesamt" else bus)
	AudioServer.set_bus_volume_db(i, regler_db(v))


func stumm(an: bool) -> void:
	AudioServer.set_bus_mute(0, an)


# --- Einzelne Toene ----------------------------------------------------------

## Wie laut etwas an dieser Stelle ankommt. Im Bild fast voll, dahinter schnell leiser.
func _naehe(at: Vector2) -> float:
	var weit := at.distance_to(focus) / (zoom * 0.75 + 6.0)
	return clampf(1.0 - (weit - 1.5) / 2.0, 0.0, 1.0) / (1.0 + 1.5 * weit * weit)


## Weit herausgezoomt ist alles leiser.
func _hoehe() -> float:
	return clampf(pow(30.0 / zoom, 0.5), 0.4, 1.15)


## Merkt einen Ton fuer dieses Bild vor.
func hoer(ton: String, at: Vector2, db := 0.0) -> void:
	var g := maxf(_naehe(at), TOENE[ton][5])
	if g < 0.02: return
	var w: Array = _wunsch.get(ton, [])
	if w.is_empty(): _wunsch[ton] = [g, g, at, db]
	else:
		w[1] += g
		if g > w[0]:
			w[0] = g
			w[2] = at
			w[3] = db


func _spiele_wuensche() -> void:
	for ton: String in _wunsch:
		if _frei_ab.get(ton, 0.0) > zeit: continue
		var w: Array = _wunsch[ton]
		var k: Array = TOENE[ton]
		var s := _freie_stimme(ton, k[3], k[4])
		if s == null: continue
		_frei_ab[ton] = zeit + k[2] * _rng.randf_range(0.85, 1.2)
		# Viele zugleich klingen etwas lauter als einer, aber nie mehr als 5 dB.
		var mehr := minf(5.0, 3.0 * log(w[1] / w[0]) / log(4.0))
		s.ton = ton
		s.rang = k[4]
		s.seit = zeit
		s.p.stream = _fassung(ton)
		s.p.volume_db = k[1] + w[3] + mehr + linear_to_db(w[0] * _hoehe())
		s.p.pitch_scale = _rng.randf_range(0.94, 1.06)
		s.p.position = _bildort((w[2] - focus).dot(rechts) / (zoom * 0.9))
		s.p.play()
		gespielt[ton] = gespielt.get(ton, 0) + 1
	_wunsch.clear()


func _bildort(seite: float) -> Vector2:
	var gross := get_viewport().get_visible_rect().size
	return Vector2(gross.x * (0.5 + 0.5 * clampf(seite, -1.0, 1.0)), gross.y / 2.0)


## Nie zweimal dieselbe Fassung hintereinander
func _fassung(ton: String) -> AudioStream:
	var l: Array = _toene[ton]
	var i := 0
	if l.size() > 1: i = (_letzte.get(ton, 0) + _rng.randi_range(1, l.size() - 1)) % l.size()
	_letzte[ton] = i
	return l[i]


## Ein freier Platz. Sind alle belegt, weicht der unwichtigste und aelteste Ton.
func _freie_stimme(ton: String, zugleich: int, rang: int) -> Stimme:
	var frei: Stimme = null
	var opfer: Stimme = null
	var gleiche := 0
	for s in stimmen:
		if not s.p.playing:
			frei = s
			continue
		if s.ton == ton: gleiche += 1
		if s.rang < rang and (opfer == null or s.rang < opfer.rang or s.rang == opfer.rang and s.seit < opfer.seit): opfer = s
	if gleiche >= zugleich: return null
	return frei if frei else opfer


## Ton ohne Ort
func melde(ton: String) -> void:
	if _frei_ab.get(ton, 0.0) > zeit: return
	_frei_ab[ton] = zeit + MELDUNGEN[ton][2]
	var p := _meldungen[0]
	for q in _meldungen:
		if not q.playing:
			p = q
			break
	p.stream = _fassung(ton)
	p.volume_db = MELDUNGEN[ton][1]
	p.play()
	gespielt[ton] = gespielt.get(ton, 0) + 1


## Zum Einstellen der Lautstaerke
func probe(was: String) -> void:
	if was != "": hoer(was, focus)


# --- Ereignisse --------------------------------------------------------------

func ereignis(sim: Sim, art: String, d: Dictionary, ich: bool) -> void:
	var feld: Vector2 = Vector2(d.feld) + Vector2(0.5, 0.5) if d.has("feld") else focus
	match art:
		"gebaut", "ersetzt": hoer("bauen", feld, 0.0 if ich else -8.0)
		"abgerissen": hoer("abreissen", feld, 0.0 if ich else -8.0)
		"boss_warnung":
			melde("alarm")
		"boss":
			_gross("boss_schlag", _boss_ort(sim))
			melde("alarm")
		"held_gelandet": hoer("abreissen", sim.heroes.list[d.spieler].pos, 0.0 if ich else -8.0)
		"held_ultimate":
			var h := sim.heroes.list[d.spieler]
			match h.art:
				"ghost": hoer("atom_ziel", h.pos)
				"supporter": hoer("teleport", h.pos, 0.0 if ich else -6.0)
				"tank": hoer("schild", h.pos, 3.0)
				"magier": hoer("atom_ziel", h.pos, -5.0)
				_: hoer("mini_bruell", h.pos, -4.0 if ich else -10.0)
		"boss_los": _gross("boss_bruell", _boss_ort(sim))
		"aussen_zerstoert": melde("gut")
		"boss_holt_aus": hoer("boss_ausholen", sim.fight.at)
		"boss_schlag": _gross("boss_schlag", sim.fight.at)
		"maze_explosion": _gross("boss_schlag", Vector2(MazeGrid.WP) + Vector2(0.5, 0.5))
		"akt_geschafft":
			_gross("boss_tod", focus)
		"minibosse":
			_gross("mini_bruell", Vector2(MazeGrid.FRONT_START + 40, MazeGrid.MID))
		"minibosse_tot": pass            # zu hoeren ist "platzt" in takt()
		"stoersender_eingenommen":
			melde("gut")
		"stoersender_verloren":
			melde("schlecht")
		"stoersender_aufgebaut": melde("schlecht")
		"gebaeude_zerstoert": hoer("explosion", sim.base.list[d.nummer].mid, 3.0)
		"einheiten_frei":
			melde("gut")
		"held_tot":
			hoer("held_tot", feld, 0.0 if ich else -6.0)
		"teleport": hoer("teleport", sim.heroes.list[d.spieler].pos)
		"gewonnen":
			melde("sieg")
		"verloren":
			melde("niederlage")
	if not ich: return
	match art:
		"bau_verweigert":
			melde("geht_nicht")
		"vorgemerkt": melde("vormerken")
		"gekauft": hoer("bauen", focus, -4.0)
		"bereit_boss", "bereit_start", "los": melde("bereit")
		"vormerkung_weg": melde("klick_leise")
		"upgrade":
			melde("upgrade")
		"arbeiter": melde("upgrade")
		"einheiten_upgrade": melde("bereit")
		"bereit_zurueck": melde("klick_leise")
		"held_zurueck": melde("wieder_da")
		"level": melde("level")


## Etwas so Grosses, dass alles andere kurz zurueckweicht
func _gross(ton: String, at: Vector2) -> void:
	hoer(ton, at)
	_ruhe = maxf(_ruhe, 0.9)


func _boss_ort(sim: Sim) -> Vector2:
	var b := sim.boss()
	return Vector2(sim.e_cx[b], sim.e_cy[b]) if b >= 0 else focus


# --- Nach jedem Rechenschritt -------------------------------------------------

var mg_dichte := 0.0            # Schuesse der Tuerme je Sekunde im Bild, geglaettet
var _wut := {}                  # Spieler -> war er im letzten Takt Berserker?

## Vor dem Zeichnen aufrufen, die Ansicht leert die Listen danach.
func takt(sim: Sim) -> void:
	for t: String in dauer: dauer[t].soll *= VERKLINGT
	_salven(sim)
	_paare("held_mg", sim.hero_shots)
	_paare("kette", sim.chains)
	_paare("saeure", sim.base.shots)
	_paare("mg", sim.base.own_shots, 3.0)
	for e in sim.tuerme.fx: _turm(e)
	for e in sim.units.truppe.fx: _einheit(e)
	for e in sim.minis.fx: _mini(e)
	for e in sim.base.blasts: hoer("explosion", e.at)
	for e in sim.heroes.kunst.fx: _held(e)
	for p in sim.heroes.blasts: hoer("explosion", p, 1.0)
	for i in range(0, sim.gains.size(), 4): hoer("alien_tod", Vector2(sim.gains[i], sim.gains[i + 1]))
	for h in sim.heroes.list:
		var wild := h.rage > 0.0 and h.art in ["soldat", "nahkaempfer"]
		if wild and not _wut.get(h.player, false): hoer("berserker", h.pos)
		_wut[h.player] = wild
	_gefecht(sim)
	if sim.ticks % 5 == 0: _menge(sim)


## Paare von, nach: gehoert wird, wo geschossen wird. Aus sehr langen Listen reicht eine Stichprobe.
func _paare(ton: String, l: PackedVector2Array, db := 0.0) -> void:
	for i in range(0, l.size(), 2 * maxi(1, l.size() / 120)): hoer(ton, l[i], db)


## Schuesse der Tuerme: Einzelne sind einzeln zu hoeren. Je mehr es werden, desto leiser und seltener werden sie,
## und darunter schwillt ein Rauschen an.
func _salven(sim: Sim) -> void:
	var nah := 0.0
	var ort := 0.0
	var schritt := 2 * maxi(1, sim.shots.size() / 120)
	for i in range(0, sim.shots.size(), schritt):
		var g := minf(1.0, _naehe(sim.shots[i]) * 1.6) * schritt / 2.0
		nah += g
		ort += g * clampf((sim.shots[i] - focus).dot(rechts) / (zoom * 0.9), -1.0, 1.0)
	mg_dichte = lerpf(mg_dichte, nah / Sim.DT, 0.06)
	var viel := clampf((mg_dichte - MG_EINZELN) / (MG_VIELE - MG_EINZELN), 0.0, 1.0)
	_paare("mg", sim.shots, -8.0 * sqrt(viel))
	# Ab MG_VIELE wird es noch voller, aber nur noch langsam.
	var d: Dauerton = dauer.mg
	d.soll += (1.0 - VERKLINGT) * viel * (0.4 + 0.6 * clampf(mg_dichte / (MG_VIELE * 5.0), 0.0, 1.0))
	if nah > 0.0: d.ort = lerpf(d.ort, ort / nah, 0.1)


func _turm(e: Dictionary) -> void:
	match e.art:
		"rail": hoer("rail", e.von)
		"abschuss": hoer("haubitze", e.von)
		"durchschuss": hoer("rail", e.von, 2.0 if e.breit > 2.0 else -5.0 if e.breit < 1.0 else 0.0)
		"puls": hoer("kette", e.von)
		"orbital": hoer("blitz", e.nach)
		"eis":
			hoer("einschlag", e.nach)
			hoer("frost", e.nach, 5.0)
		"schlag": hoer("blitz", e.nach, 2.0)
		"flamme": _naehre("flamme", e.von, 0.2)
		"knall": hoer("atom" if e.atom or e.schlag else "einschlag", e.nach, -5.0 if e.atom else 0.0)
		"brand": hoer("brand", e.nach)
		"sog": hoer("sog", e.nach)
		"blitz": hoer("blitz", e.nach)


func _held(e: Dictionary) -> void:
	match e.art:
		"praezise": hoer("praezise", e.von)
		"kugel": hoer("snipe", e.von)
		"schleim": hoer("saeure", e.nach, 5.0)
		"atom": hoer("atom", e.nach)
		"hieb":
			hoer("klinge", e.nach, 5.0)
			hoer("einschlag", e.nach, -6.0)
		"streich", "klinge": hoer("klinge", e.von)
		"schnitt": hoer("klinge", e.nach, 2.0)
		"staerken", "schwaechen": hoer(e.art, e.nach)
		"puls": hoer("puls", e.von)
		"schrot": hoer("schrot", e.von)
		"welle": hoer("welle", e.von)
		"schild": hoer("schild", e.nach, 2.0)
		"entladung": hoer("explosion", e.nach, 2.0)
		"magnet": hoer("sog", e.nach, 2.0)
		"wand_knall": hoer("atom", e.nach, -5.0)
		"feuerkugel": hoer("feuerkugel", e.von)
		"feuer_los": hoer("feuerkugel", e.von, 4.0)
		"feuerball":
			hoer("explosion", e.nach, -2.0)
			hoer("brand", e.nach, 2.0)
		"frostring": hoer("frost", e.nach, 9.0)
		"meteor": hoer("meteor", e.nach)
		"drohne":
			hoer("puls", e.von, 3.0)
			hoer("knall", e.nach)


func _einheit(e: Dictionary) -> void:
	match e.art:
		"rail", "blitz": hoer("einheit_rail", e.von if e.has("von") else e.nach)
		"flamme": _naehre("flamme", e.von, 0.1)
		"laser": _naehre("laser", e.von, 0.15)
		"spreng", "knall": hoer("knall", e.nach, 3.0 if e.get("gross", false) else 0.0)
		"sog": hoer("sog", e.nach, -8.0)


func _mini(e: Dictionary) -> void:
	match e.art:
		"aus", "stoss": hoer("strom_aus", e.nach)
		"spott": hoer("schild", e.nach)
		"gift": hoer("gift", e.nach)
		"platzt": hoer("gross_tod", e.nach)
		"erde": hoer("erde", e.nach)
		"ausbruch": hoer("ausbruch", e.nach)


## Kaempfe an der Front: je mehr Schuesse im Bild, desto lauter der Teppich.
func _gefecht(sim: Sim) -> void:
	for l: PackedVector2Array in [sim.units.shots, sim.units.hits]:
		var schritt := 2 * maxi(1, l.size() / 120)
		for i in range(0, l.size(), schritt): _naehre("gefecht", l[i], 0.012 * schritt / 2.0)
	_paare("einheit_mg", sim.units.shots)
	_paare("alien_schrei", sim.units.hits)


## Viermal je Sekunde: Gegner im Bild, eingefrorene, Laser und ladende Railguns
func _menge(sim: Sim) -> void:
	var schritt := maxi(1, sim.count / 200)
	for i in range(0, sim.count, schritt):
		var at := Vector2(sim.e_cx[i], sim.e_cy[i])
		if sim.e_under[i] == 0: _naehre("schwarm", at, 0.005 * schritt)
		if sim.e_ice[i] > sim.time: hoer("frost", at)
	for f in sim.tuerme.fields:
		if sim.cfg.bauteile[f.kind].has("feld_tempo"): _naehre("laser", f.at, 0.5)
		else: _naehre("flamme", f.at, 0.12)
	for c in sim.shooters:
		var p: Dictionary = sim.parts[c]
		var k: Dictionary = sim.cfg.bauteile[p.kind]
		var at := Vector2(c) + Vector2(0.5, 0.5)
		if k.art == "strahl" and p.leaving < 0: _naehre("laser", at, 0.18)
		elif k.has("treffer") and p.leaving < 0: _naehre("flamme", at, 0.2)
		elif k.has("schwer") and sim.count > 0 and p.cool > 0.5 and p.cool <= 0.75: hoer("rail_laden", at)


## Fuettert einen Dauerton. In takt() verklingt ein Teil davon wieder, so entsteht ein
## gleichmaessiger Pegel, auch wenn Tuerme versetzt schiessen.
func _naehre(ton: String, at: Vector2, menge: float) -> void:
	var g := _naehe(at) * menge
	if g <= 0.0: return
	var d: Dauerton = dauer[ton]
	d.soll = minf(4.0, d.soll + g)
	d.ort = lerpf(d.ort, clampf((at - focus).dot(rechts) / (zoom * 0.9), -1.0, 1.0), g / d.soll)


# --- Jedes Bild --------------------------------------------------------------

## akt 0 = Hauptmenue. laeuft = die Runde ist nicht angehalten.
func bild(delta: float, blick: Vector3, abstand: float, akt: int, laeuft: bool) -> void:
	zeit += delta
	focus = Vector2(blick.x, blick.z)
	zoom = abstand
	_spiele_wuensche()
	for t: String in dauer:
		var d: Dauerton = dauer[t]
		var ziel := sqrt(minf(1.0, d.soll)) if laeuft else 0.0
		d.laut = lerpf(d.laut, ziel, 1.0 - exp(-(9.0 if ziel > d.laut else 5.0) * delta))
		if d.laut < 0.01:
			if d.p.playing: d.p.stop()
			continue
		d.p.position = _bildort(d.ort * 0.7)
		d.p.volume_db = DAUER[t] + linear_to_db(d.laut * _hoehe())
		if not d.p.playing: d.p.play(_rng.randf() * d.p.stream.get_length())
	for i in _gebiete.size():
		var u := _gebiete[i]
		var ziel := (-14.0 if akt > 0 else -20.0) if i == posmod(maxi(1, akt) - 1, 3) else -60.0
		u.volume_db = move_toward(u.volume_db, ziel, delta * 20.0)
		if u.volume_db > -59.0 and not u.playing: u.play()
		elif u.volume_db <= -59.9 and u.playing: u.stop()
	_ruhe -= delta
	_leiser = move_toward(_leiser, LEISER if _ruhe > 0.0 else 0.0, delta * (60.0 if _ruhe > 0.0 else 14.0))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Kampf"), _leiser)
	# Von weit oben klingt der Kampf dumpfer.
	_filter.cutoff_hz = 18000.0 * pow(3000.0 / 18000.0, clampf((zoom - 35.0) / 115.0, 0.0, 1.0))


## Neue Runde: nichts aus der alten klingt nach.
func leere() -> void:
	_wunsch.clear()
	_wut.clear()
	mg_dichte = 0.0
	for t: String in dauer: dauer[t].soll = 0.0
