class_name Ansage
extends RefCounted
## Kurze Meldungen zu grossen Ereignissen, eine nach der anderen. Zu sehen sind sie oben in der Mitte (Team.Mitte).

const DAUER := 3.5              # so lange (s) steht eine Ansage
const KURZ := 1.2               # so lange mindestens, wenn schon die naechste wartet
const WARTET := 5.0             # aeltere sind ueberholt und entfallen
const AUSBLENDEN := 0.4
const ROT := Color("ff8a7a")
const GRUEN := Color("8fe0a2")

## Ereignis der Simulation -> [Text, Farbe, Vorrang, nur fuer den Spieler, den es betrifft]
const TEXTE := {
	"gewonnen": ["Mission erfüllt", GRUEN, 9, false], "verloren": ["Mission gescheitert", ROT, 9, false],
	"boss_warnung": ["Achtung! Der Boss landet", ROT, 8, false], "boss": ["Einschlag!", ROT, 8, false], "boss_los": ["Der Boss greift an", ROT, 8, false],
	"boss_verwundbar": ["Boss ist verwundbar", GRUEN, 7, false],
	"akt_geschafft": ["Boss vernichtet", GRUEN, 8, false], "akt": ["Neuer Akt. Verteidigung aufbauen", UiTeile.HELL, 5, false],
	"stoersender_eingenommen": ["Störsender gehört euch", GRUEN, 6, false], "stoersender_verloren": ["Störsender verloren", ROT, 6, false],
	"los": ["Es geht los", GRUEN, 3, false], "einheiten_frei": ["Angriffsphase beginnt", UiTeile.GOLD, 6, false], "maze_frei": ["Maze ist frei", GRUEN, 5, false], "held_tot": ["Held gefallen", ROT, 6, true],
	"upgrade": ["Upgrade abgeschlossen", GRUEN, 2, true],
}
const OBEN := ["Nicht genug Gold", "Nicht genug Kerne"]     # diese Gruende stehen oben statt unten

var _da := {}                   # text, farbe, vorrang, alter
var _wartet: Array[Dictionary] = []


## Steht dieser Grund oben, muss er unten nicht noch einmal stehen.
static func zeigt(grund: String) -> bool:
	return OBEN.any(func(t: String) -> bool: return grund.begins_with(t))


func leere() -> void:
	_da = {}
	_wartet.clear()


func ereignis(art: String, d: Dictionary, ich: bool, cfg: Dictionary) -> void:
	if art == "minibosse":
		var namen := PackedStringArray(d.arten.map(func(k: String) -> String: return cfg.gegner[k].name))
		melde("Mini-Boss: " + ", ".join(namen), Color(cfg.gegner[d.arten[0]].farbe).lightened(0.35), 4)
	elif art == "bau_verweigert":
		if ich and zeigt(d.grund): melde(d.grund, ROT, 3)
	elif art == "minibosse_tot" and d.kerne > 0: melde("Mini-Boss besiegt: +%s" % kerne(d.kerne), UiTeile.KERN, 5)
	elif art == "aussen_zerstoert": melde("Außenposten zerstört: +%s. In der Base entsteht ein stärkerer Spawner" % kerne(d.kerne), UiTeile.KERN, 6)
	elif art == "stoersender_eingenommen" and d.kerne > 0: melde("Störsender gehört euch: +%s" % kerne(d.kerne), GRUEN, 6)
	elif art == "held_stufe":
		if ich: melde("Dein Held wird stärker: %s" % d.name, UiTeile.GOLD, 4)
	elif TEXTE.has(art) and (ich or not TEXTE[art][3]): melde(TEXTE[art][0], TEXTE[art][1], TEXTE[art][2])


static func kerne(n: int) -> String:
	return "1 Kern" if n == 1 else "%d Kerne" % n


## Dieselbe Meldung noch einmal verlaengert nur die alte.
func melde(text: String, farbe: Color, vorrang: int) -> void:
	if _da.get("text", "") == text:
		_da.alter = 0.0
		return
	for w in _wartet: if w.text == text: return
	_wartet.append({"text": text, "farbe": farbe, "vorrang": vorrang, "alter": 0.0})


func schritt(delta: float) -> void:
	if not _da.is_empty(): _da.alter += delta
	for i in range(_wartet.size() - 1, -1, -1):
		_wartet[i].alter += delta
		if _wartet[i].alter > WARTET and _wartet[i].vorrang < 9: _wartet.remove_at(i)
	if not _da.is_empty() and _da.alter < (DAUER if _wartet.is_empty() else KURZ): return
	_da = {}
	if _wartet.is_empty(): return
	var best := 0
	for i in _wartet.size(): if _wartet[i].vorrang > _wartet[best].vorrang: best = i
	_da = _wartet.pop_at(best)
	_da.alter = 0.0


## Was gerade zu sehen ist: text, farbe, klar (blendet am Ende aus). Leer = nichts
func jetzt() -> Dictionary:
	if _da.is_empty(): return {}
	return {"text": _da.text, "farbe": _da.farbe, "klar": clampf((DAUER - _da.alter) / AUSBLENDEN, 0.0, 1.0)}
