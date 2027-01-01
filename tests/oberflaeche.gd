extends SceneTree
## Bilder der Oberflaeche mit mehreren Spielern in einem Prozess. Aufruf: -- <Ordner> [Spieler] [bank]
var main: Node3D
var out := ""
var fehler := 0

func check(ok: bool, was: String) -> void:
	print(("ok    " if ok else "FEHLER ") + was)
	if not ok: fehler += 1

## Hier laeuft kein Netz: was die Ansicht schicken will, geht direkt an die Simulation.
func sende(sim: Sim) -> void:
	for c: Dictionary in main.netz._pending: sim.submit(c)
	main.netz._pending.clear()
	sim.tick()

func zeige(c: Control) -> void:
	var m := InputEventMouseMotion.new()
	m.position = root.get_final_transform() * c.get_global_rect().get_center()
	m.global_position = m.position
	Input.parse_input_event(m)
	for i in 3: await process_frame

## Maus ins Spielfeld
func weg() -> void:
	var m := InputEventMouseMotion.new()
	m.position = root.get_final_transform() * Vector2(700, 300)
	m.global_position = m.position
	Input.parse_input_event(m)
	await create_timer(0.6).timeout

## Knopf unten in der Mitte, null = gerade nicht da
func knopf(art: String) -> Control:
	if art == "plus": return main.ober.bau.plaetze.get("plus")
	var n: Naechstes = main.ober.naechstes
	for i in n.was.size(): if n.was[i].art == art: return n.knoepfe[i]
	return null

func _init() -> void: run()

func bild(n: String) -> void:
	# Gezeichnet wird nur fuer die Bilder, das spart ohne Grafikkarte viel Zeit. Braucht --fixed-fps 60.
	RenderingServer.render_loop_enabled = true
	main.grafik.draw_enemies()      # Der Test rechnet selbst weiter, das Bild soll es zeigen
	main.grafik.draw_own()
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	RenderingServer.render_loop_enabled = false

## Echter Mausklick auf ein Bedienfeld
func klick(c: Control) -> void:
	await zeige(c)
	var p := root.get_final_transform() * c.get_global_rect().get_center()
	for an: bool in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT; b.pressed = an
		b.position = p; b.global_position = p
		Input.parse_input_event(b)
		await process_frame
	for i in 2: await process_frame

func klick_feld(p: Vector2, knopf := MOUSE_BUTTON_LEFT) -> void:
	p = root.get_final_transform() * p
	var m := InputEventMouseMotion.new()
	m.position = p; m.global_position = p
	Input.parse_input_event(m)
	for i in 3: await process_frame
	for an: bool in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = knopf; b.pressed = an
		b.position = p; b.global_position = p
		Input.parse_input_event(b)
		await process_frame

func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var n := int(a[1]) if a.size() > 1 else 6
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var cfg: Dictionary = load("res://tests/feste_werte.gd").config()
	cfg.schalter = GameConfig.load_defaults().schalter
	if a.size() > 2: cfg.schalter.merge({"arbeiter": 1, "bank": 1, "gold_anfragen": 1}, true)
	cfg.ansicht.schatten = 0
	cfg.start.andocktuerme = 1
	# Als Host ohne Verbindung: genug, um die Anzeige fuer mehrere zu pruefen
	if n > 1:
		main.netz.mode = Netz.Mode.HOST
		main.netz.names.assign(["Carlo", "Spieler 2", "Einlangername1234", "Spieler 4", "Spieler 5", "Spieler 6"].slice(0, n))
	main.own_cfg = cfg
	var sim := Sim.new(cfg, 7, n)
	var rollen: Array = cfg.rollen.keys()
	for p in n:
		if a.size() > 2: sim.eco.list[p].role = rollen[p % 4]
		sim.eco.list[p].bought = [3, 2, 25, 0, 6, 1][p]
		sim.eco.list[p].gold = [1240, 310, 11120, 95, 0, 60][p]
		sim.heroes.list[p].level = [9, 11, 9, 8, 20, 7][p]
	main._begin(sim, true)
	for i in 5:
		for k in 30:
			var c := Vector2i(40 - 3 * i, 35 + k)
			if k != (29 if i % 2 == 0 else 0): sim.submit({"type": "bauen", "cell": c, "kind": "geschuetz" if k % 7 == 3 else "mauer", "player": 0})
	for p in n: sim.eco.list[p].gold += 3000
	for i in 20 * 40: sim.tick()
	var h: Heroes.Hero = sim.heroes.list[0]
	var o: Oberflaeche = main.ober
	h.bombs = 2; h.cd_area = 3.0; h.hp *= 0.86
	sim.eco.list[0].gold = 1240
	await bild("ui_%d_start" % n)
	# Jeder Knopf tut, was er soll
	var konto: Economy.Account = sim.eco.list[0]
	check(o.bau.da.slice(0, 3) == ["mauer", "geschuetz", "abreissen"] and knopf("plus") == null and knopf("mini").visible, "Am Anfang nur, was man hat, unten der Ruf nach dem Mini-Boss")
	await zeige(o.bau.plaetze.geschuetz)
	check(o.bau.info.visible, "Infobox zum Platz")
	await klick(o.bau.plaetze.mauer)
	check(main.tool_name == "mauer" and o.bau.offen == "", "Mauer haengt an der Maus")
	await klick(o.bau.plaetze.geschuetz)
	check(main.tool_name == "geschuetz" and o.bau.offen == "", "Geschuetz hat einen eigenen Platz")
	await klick(o.bau.plaetze.abreissen)
	check(main.tool_name == "abreissen", "Abreissen")
	# Erster Kern: Meldung, Auswahl, Karte
	konto.kerne = 1
	await weg()
	check(knopf("plus") != null and knopf("mini") != null and o.bau.plaetze.plus.daten.text == "Linie" and o.bau.ruf.visible, "Mit dem ersten Kern kommt der Platz mit dem Plus")
	await bild("ui_%d_meldung" % n)
	var ort_mauer: Vector2 = o.bau.plaetze.mauer.global_position
	await klick(knopf("plus"))
	check(o.bau.offen == Baumenue.WAHL and o.bau.reihe[5].visible and main.tool_name == "", "Klick darauf zeigt sechs Linien")
	check(not o.bau.karte.visible, "Ohne Maus auf einer Linie keine Karte")
	await zeige(o.bau.reihe[0])
	var karte: Rect2 = o.bau.karte.get_global_rect()
	if n > 3:
		for p: int in [1, 3]: sim.eco.list[p].levels = {"artillerie": 1}
		sim.eco.list[2].levels = {"artillerie": 2, "strahl": 1}
		for k in 2: await process_frame
		check(o.bau.reihe[1].daten.punkte == [Netz.COLORS[1], Netz.COLORS[2], Netz.COLORS[3]] and o.bau.reihe[0].daten.punkte.is_empty(), "Punkte zeigen, wer eine Linie schon hat")
	for k in 6:
		await zeige(o.bau.reihe[k])
		check(o.bau.karte.visible and o.bau.karte.get_global_rect() == karte and o.bau.karte.daten.name == cfg.upgrades[cfg.upgrades.keys()[k]].name, "Karte %s, gleich gross am selben Fleck" % o.bau.karte.daten.name)
		if k in [1, 3]: await bild("ui_%d_wahl_%d" % [n, k])
	await zeige(o.bau.plaetze.mauer)
	# Echte Zeit abwarten, mit --fixed-fps laeuft die Spielzeit schneller
	var bis := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < bis: await process_frame
	check(o.bau.offen == Baumenue.WAHL and o.bau.reihe[5].visible and not o.bau.karte.visible, "Maus von den Linien weg: Karte weg, Auswahl bleibt")
	await bild("ui_%d_wahl_ohne_karte" % n)
	check(o.bau.plaetze.mauer.global_position == ort_mauer, "Die eigenen Tuerme springen nicht")
	await klick(o.bau.reihe[1]); sende(sim); await process_frame
	check(sim.eco.level(0, "artillerie") == 1 and main.tool_name == "haubitze" and o.bau.offen == "" and knopf("plus") == null, "Artillerie gewaehlt: kleine Ansicht, Haubitze an der Maus")
	check(o.bau.da.slice(0, 4) == ["mauer", "geschuetz", "artillerie", "abreissen"], "Die Linie steht neben den anderen")
	await klick(o.bau.plaetze.artillerie)
	check(main.tool_name == "haubitze" and o.bau.offen == "artillerie" and o.bau.spalte[2].visible and not o.bau.spalte[3].visible, "Klick auf die Linie klappt drei Stufen auf")
	await zeige(o.bau.spalte[1])
	check(o.bau.info.visible and o.bau.spalte[1].daten.kerne == 2 and not o.bau.spalte[1].daten.frei, "Stufe 2 kostet 2 Kerne, Schloss weiss")
	await bild("ui_%d_gesperrt" % n)
	await klick(o.bau.spalte[1])
	check("2 Kerne" in main.ui_msg.text, main.ui_msg.text)
	await klick(o.bau.spalte[2])
	check("darunter" in main.ui_msg.text, main.ui_msg.text)
	konto.kerne = 2
	await zeige(o.bau.spalte[1])
	check(o.bau.spalte[1].daten.frei and o.bau.spalte[1].daten.schloss and not o.bau.spalte[2].daten.frei, "Schloss gruen, wenn die Kerne reichen")
	check(knopf("plus") == null, "Solange die Maus im Baumenue ist, schiebt das Plus nichts zur Seite")
	await bild("ui_%d_schloss" % n)
	await klick(o.bau.spalte[1]); sende(sim); await process_frame
	check(sim.eco.level(0, "artillerie") == 2 and main.tool_name == "belagerung" and o.bau.offen == "artillerie", "Zweite Stufe, die Spalte bleibt offen")
	await klick(o.bau.spalte[0])
	check(main.tool_name == "haubitze" and main.line_kind("artillerie") == "haubitze", "Kleinere Stufe gewaehlt und vorgewaehlt")
	await weg()
	check(o.bau.offen == "" and main.tool_name == "haubitze", "Maus weg: die Spalte geht zu")
	konto.kerne = 3
	sim.submit({"type": "upgrade", "teil": "artillerie"}); sim.tick()
	await process_frame
	check(knopf("plus") == null, "Linie voll, aber keine Kerne: keine Meldung")
	konto.kerne = 2
	for k in 2: await process_frame
	check(knopf("plus") != null, "Mit 2 Kernen kommt sie wieder")
	await klick(knopf("plus"))
	check(o.bau.reihe[4].visible and not o.bau.reihe[5].visible, "Noch fuenf Linien")
	await klick(o.bau.reihe[1]); sende(sim); await process_frame
	check(sim.eco.level(0, "frost") == 1 and "kaeltebombe" in o.bau.da and o.bau.plaetze.kaeltebombe.daten.kerne == 25 and not o.bau.plaetze.kaeltebombe.daten.frei, "Frost gewaehlt: der Synergie-Turm steht mit Schloss und 25 da")
	main.set_tool("")
	await zeige(o.bau.plaetze.kaeltebombe)
	check(o.bau.karte.visible and o.bau.karte.daten.name == "Kältebombe", "Karte zum Synergie-Turm")
	await bild("ui_%d_synergie_zu" % n)
	await klick(o.bau.plaetze.kaeltebombe)
	check(o.bau.offen == "" and "Stufe 3" in main.ui_msg.text, main.ui_msg.text)
	konto.kerne = 33
	for k in 2: sim.submit({"type": "upgrade", "teil": "frost"})
	sim.tick()
	for k in 2: await process_frame
	check(konto.kerne == 25 and knopf("plus") != null and o.bau.plaetze.plus.daten.text == "Synergie" and not o.bau.plaetze.has("kaeltebombe"), "25 Kerne: aus dem Schloss wird das Plus")
	main.set_tool("")
	await bild("ui_%d_synergie_auf" % n)
	await klick(knopf("plus")); sende(sim); await process_frame
	main.set_tool("kaeltebombe")
	check(konto.synergien == ["kaeltebombe"] and main.tool_name == "kaeltebombe" and o.bau.offen == "", "Nur einer zur Wahl: ein Klick schaltet ihn frei")
	konto.kerne = 14
	for k in 3: sim.submit({"type": "upgrade", "teil": "railgun"})
	sim.tick()
	konto.kerne = 25
	for k in 2: await process_frame
	main.set_tool("")
	await klick(knopf("plus"))
	check(o.bau.reihe[1].visible and not o.bau.reihe[2].visible, "Zweiter Synergie-Turm: zwei zur Wahl")
	await zeige(o.bau.reihe[1])
	await bild("ui_%d_voll" % n)
	await klick(o.bau.reihe[1]); sende(sim); await process_frame
	check(konto.synergien == ["kaeltebombe", "eislanze"] and knopf("plus") == null, "Danach ist alles frei")
	check(o.bau.da.has("mehr") == (a.size() > 2), "Arbeiter und Bank nur eingeschaltet")
	check(o.team._kopf.has("arbeiter") == (a.size() > 2), "Oben rechts Kerne und Gold, Arbeiter nur eingeschaltet")
	if a.size() > 2:
		await klick(o.bau.plaetze.mehr)
		check(o.bau.offen == "mehr" and o.bau.spalte[0].visible, "Arbeiter und Bank")
		await bild("ui_%d_mehr" % n)
		await klick(o.bau.plaetze.mehr)
	# Fuer den Rest: Anfang mit zwei Linien
	konto.levels = {"artillerie": 2}; konto.synergien.clear(); konto.kerne = 3
	main.set_tool("")
	await klick(o.held.griff)
	await bild("ui_%d_kompakt" % n)
	await klick(o.held.griff)
	# Leaks, Minimap, Mini-Boss rufen, Nebel
	sim._spawn(1, MazeGrid.GOAL - Vector2i(-1, 0), Sim.TO_GOAL)
	sim.e_hp[sim.count - 1] = 1e9
	for i in 40: sim.tick()
	await process_frame
	check(sim.leaks > 0 and o.uhr.leaks == sim.leaks, "Die Uhr zeigt %d Leaks" % o.uhr.leaks)
	var blick: Vector3 = main.focus
	for x: float in [40.0, 150.0]:
		await klick_feld(o.karte.karte.global_position + o.karte.karte._bild(Vector2(x, 50)))
		check(main.focus.distance_to(Vector3(x, 0, 50)) < 4.0, "Klick in die Minimap: die Kamera ist bei %d (%.0f)" % [x, main.focus.x])
	main.focus = Vector3(75, 0, 50); main.zoom = 45
	for i in 90: await process_frame
	await bild("ui_%d_nebel" % n)
	check(main.fog.visible, "Nebel liegt ueber der Front")
	main.focus = blick
	await weg()
	konto.kerne = 0
	for k in 2: await process_frame
	for rufe in 2:
		await klick(knopf("mini")); sende(sim)
		for k in 2: await process_frame
	check(sim.minis.called == 2 and knopf("mini") != null, "Zwei Mini-Bosse gerufen, mehr geht weiter")
	for i in range(sim.count - 1, -1, -1): if sim.types[sim.e_type[i]].has("mini"): sim._remove(i)
	# Tempo oben rechts
	await klick(o.team.tempo[2]); sende(sim)
	for k in 2: await process_frame
	check(sim.speeds[0] == 3 and o.team.tempo[2].an and is_equal_approx(sim.cfg.spiel.tempo, (3.0 + n - 1) / n), "Tempo 3 gewaehlt, es gilt der Durchschnitt (%.2f)" % sim.cfg.spiel.tempo)
	await bild("ui_%d_tempo" % n)
	await klick(o.team.tempo[0]); sende(sim)
	# Die Zahlen oben rechts springen nicht
	var links := o.team._kopf_links()
	for g: float in [7.0, 88.0, 1111.0, 9999.0, 44444.0]:
		konto.gold = g
		for k in 2: await process_frame
		check(o.team._kopf_links() == links, "Kopf bleibt stehen bei %d Gold" % g)
	konto.gold = 3000
	# Granate und Berserker mit der Maus
	h.bombs = 2; h.cd_area = 99.0       # allein laeuft die Zeit weiter, es soll nichts nachladen
	await klick(o.held.q)
	check(main.aiming and o.held.q.gewaehlt, "Klick auf Q: zielen")
	await bild("ui_%d_zielen" % n)
	await klick(o.held.q)
	check(not main.aiming, "Noch ein Klick bricht ab")
	main.set_tool("mauer")
	await klick(o.held.q)
	var teile := sim.parts.size()
	await klick_feld(Vector2(700, 300)); sende(sim)
	check(h.bombs == 1 and not main.aiming and sim.parts.size() == teile, "Klick ins Feld wirft die Granate und baut nichts (%d Ladungen)" % h.bombs)
	await klick(o.held.q); await klick_feld(Vector2(700, 300), MOUSE_BUTTON_RIGHT); sende(sim)
	check(h.bombs == 1 and not main.aiming, "Rechtsklick bricht das Zielen ab")
	h.bombs = 0
	await klick(o.held.q)
	check(not main.aiming, "Ohne Ladung kein Zielen")
	main.set_tool("")
	await klick(o.held.e); sende(sim); await process_frame
	check(h.rage > 0.0, "Klick auf E: Berserker")
	await bild("ui_%d_berserker_kachel" % n)
	h.rage = 0.0; h.cd_rage = 13.0
	await bild("ui_%d_abklingzeit" % n)
	h.cd_rage = 0.0
	await klick(o.held.r); sende(sim); await process_frame
	check(h.ult > 0.0, "Klick auf R: Granatsturm")
	await bild("ui_%d_granatsturm" % n)
	h.ult = 0.0; h.cd_ult = 0.0
	# Wenig Leben: roter Rand
	var hp := h.hp
	h.hp = Heroes.max_hp(sim, h) * 0.12
	for i in 60: h.hp = Heroes.max_hp(sim, h) * 0.12; await process_frame
	check(o.blut.visible, "Bei wenig Leben wird der Rand rot")
	await bild("ui_%d_blut" % n)
	h.hp = hp
	for i in 120: await process_frame
	check(not o.blut.visible, "Geheilt: wieder klar")
	# Ansagen
	for e: Array in [["einheiten_frei", {}], ["held_tot", {"spieler": 0, "feld": Vector2i(50, 50)}], ["bau_verweigert", {"spieler": 0, "grund": "Nicht genug Gold"}]]:
		o.ansage.leere(); main.ui_msg.text = ""
		sim.event.emit(e[0], e[1])
		for i in 3: await process_frame
		check(o.mitte.visible and o.mitte.ansage.text == o.ansage.jetzt().text and main.ui_msg.text == "", "Oben in der Mitte: %s" % o.ansage.jetzt().text)
		await bild("ui_%d_ansage_%s" % [n, e[0]])
	await create_timer(Ansage.DAUER + 0.3).timeout
	check(o.mitte.visible and o.mitte.ansage.is_empty(), "Nach ein paar Sekunden ist sie weg, die Phase bleibt stehen")
	# Esc: Menue und Pause in einem
	main.open_menu()
	for i in 2: await process_frame
	sende(sim)
	check(sim.paused and sim.halting == [0], "Menue offen: Pause")
	if n > 1:
		sim.submit({"type": "pause", "an": true, "player": 1}); sim.flush()
	await bild("ui_%d_menue_pause" % n)
	main.menu.hide()
	for i in 2: await process_frame
	sende(sim)
	if n > 1:
		await bild("ui_%d_pause_anderer" % n)
		check(sim.paused and main.ui_pause.visible and "Spieler 2" in main.ui_pause.text, "Der andere ist noch im Menue: %s" % main.ui_pause.text.replace("\n", " "))
		sim.submit({"type": "pause", "an": false, "player": 1}); sim.flush()
	check(not sim.paused, "Alle Menues zu: es geht weiter")
	# Angriffsphase: bereit, zurueck, wieder bereit
	await bild("ui_%d_ziel" % n)
	check("Verteidigung" in o.mitte.daten[0].titel and "8 Kernen" in o.mitte.daten[0].text, "Banner: %s" % o.mitte.daten[0].text)
	konto.levels = {"artillerie": 3, "schnellfeuer": 1}
	konto.kerne = 3
	await bild("ui_%d_bereit" % n)
	check(knopf("bereit") != null and knopf("plus") != null and knopf("mini") != null, "Unten die Angriffsphase, das Upgrade im Baumenue, der Mini-Boss bleibt")
	konto.kerne = 0
	for k in 2: await process_frame
	check(knopf("bereit") != null and knopf("plus") == null and knopf("mini") != null, "Ohne Kerne Angriffsphase und Mini-Boss")
	if n > 1:
		for p in range(1, n): sim.eco.list[p].levels = {"frost": 3, "fallen": 1}
		sim.submit({"type": "einheiten_upgrade", "player": 1}); sende(sim)
		await klick(knopf("bereit")); sende(sim); await process_frame
		check(sim.eco.list[0].vote and knopf("zurueck") != null, "Bereit: %s" % o.naechstes.was[0].text)
		await klick(o.uhr.griff)
		await bild("ui_%d_warten" % n)
		await klick(knopf("zurueck")); sende(sim); await process_frame
		check(not sim.eco.list[0].vote and knopf("bereit") != null, "Zurueckgenommen")
		for p in range(1, n): sim.submit({"type": "einheiten_upgrade", "player": p})
		sende(sim)
		check(not sim.producing, "Es fehlt noch einer")
	await klick(knopf("bereit")); sende(sim)
	check(sim.producing, "Angriffsphase laeuft")
	# Einheiten statt Tuerme
	for k in 3: await process_frame
	konto.gold = 5000
	var steht := sim.parts.size()
	check(o.bau.da == ["mauer", "geschuetz", "artillerie", "schnellfeuer", "granatgatling"].filter(func(k: String) -> bool: return k in o.bau.da) and not "abreissen" in o.bau.da and o.naechstes.was.is_empty(), "Im Angriff ohne Abreissen, unten steht nichts an: %s" % [o.bau.da])
	await klick(o.bau.plaetze.geschuetz); sende(sim)
	await klick(o.bau.plaetze.geschuetz); sende(sim)
	check(sim.eco.stock(0, "geschuetz") == 2 and main.tool_name == "" and sim.parts.size() == steht, "Zwei Klicks kaufen zwei Schuetzen, nichts haengt an der Maus")
	await zeige(o.bau.plaetze.geschuetz)
	check(o.bau.info.visible and o.bau.info.daten.name == "Schütze" and o.bau.plaetze.geschuetz.daten.zahl == 2, "Infobox zeigt die Einheit")
	await bild("ui_%d_kaufen" % n)
	await klick(o.bau.plaetze.artillerie); sende(sim)
	for k in 2: await process_frame
	check(sim.eco.stock(0, "atomwerfer") == 1 and o.bau.offen == "artillerie", "Klick auf eine Linie kauft ihre beste Einheit und zeigt die Stufen")
	await klick(o.bau.spalte[0]); sende(sim)
	check(sim.eco.stock(0, "haubitze") == 1, "Eine kleinere Stufe geht auch")
	await zeige(o.bau.spalte[2])
	await bild("ui_%d_kaufen_stufen" % n)
	# Rechtsklick bestellt fuenf, ohne Gold warten sie, das Kreuz bestellt ab
	konto.gold = 0
	await klick_feld(o.bau.plaetze.geschuetz.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT); sende(sim)
	for k in 3: await process_frame
	check(sim.eco.ordered(0, "geschuetz") == 5 and o.bau.plaetze.geschuetz.daten.wartet == 5 and sim.eco.stock(0, "geschuetz") == 2, "Rechtsklick ohne Gold: fuenf warten")
	await bild("ui_%d_warten_einheiten" % n)
	await klick_feld(o.bau.plaetze.geschuetz.global_position + o.bau.plaetze.geschuetz._wartefeld().get_center()); sende(sim)
	for k in 3: await process_frame
	check(sim.eco.ordered(0, "geschuetz") == 0 and o.bau.plaetze.geschuetz.daten.wartet == 0, "Das kleine Kreuz bestellt sie ab")
	konto.gold = 3000
	o.bau.taste(1); sende(sim)
	check(sim.eco.stock(0, "mauer") == 1 and o.bau._nummer("artillerie") == 3, "Taste 1 kauft Kanonenfutter, die Linien behalten ihre Tasten")
	await weg()
	for i in 60: sim._spawn(i % 3, Vector2i(56, 40 + i % 25))
	for i in 20 * 12: sim.tick(); if i % 5 == 0: await process_frame
	if n > 2:
		sim.heroes.list[1].hp = -1
		sim.eco.list[n - 1].away = true
		sim.tick()
		main.team_rows[2].asked = 8.0
	if n == 1: await klick(o.uhr.griff)
	check(o.uhr.offen and o.uhr.gesamt[0] > 0.0, "Schaden: %s, DPS %s" % [o.uhr.gesamt, o.uhr.dps])
	var tower: EnemyBase.Building = sim.base.list[0]
	h.pos = tower.mid + Vector2(2, 2)
	for i in 20 * 8: h.hp = 400; sim.tick(); if i % 5 == 0: await process_frame
	main.focus = Vector3(tower.mid.x, 0, tower.mid.y); main.zoom = 34
	await bild("ui_%d_einnehmen" % n)
	for c: Vector2i in sim.parts: if sim.parts[c].kind == "geschuetz": main.select(c)
	await bild("ui_%d_auswahl" % n)
	main.dev_panel.show()
	await bild("ui_%d_f1" % n)
	main.dev_panel.hide()
	# Kasten fuer jedes Gebaeude gleich, das Ziel springt weiter
	var ort: Vector2i = main.selected
	var vorher: String = o.auswahl.daten.ziel
	await klick(o.auswahl.ziel); sende(sim); await process_frame
	check(o.auswahl.daten.ziel != vorher, "Ziel: %s statt %s" % [o.auswahl.daten.ziel, vorher])
	sim.eco.list[0].gold = 9000;
	await klick(o.auswahl.auf); sende(sim); await process_frame
	check(sim.parts[ort].kind == "sturmgeschuetz", "Aufgewertet zum Sturmgeschuetz")
	# Doppelklick: alle dieser Art
	var arten := sim.parts.values().filter(func(p: Dictionary) -> bool: return p.kind == "geschuetz" and p.player == 0).size()
	for c: Vector2i in sim.parts: if sim.parts[c].kind == "geschuetz": ort = c
	main.select(ort, true)
	for k in 2: await process_frame
	check(arten > 5 and main.gruppe.size() == arten and o.auswahl.daten.zahl == arten and main.group_boxes.multimesh.instance_count == arten - 1, "Doppelklick waehlt alle %d Geschuetze" % arten)
	await bild("ui_%d_gruppe" % n)
	await klick(o.auswahl.ziel); sende(sim); await process_frame
	var ziele := {}
	for c in main.gruppe: ziele[sim.parts[c].ziel] = true
	check(ziele.size() == 1, "Alle haben dasselbe neue Ziel")
	var kostet: float = sim.swap_cost(ort, "sturmgeschuetz", 0)
	sim.eco.list[0].gold = kostet * 3.5
	await klick(o.auswahl.auf); sende(sim); await process_frame
	check(sim.queue.marks.size() == arten - 3 and main.gruppe.size() == arten, "Drei gleich aufgewertet, %d vorgemerkt" % sim.queue.marks.size())
	for c: Vector2i in sim.queue.marks.keys(): sim.submit({"type": "vormerkung_weg", "cell": c, "player": 0})
	sim.tick()
	for c: Vector2i in sim.parts: if sim.parts[c].kind == "sturmgeschuetz": ort = c
	sim.paused = true         # sonst schiesst die vertauschte Mauer
	for k: String in ["mauer", "laser", "eisturm", "rotationsgeschuetz", "atomwerfer"]:
		sim.parts[ort].kind = k
		sim.parts[ort].ziel = cfg.bauteile[k].get("ziel", "")
		main.select(ort)
		await bild("ui_%d_kasten_%s" % [n, k])
		check(o.auswahl.size == Turmkasten.MASS, "Kasten %s gleich gross" % k)
	sim.parts[ort].kind = "sturmgeschuetz"
	sim.paused = false
	main.select(ort)
	await klick(o.auswahl.weg); sende(sim)
	check(not sim.parts.has(ort) or sim.parts[ort].leaving >= 0, "Abgerissen")
	# Berserker
	sim.submit({"type": "held_berserker"}); sim.tick()
	h.pos = Vector2(97, 50); main.focus = Vector3(97, 0, 50); main.zoom = 24
	for i in 25: await process_frame
	check(h.rage > 0.0 and o.held.e.aktiv > 0.0, "Berserker")
	await bild("ui_%d_berserker" % n)
	main.focus = Vector3(sim.base.list[2].mid.x, 0, sim.base.list[2].mid.y); main.zoom = 60
	await bild("ui_%d_base" % n)
	main.focus = Vector3(20, 0, 50); main.zoom = 45
	await bild("ui_%d_tunnel" % n)
	main.select(Vector2i(-1, -1))
	# Landung, Pause, Tuerme setzen, bereit
	sim.eco.list[n - 1].away = false
	h.state = Heroes.State.ALIVE; h.dock = Vector2i(-1, -1); h.pos = Vector2(140, 50)
	for i in 80: sim.units.spawn(sim, "schuetze", 40 + i % 20, 0, 145.0 + i % 30)
	main.hero_views[0].place(h)
	main.focus = Vector3(160, 0, 50); main.zoom = 60
	sim.submit({"type": "base_weg"})
	while sim.stage != Sim.Stage.WARN: sim.tick()
	check(sim.boss() < 0, "Warnung")
	for i in 80:
		if sim.stage_left > 0.35: sim.tick()
		await process_frame
	await bild("ui_%d_sturz" % n)
	while sim.stage == Sim.Stage.WARN: sim.tick()
	for i in 9: await process_frame
	await bild("ui_%d_landung_1" % n)
	check(h.state == Heroes.State.FLYING and main.hero_views[0].position.x > 80, "Der Held fliegt zurueck")
	# Bis zur Mitte des Flugs. Allein laeuft das Spiel von selbst, im Mehrspieler fehlen hier die anderen.
	var bilder := 0
	while h.timer > h.fly_s * 0.5 and h.state == Heroes.State.FLYING:
		bilder += 1
		if n > 1 and bilder % 3 == 0: sim.tick()
		await process_frame
	check(main.hero_views[0].position.y > 5.0 and absf(main.focus.x - main.hero_views[0].position.x) < 12.0, "Im hohen Bogen, die Kamera fliegt mit (%.1f m hoch)" % main.hero_views[0].position.y)
	await bild("ui_%d_landung_2" % n)
	while h.state == Heroes.State.FLYING: sim.tick(); await process_frame
	for i in 60: await process_frame
	check(h.state == Heroes.State.DOCKED, "Gelandet im Turm")
	await bild("ui_%d_pause_boss" % n)
	check(sim.stage == Sim.Stage.BUILD and main.focus.x < 60, "Die Kamera ist beim Maze")
	check(knopf("bereit") != null and "5 T" in o.naechstes.was[0].text, "Bereit-Knopf: %s" % o.naechstes.was[0].text)
	konto.gold = 0
	await klick(o.bau.plaetze.artillerie)
	check(main.tool_name == "haubitze" and o.bau.plaetze.artillerie.daten.zahl == 2 and o.bau.plaetze.artillerie.daten.preis == 0.0, "Der gekaufte Turm haengt an der Maus und kostet nichts")
	await bild("ui_%d_setzen" % n)
	sim.submit({"type": "bauen", "kind": "atomwerfer", "cell": Vector2i(46, 40), "player": 0}); sim.tick()
	check(sim.parts.has(Vector2i(46, 40)) and sim.eco.stock_left(0) == 4, "Gesetzt")
	main.set_tool("")
	for p in range(1, n): sim.submit({"type": "einheiten_upgrade", "player": p})
	sende(sim)
	await klick(knopf("bereit")); sende(sim)
	check(sim.stage == Sim.Stage.BOSS, "Alle bereit: der Boss laeuft los")
	for i in 20 * 25:
		if sim.boss() >= 0 and sim.e_cx[sim.boss()] < 70: break
		sim.tick()
		if i % 5 == 0: await process_frame
	check(sim.boss() >= 0 and sim.e_cx[sim.boss()] < 70, "Boss ist am Maze (x = %d)" % sim.e_cx[sim.boss()])
	main.focus = Vector3(55, 0, 50); main.zoom = 45
	await bild("ui_%d_boss" % n)
	main.open_menu()
	await bild("ui_%d_menue" % n)
	print("\n", "ALLE TESTS OK" if fehler == 0 else "%d FEHLER" % fehler)
	quit(fehler)
