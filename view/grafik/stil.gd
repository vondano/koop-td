class_name Stil
extends RefCounted
## Farben, Licht und Schalter einer Stilrichtung.

var name := ""
# Reihenfolge: Schwaermer, Soldat, Brecher, Boss
var chitin: Array[Color] = [Color("4a3420"), Color("4b2620"), Color("38202c"), Color("2a1620")]
var panzer: Array[Color] = [Color("a8742c"), Color("a5452a"), Color("7c2c48"), Color("8c1f30")]
var klaue := Color("c9b795")
var bein := Color("2c211f")
var feind_glut := Color("ff7a2a")
var saeure := Color("b8f23c")
var psi := Color("a85cff")
var ader := Color("ff7a2a")
var rost := Color("7a3f22")
var nest := Color("4a2a38")
var trupp := Color("4d7396")
var held := Color("c9d1d8")
var gold := Color("e0a83c")
var umhang := Color("8c2430")
var stoff := Color("23282f")
var waffe := Color("2b3036")
var team_glut := Color("55c8ff")
var metall := Color("66717d")
var metall_dunkel := Color("333b45")
var metall_hell := Color("8d98a3")
var turm := Color("3f6a94")
var dock := Color("3f7a62")
var dock_glut := Color("6dffb0")
var kristall := Color("48e6ff")
var licht := Color("ffd9a0")
var fels := Color("454750")

var boden_base := Color("2c3640")
var boden_maze := Color("36404b")
var boden_front := Color("46423f")
var boden_feind := Color("3a2230")
var boden_aussen := Color("2a2c33")
var fuge := Color("1b2129")

var himmel := Color("0a0d14")
var umgebung := Color("8296c0")
var umgebung_staerke := 0.5
var sonne := Color("ffe2bd")
var sonne_staerke := 1.5
var sonne_winkel := Vector3(-48, -38, 0)
var gluehen := 0.7             # Bloom
var nebel := 0.0
var leuchten := 1.6            # Kraft der leuchtenden Teile
var rand := 0.25               # Lichtkante an den Figuren
var rand_farbe_feind := Color("ff9a5a")
var rand_farbe_team := Color("8fd0ff")
var tiefe := 1.6               # hoeher = dunklere, sattere Farben


static func hole(n: String) -> Stil:
	var s := Stil.new()
	s.name = n
	match n:
		"", "industrie":
			s.chitin = [Color("5e4029"), Color("553a5e"), Color("463026"), Color("35243c")]
			s.panzer = [Color("8a6238"), Color("7d5688"), Color("6b4a3a"), Color("5c3a66")]
			s.klaue = Color("b8a684"); s.bein = Color("33241f"); s.nest = Color("5a3a46")
			s.feind_glut = Color("8dff2e"); s.saeure = Color("a6ff3a"); s.psi = Color("b266ff")
			s.trupp = Color("8b9296"); s.held = Color("a9adac"); s.stoff = Color("2a2d30"); s.waffe = Color("363a3d")
			s.gold = Color("e3a91f"); s.umhang = Color("7a2a20"); s.team_glut = Color("4cc4ff")
			s.metall = Color("757a7c"); s.metall_dunkel = Color("3b3f42"); s.metall_hell = Color("9a9d9b")
			s.turm = Color("7f8587"); s.dock = Color("6c7274"); s.dock_glut = Color("4cc4ff"); s.fels = Color("5a4a44")
			s.boden_base = Color("44484a"); s.boden_maze = Color("4a4e50"); s.boden_front = Color("4d403a")
			s.boden_feind = Color("35212f"); s.boden_aussen = Color("453833"); s.fuge = Color("1d1f21")
			s.himmel = Color("1a1210"); s.umgebung = Color("6f86b4"); s.umgebung_staerke = 0.5
			s.sonne = Color("ffdcb8"); s.sonne_staerke = 1.55; s.sonne_winkel = Vector3(-42, -52, 0)
			s.gluehen = 0.9; s.leuchten = 2.2; s.rand = 0.35; s.ader = Color("a02a6a")
			s.rand_farbe_feind = Color("9a7ac0"); s.rand_farbe_team = Color("a8c8e8"); s.nebel = 0.0022
	return s
