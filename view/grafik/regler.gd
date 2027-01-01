class_name Regler
extends RefCounted
## Werte fuer Groessen, Licht, Schuesse und Kamera, eingestellt von Carlo in der Testversion. Sie stehen in
## config/grafik.json: "allgemein", dann "nacht" und "tag" fuer alles, was es je Stimmung gibt, und "tuerme" mit
## Faktoren je Bauteil. Die Grafik liest sie aus w. Nur Ansicht, sim/ kennt sie nicht.
## Einheiten: *_hoch, *_lang, g_*, soldat, held in Metern, *_k in Kelvin, ton und Winkel in Grad, sonst Faktoren.

const DATEI := "res://config/grafik.json"
const M := 2.5                  # ein Baufeld in Metern

static var w := {}               # gerade gueltige Werte, auch "nacht/...", "tag/..." und "bauteil.wert"
static var _zweifach: Array = [] # Werte, die es fuer Nacht und Tag getrennt gibt
static var tag := 0.0            # 0 = Nacht, 1 = Tag, dazwischen Daemmerung


static func lade() -> void:
	var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATEI))
	w = o.allgemein.duplicate()
	for s: String in ["nacht", "tag"]: for k: String in o[s]: w[s + "/" + k] = o[s][k]
	for t: String in o.tuerme: for k: String in o.tuerme[t]: w[t + "." + k] = o.tuerme[t][k]
	_zweifach = o.nacht.keys()
	mische()


static func an(k: String) -> bool:
	return w[k] > 0.5


## Wert eines Turms, ohne Eintrag 1, bei Verschiebungen 0
static func t(kind: String, s: String) -> float:
	return w.get(kind + "." + s, 0.0 if s == "ton" or s == "heben" else 1.0)


## Farbe dieses Turms: Farbton verschoben und heller
static func faerbe(c: Color, kind: String) -> Color:
	var d := t(kind, "ton")
	if d == 0.0: return c
	var hoch := maxf(1.0, maxf(c.r, maxf(c.g, c.b)))      # Farben ueber 1 leuchten
	var n := Color.from_hsv(fposmod(c.h + d / 360.0, 1.0), c.s, c.v / hoch, c.a)
	return Color(n.r * hoch, n.g * hoch, n.b * hoch, c.a)


## Farbe mit anderem Farbton, 0 bis 360
static func ton(c: Color, grad: float) -> Color:
	return Color.from_hsv(fposmod(grad / 360.0, 1.0), c.s, c.v)


# --- Tag und Nacht -------------------------------------------------------------

## Rechnet aus beiden Stimmungen, was gerade gilt. Die Sonne ist unterwegs waermer.
static func mische() -> void:
	for k: String in _zweifach: w[k] = lerpf(w["nacht/" + k], w["tag/" + k], tag)
	w.sonne_k = lerpf(1e6 / lerpf(1e6 / w["nacht/sonne_k"], 1e6 / w["tag/sonne_k"], tag), 2100.0, 4.0 * tag * (1.0 - tag) * w.d_warm)


## Zufall zwischen 0 und 1, fuer dieselbe Zahl immer gleich
static func wuerfel(n: float) -> float:
	return fposmod(sin(n * 12.9898 + 4.1) * 43758.5453, 1.0)


## Wie hell ein kuenstliches Licht gerade ist. Jedes schaltet beim Uebergang in einem eigenen Moment um.
static func kunstlicht(n: float, bleibt := 0.0) -> float:
	var ab := 0.12 + 0.62 * wuerfel(n)
	return lerpf(w["nacht/kunst"], maxf(w["tag/kunst"], bleibt * w["nacht/kunst"]), smoothstep(ab, ab + 0.12, tag))


## Farbe eines Lichts dieser Temperatur, hellster Anteil 1
static func kelvin(k: float) -> Color:
	var t := k / 100.0
	var c := Color(1, 1, 1)
	if t > 66.0:
		c.r = 1.29294 * pow(t - 60.0, -0.1332047592)
		c.g = 1.12989 * pow(t - 60.0, -0.0755148492)
	else:
		c.g = 0.390081579 * log(t) - 0.631841444
		c.b = 0.0 if t <= 19.0 else 0.543206789 * log(t - 10.0) - 1.19625409
	c = c.clamp()
	return c / maxf(c.r, maxf(c.g, c.b))


## Nur die Abweichung von neutralem Licht
static func toenung(k: float) -> Color:
	var a := kelvin(k)
	var b := kelvin(6500.0)
	return Color(a.r / b.r, a.g / b.g, a.b / b.b)


static func lampenfarbe(k: float, filter: float, grad: float) -> Color:
	var c := kelvin(k) * Color.WHITE.lerp(Color.from_hsv(fposmod(grad / 360.0, 1.0), 1.0, 1.0), filter)
	return Color(c.r, c.g, c.b) / maxf(0.001, maxf(c.r, maxf(c.g, c.b)))
