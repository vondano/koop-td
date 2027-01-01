class_name Landschaft
extends RefCounted
## Umgebung je Akt: Farben von Boden, Licht und Himmel, dazu die Gewaechse und Felsen am Rand.
## Alle Werte in WERTE blenden beim Aktwechsel weich ueber.

const ACTS := 3
const WERTE := ["himmel", "sonne", "sonne_staerke", "umgebung", "umgebung_staerke", "nebel", "front", "flaeche", "aussen", "riss_glut", "riss_kraft", "moos", "moos_menge", "nass", "schichten"]

var name := ""
var himmel := Color("1a1210")
var sonne := Color("ffdcb8")
var sonne_staerke := 1.55
var umgebung := Color("6f86b4")
var umgebung_staerke := 0.5
var nebel := 0.0022
var front := Color("4d403a")            # aufgerissener Boden
var flaeche := Color("5a4540")          # glatte Stellen dazwischen
var aussen := Color("453833")           # Gelaende neben der Lane
var riss_glut := Color.BLACK            # Farbe und Kraft des Leuchtens in den Rissen
var riss_kraft := 0.0
var moos := Color.BLACK                 # Bewuchs in Flecken
var moos_menge := 0.0
var nass := 0.0                         # Glanz des Bodens
var schichten := 1.0                     # Gesteinsbaender an den Waenden
var fels := Color("5a4a44")
var schweb := Color.BLACK               # Funken oder Sporen in der Luft
var schweb_je_s := 0.0
var schweb_steigt := 0.0


static func hole(akt: int) -> Landschaft:
	var l := Landschaft.new()
	match posmod(akt - 1, ACTS):
		0: l.name = "Felswueste"
		1:
			l.name = "Vulkan"
			l.himmel = Color("1c0a06"); l.nebel = 0.0032
			l.sonne = Color("ffc6a4"); l.sonne_staerke = 1.4
			l.umgebung = Color("8c7a86"); l.umgebung_staerke = 0.55
			l.front = Color("2a282c"); l.flaeche = Color("343136"); l.aussen = Color("29262a"); l.schichten = 0.15
			l.riss_glut = Color("ff5a14"); l.riss_kraft = 1.5
			l.fels = Color("353033")
			l.schweb = Color(1.0, 0.45, 0.12, 0.9); l.schweb_je_s = 26.0; l.schweb_steigt = 1.6
		2:
			l.name = "Alien-Dschungel"
			l.himmel = Color("0a1a1c"); l.nebel = 0.0042
			l.sonne = Color("e6e2cc"); l.sonne_staerke = 1.2
			l.umgebung = Color("7391a6"); l.umgebung_staerke = 0.55
			l.front = Color("40382f"); l.flaeche = Color("3f3b33"); l.aussen = Color("33352f"); l.schichten = 0.2
			l.moos = Color("23413a"); l.moos_menge = 0.8; l.nass = 0.22
			l.fels = Color("3c4a48")
			l.schweb = Color(1.0, 0.55, 0.85, 0.7); l.schweb_je_s = 14.0; l.schweb_steigt = 0.25
	return l


# --- Vulkan ------------------------------------------------------------------

## Sechseckige Basaltsaeulen in einer Gruppe
static func basalt(l: Landschaft, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var b := FormBauer.new()
	b.weich = 0.25
	for i in 11:
		var q := i % 4
		var r := i / 4
		var p := Vector3((q - 1.5) * 0.62 + (r % 2) * 0.31, 0, (r - 1) * 0.54)
		var h := rng.randf_range(0.5, 2.3) * (1.0 - 0.22 * p.length())
		b.set_look(l.fels.lightened(rng.randf_range(0.0, 0.1)))
		b.loft([p - Vector3(0, 0.6, 0), p + Vector3(0, h, 0)], [0.34, 0.33], 5, PI / 6)
	return b.mesh()


static func scherbe(l: Landschaft) -> ArrayMesh:
	var b := FormBauer.new()
	b.weich = 0.15
	b.set_look(l.fels.darkened(0.25))
	for p: Array in [[0.0, 0.0, 0.35, 2.0, 0.42], [0.5, 0.25, 0.9, 1.3, 0.3], [-0.5, 0.2, -0.8, 1.1, 0.28], [0.1, -0.5, -0.1, 0.8, 0.26]]:
		b.loft([Vector3(p[0], -0.3, p[1]), Vector3(p[0] + p[2] * 0.5, p[3] * 0.65, p[1]), Vector3(p[0] + p[2], p[3], p[1])], [Vector2(p[4], p[4] * 0.6), Vector2(p[4] * 0.7, p[4] * 0.4), 0.02], 5)
	return b.mesh()


# --- Dschungel ---------------------------------------------------------------

## Pilz: gebogener Stiel, breiter Hut mit leuchtendem Rand und Tupfen
static func pilz(farbe: Color, licht: Color, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var b := FormBauer.new()
	b.stoff = 1.0
	for m: Array in [[Vector3.ZERO, 1.0], [Vector3(0.95, 0, 0.5), 0.55], [Vector3(-0.8, 0, 0.7), 0.42]]:
		var o: Vector3 = m[0]
		var g: float = m[1]
		var lean := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)) * g
		var top := o + lean + Vector3(0, 2.1 * g, 0)
		b.set_look(farbe.lerp(Color("b9a58c"), 0.55))
		b.loft([o - Vector3(0, 0.4, 0), o + lean * 0.3 + Vector3(0, 0.9 * g, 0), top], [0.3 * g, 0.17 * g, 0.24 * g], 7)
		b.set_look(licht, 0.8).loft([top - Vector3(0, 0.06 * g, 0), top + Vector3(0, 0.05 * g, 0)], [0.95 * g, 1.12 * g], 9)
		b.set_look(farbe).loft([top, top + Vector3(0, 0.22 * g, 0), top + Vector3(0, 0.5 * g, 0), top + Vector3(0, 0.62 * g, 0)], [1.1 * g, 0.98 * g, 0.55 * g, 0.12 * g], 9)
		b.set_look(licht, 0.9)
		for i in 4:
			var a := TAU * (i + rng.randf() * 0.6) / 6
			var r := rng.randf_range(0.35, 0.8) * g
			var p := top + Vector3(cos(a) * r, (0.6 - 0.42 * r / g) * g, sin(a) * r)
			b.loft([p - Vector3(0, 0.06 * g, 0), p + Vector3(0, 0.05 * g, 0)], [0.12 * g, 0.07 * g], 5)
	return b.mesh()


## Farn: flache, ueberhaengende Blaetter im Kreis
static func farn(farbe: Color, n: int, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var b := FormBauer.new()
	b.stoff = 1.0
	for i in n:
		var a := TAU * (i + rng.randf_range(-0.25, 0.25)) / n
		var d := Vector3(cos(a), 0, sin(a))
		var g := rng.randf_range(0.8, 1.25)
		b.phase = rng.randf() * TAU; b.w0 = 0.0; b.w1 = 1.6
		b.set_look(farbe.lightened(rng.randf_range(0.0, 0.14)))
		b.loft([Vector3(0, -0.1, 0), d * 0.55 * g + Vector3(0, 0.95 * g, 0), d * 1.25 * g + Vector3(0, 1.05 * g, 0), d * 1.95 * g + Vector3(0, 0.45 * g, 0)], [Vector2(0.06, 0.03), Vector2(0.24, 0.03), Vector2(0.22, 0.03), Vector2(0.01, 0.01)], 4)
	b.still()
	return b.mesh()


