extends "res://tests/blick.gd"
## Prueft und zeigt, was seit 0.31 neu in der Ansicht ist: Kamera drehen, Vollbild, Ziellinie, Zielwahl im Turm, Alt,
## Doppelklick, viele schwere Einschlaege. Aufruf mit --fixed-fps 60: -- <Ordner> [kamera] [schuss] [alt] [knall] [plus] [neu]
var fehler := 0

func check(ok: bool, was: String) -> void:
	print(("ok    " if ok else "FEHLER ") + was)
	if not ok: fehler += 1

func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await frames(6)
	for n in a.slice(1) if a.size() > 1 else ["kamera", "schuss", "alt", "knall", "plus", "neu"]: await call("pruef_" + n)
	print("\n", "ALLE TESTS OK" if fehler == 0 else "%d FEHLER" % fehler)
	quit(fehler)

func maus(p: Vector2, knopf := MOUSE_BUTTON_NONE, an := true, doppelt := false, weg := Vector2.ZERO, haelt := 0) -> void:
	p = root.get_final_transform() * p
	if haelt == 0: Input.warp_mouse(p)           # auch der echte Zeiger, sonst meldet das Fenster den alten Ort dazwischen
	await frames(2)
	if knopf == MOUSE_BUTTON_NONE:
		var m := InputEventMouseMotion.new()
		m.position = p; m.global_position = p; m.relative = root.get_final_transform().get_scale() * weg; m.button_mask = haelt
		Input.parse_input_event(m)
	else:
		var b := InputEventMouseButton.new()
		b.position = p; b.global_position = p
		b.button_index = knopf; b.pressed = an; b.double_click = doppelt
		Input.parse_input_event(b)
	await frames(2)

func taste(k: Key, an := true) -> void:
	var e := InputEventKey.new()
	e.keycode = k; e.physical_keycode = k; e.pressed = an
	Input.parse_input_event(e)
	await frames(2)

func spiel(art := "soldat", spieler := 1) -> Sim:
	var sim := Sim.new(main.own_cfg, 7, spieler)
	for p in spieler:
		sim.eco.list[p].gold = 90000
		sim.heroes.list[p].art = art
	sim.spawning = false
	main._begin(sim, true)
	return sim

func feind(sim: Sim, art: int, c: Vector2i, leben := 1e6) -> int:
	sim._spawn(art, c)
	var i := sim.count - 1
	sim.e_hp[i] = leben; sim.e_max[i] = 1e6; sim.e_speed[i] = 0.0
	return sim.e_id[i]

func schirm(x: float, y: float, z: float) -> Vector2:
	return main.cam.unproject_position(Vector3(x, y, z))

func pruef_kamera() -> void:
	check(main.menu.visible and main.menu._fullscreen.text == "Vollbild (F11)", "Hauptmenue: Knopf fuer Vollbild")
	await shot("menue")
	await taste(KEY_F11)
	check(root.mode == Window.MODE_FULLSCREEN and main.menu._fullscreen.text == "Fenster (F11)", "F11 geht im Hauptmenue, der Knopf passt sich an")
	main.menu._fullscreen.pressed.emit()
	await frames(2)
	check(root.mode == Window.MODE_WINDOWED, "Der Knopf schaltet zurueck")
	var sim := spiel()
	maze(sim, ["geschuetz", "haubitze"])
	ziel(38, 50, 30)
	await frames(20)
	var m := Vector2(800, 400)
	var vorher: Vector3 = main.focus
	await maus(m); await maus(m, MOUSE_BUTTON_MIDDLE)
	for i in 10: await maus(m + Vector2(12 * i, 0), MOUSE_BUTTON_NONE, true, false, Vector2(12, 0), MOUSE_BUTTON_MASK_MIDDLE)
	check(absf(main.dreh + 0.72) < 0.05 and main.focus.distance_to(vorher) < 0.01, "Mausrad halten dreht um die Bildmitte (%.2f)" % main.dreh)
	await maus(m, MOUSE_BUTTON_MIDDLE, false)
	var blick: Vector3 = -main.cam.global_basis.z
	await taste(KEY_UP); await frames(20); await taste(KEY_UP, false)
	var weg: Vector3 = main.focus - vorher
	check(weg.length() > 1.0 and Vector2(weg.x, weg.z).normalized().dot(Vector2(blick.x, blick.z).normalized()) > 0.99, "Pfeil hoch geht dorthin, wohin man schaut")
	main.hero_views[0]._hurt_seen = 0.0
	sim.heroes.list[0].hp *= 0.5
	feind(sim, 1, Vector2i(38, 50))
	ziel(38, 50, 30)
	await frames(10)
	await shot("gedreht")
	main.dreh = PI / 2
	ziel(20, 50, 16)
	await frames(10)
	await shot("gedreht_nah")
	await maus(m, MOUSE_BUTTON_MIDDLE, true, true); await maus(m, MOUSE_BUTTON_MIDDLE, false)
	await frames(60)
	check(main.dreh == 0.0, "Doppelklick aufs Mausrad stellt gerade")
	# Laufen mit WASD folgt dem Bild
	sim.anchored = false
	main.menu._saved.steuerung = "wasd"
	main.dreh = PI / 2
	await taste(KEY_W); await frames(2)
	check(main.steered.distance_to(Vector2(-1, 0)) < 0.1, "WASD laeuft, wie man es sieht %s" % main.steered)
	await taste(KEY_W, false)
	main.menu._saved.steuerung = "maus"
	main.dreh = 0.0
	ziel(38, 50, 20)
	await frames(10)
	await shot("heldenturm")
	# Doppelklick auf einen Turm
	var ort := Vector2i(-1, -1)
	for c: Vector2i in sim.parts: if sim.parts[c].kind == "geschuetz" and (ort.x < 0 or Vector2(c).distance_to(Vector2(38, 48)) < Vector2(ort).distance_to(Vector2(38, 48))): ort = c
	var p := schirm(ort.x + 0.5, main.hoehen.geschuetz, ort.y + 0.5)
	await maus(p); await maus(p, MOUSE_BUTTON_LEFT); await maus(p, MOUSE_BUTTON_LEFT, false)
	check(main.selected == ort and main.gruppe.is_empty(), "Ein Klick waehlt einen Turm")
	await maus(p, MOUSE_BUTTON_LEFT, true, true); await maus(p, MOUSE_BUTTON_LEFT, false)
	var alle := sim.parts.values().filter(func(t: Dictionary) -> bool: return t.kind == "geschuetz").size()
	check(main.gruppe.size() == alle and alle > 10, "Doppelklick waehlt alle %d" % alle)
	ziel(38, 50, 40)
	await frames(10)
	await shot("doppelklick")

func pruef_schuss() -> void:
	var sim := spiel("ghost")
	sim.eco.list[0].gold = 90000
	maze(sim, ["geschuetz"])
	for i in 60: sim.tick()
	var h: Heroes.Hero = sim.heroes.list[0]
	h.cool = 1e9
	for c: Vector2i in sim.parts: sim.parts[c].leaving = -1
	var ids := []
	for i in 6: ids.append(feind(sim, 1, h.dock + Vector2i(3 + 3 * i, 1)))
	sim.paused = true
	ziel(h.pos.x + 9, 50, 26)
	await frames(10)
	var p := schirm(h.pos.x + 10, 0.0, h.pos.y + 1.0)
	await maus(p)
	await taste(KEY_Q)
	await frames(5)
	check(main.aiming and main.hero_fx._linien.size() == 1 and main.hero_fx._linien[0].visible and is_equal_approx(main.hero_fx._linien[0].scale.x, Heroes.area_range(sim, h)), "Beim Halten von Q liegt die Bahn ueber die ganze Reichweite")
	await shot("ziellinie")
	sim.paused = false
	await taste(KEY_Q, false)
	await frames(14)
	check(sim.heroes.kunst.balls.size() == 1 and sim.heroes.kunst.balls[0].wait > 0.0 and main.hero_fx._linien[0].visible, "Bis zum Schuss bleibt sie stehen")
	await shot("ziellinie_warten")
	await frames(60)
	check(not main.hero_fx._linien[0].visible, "Mit dem Schuss ist sie weg")
	await shot("kugel")
	# Zielwahl im Turm
	await frames(120)
	h.cool = 0.0
	var i := sim.e_id.find(ids[3])
	p = schirm(sim.e_cx[i], 0.0, sim.e_cy[i])
	await maus(p)
	await frames(6)
	check(main._order().art == "angriff", "Im Turm: Fadenkreuz ueber dem Gegner")
	await maus(p, MOUSE_BUTTON_RIGHT); await maus(p, MOUSE_BUTTON_RIGHT, false)
	await frames(6)
	check(h.foe_id == ids[3] and h.state == Heroes.State.DOCKED, "Rechtsklick waehlt ihn, der Held bleibt im Turm")
	await shot("ziel_im_turm")
	main.select(h.dock)
	await frames(3)
	check(main.ober.auswahl.daten.ziel == "nächster Gegner" and not main.ober.auswahl.ziel.disabled, "Am Heldenturm steht das Ziel und laesst sich aendern")
	main._next_target()
	await frames(6)
	check(sim.parts[h.dock].ziel == "vorne" and main.ober.auswahl.daten.ziel == "vorderster Gegner", "Umgestellt")
	await shot("turm_ziel")

func pruef_alt() -> void:
	var sim := spiel()
	sim.eco.list[0].levels = {"strahl": 3, "artillerie": 2}
	maze(sim, ["laser", "geschuetz", "eisturm", "haubitze"])
	for i in 60: feind(sim, i % 3, sim.grid.route()[(i * 5) % sim.grid.route().size()], 1e6 * (0.1 + 0.9 * (i % 7) / 6.0))
	ziel(38, 50, 30)
	await frames(60)
	check(not main.mehr and not main.alt_view.visible, "Ohne Alt wie bisher")
	await shot("alt_ohne")
	root.grab_focus()
	await frames(2)
	await taste(KEY_ALT); await taste(KEY_ALT, false)
	await frames(70)
	check(main.mehr and main.alt_view.visible and main.alt_view._balken.multimesh.visible_instance_count >= 50, "Alt gedrueckt und losgelassen: Jeder Gegner hat einen Balken")
	check(main.numbers._live.size() > 10, "Dazu Zahlen zu jedem Treffer (%d)" % main.numbers._live.size())
	await shot("alt_mit")
	await taste(KEY_ALT); await taste(KEY_ALT, false)
	await frames(3)
	check(not main.alt_view.visible and not sim.show_hits and sim.all_hits.is_empty(), "Noch einmal: wieder weg")

func pruef_knall() -> void:
	var sim := spiel()
	for i in 200: sim.tick()
	sim.paused = false
	ziel(45, 50, 34)
	var knall := func(art: String, at: Vector2) -> void:
		var k: Dictionary = sim.cfg.bauteile[art]
		sim.tuerme.fx.append({"art": "knall", "kind": art, "nach": at, "r": k.flaeche, "atom": k.has("atom"), "schlag": k.has("schlag")})
	await frames(200)
	knall.call("atomwerfer", Vector2(36, 50)); knall.call("bunkerbrecher", Vector2(54, 50))
	await frames(16)
	await shot("knall_beide")
	await frames(400)
	knall.call("atomwerfer", Vector2(45, 50)); await frames(4)
	var einer: float = main.tower_fx.shake
	await frames(500)
	# 25 Atombombenwerfer: gut zwei Einschlaege je Sekunde, eine Weile lang
	var summe := 0.0
	var n := 0
	for i in 30:
		knall.call("atomwerfer", Vector2(35 + (i * 7) % 20, 42 + (i * 5) % 16))
		for k in 28:
			await frames(1)
			if i > 12:
				summe += main.tower_fx.shake
				n += 1
	check(einer > 0.35 and summe / n < 0.12, "Einer wackelt kraeftig (%.2f), viele zusammen kaum noch (im Mittel %.2f)" % [einer, summe / n])
	await shot("knall_viele")
	await frames(900)
	knall.call("atomwerfer", Vector2(45, 50)); await frames(4)
	check(absf(main.tower_fx.shake - einer) < 0.08, "Nach einer Pause wieder voll (%.2f)" % main.tower_fx.shake)

func pruef_plus() -> void:
	var sim := spiel()
	maze(sim, ["geschuetz"])
	ziel(38, 50, 40)
	var a := sim.eco.list[0]
	await maus(Vector2(700, 300))
	await frames(20)
	check(not "plus" in main.ober.bau.da, "Ohne Kerne kein Plus")
	a.kerne = 1
	await frames(24)
	check("plus" in main.ober.bau.da and main.ober.bau.ruf.visible, "Ein Kern: Plus und Rahmen")
	await shot("plus_1")
	await frames(12)
	await shot("plus_2")
	await frames(10)
	await shot("plus_3")
	await frames(60)
	check(not main.ober.bau.ruf.visible, "Der Rahmen ist angekommen")
	await taste(KEY_G); await frames(4)
	check(main.ober.bau.offen == Baumenue.WAHL, "G oeffnet die Auswahl")
	await shot("plus_auswahl")
	main.ober.bau.schliesse()
	# Angriff mit leerem Beutel
	a.levels = {"artillerie": 3, "frost": 3, "strahl": 3}
	a.synergien = ["kaeltebombe"] as Array[String]
	a.kerne = 0
	sim.submit({"type": "produktion", "an": true})
	await frames(300)
	a.gold = 260
	for i in 3: main.ober.bau._viele("geschuetz")
	main.ober.bau._viele("mauer")
	await frames(20)
	check(sim.eco.ordered(0, "geschuetz") > 8 and main.ober.bau.plaetze.geschuetz.daten.wartet == sim.eco.ordered(0, "geschuetz"), "Fuenfzehn bestellt, %d warten" % sim.eco.ordered(0, "geschuetz"))
	await shot("bestellt")
	# Unten bleibt der Knopf am Rand, solange Platz ist
	var n: Naechstes = main.ober.naechstes
	sim = spiel()
	sim.eco.list[0].levels = {"artillerie": 3, "frost": 3, "strahl": 3}
	await frames(10)
	check(n.unten and n.knoepfe[0].visible and is_equal_approx(n.knoepfe[0].get_global_rect().end.y, main.ober.size.y), "Der Knopf sitzt ganz unten")
	await shot("unten")
	sim.eco.list[0].synergien = ["kaeltebombe", "bunkerbrecher"] as Array[String]
	main.own_cfg.schalter.arbeiter = 1
	main.cfg.schalter.arbeiter = 1
	await frames(10)
	var r: Rect2 = n.knoepfe[0].get_global_rect()
	check(not n.unten and r.end.y <= main.ober.size.y - Baumenue.HOCH, "Ist kein Platz, springt er darueber")
	await shot("oben")


## Seit 0.33: Bereit, Balken und Kaertchen an der Minimap, Aufwerten der ganzen Linie, markierter Gegner, Explosion
func pruef_neu() -> void:
	var sim := Sim.new(main.own_cfg, 7, 1)
	sim.eco.list[0].gold = 90000
	sim.heroes.list[0].art = "soldat"
	main._begin(sim, true)
	var ober: Oberflaeche = main.ober
	await frames(20)
	check(sim.waiting and ober.naechstes.was.size() == 1 and ober.naechstes.was[0].titel == "Bereit", "Am Anfang nur der Knopf Bereit")
	check(ober.minis.karten.size() == 1 and ober.minis.karten[0].kommt, "Der erste Mini-Boss steht schon da")
	await shot("neu_anfang")
	maze(sim, ["geschuetz"])
	main.send({"type": "einheiten_upgrade", "an": true})
	await frames(10)
	check(not sim.waiting, "Bereit: Es laeuft")
	for i in 20 * 75: sim.tick()
	sim.minis.call_one(sim, 0); sim.minis.call_one(sim, 0)
	for i in 20 * 6: sim.tick()
	ziel(38, 50, 40)
	await frames(60)
	check(ober.minis.karten.size() >= 3 and ober.minis.karten[0].kommt and not ober.minis.karten[1].kommt, "Zwei Gerufene ueber dem naechsten")
	await shot("neu_maze")
	# Klick auf ein Kaertchen
	var k: Control = ober.minis.karten[1]
	var kp := k.get_global_rect().get_center()
	await maus(kp); await maus(kp, MOUSE_BUTTON_LEFT); await maus(kp, MOUSE_BUTTON_LEFT, false)
	var gi := sim.e_id.find(ober.minis.karten[1].gegner)
	check(gi >= 0 and Vector2(main.focus.x, main.focus.z).distance_to(Vector2(sim.e_cx[gi], sim.e_cy[gi])) < 5.0, "Klick springt zum Mini-Boss")
	# Alle aufwerten
	sim.eco.list[0].levels = {"schnellfeuer": 2}
	main.set_tool("rotationsgeschuetz")
	sim.eco.list[0].gold = 9000
	ziel(38, 50, 30)
	await frames(10)
	check(ober.bau.heben.visible, "Knopf Alle aufwerten: %s" % ober.bau.heben.daten)
	await shot("neu_aufwerten")
	await taste(KEY_H); await taste(KEY_H, false)
	await frames(10)
	var oben := sim.parts.values().filter(func(p: Dictionary) -> bool: return p.kind == "rotationsgeschuetz").size()
	check(oben > 10 and not ober.bau.heben.visible, "Taste H: %d aufgewertet, %d vorgemerkt" % [oben, sim.queue.marks.size()])
	main.set_tool("")
	# Doppelter Rechtsklick
	sim.spawning = false
	while sim.count > 0: sim._remove(sim.count - 1)
	var a := feind(sim, 2, Vector2i(34, 50)); var b := feind(sim, 2, Vector2i(42, 50))
	ziel(38, 50, 20)
	await frames(20)
	for id: int in [a, b]:
		var i := sim.e_id.find(id)
		var p := schirm(sim.e_cx[i], 0.8, sim.e_cy[i])
		await maus(p); await maus(p, MOUSE_BUTTON_RIGHT); await maus(p, MOUSE_BUTTON_RIGHT, false)
		await maus(p, MOUSE_BUTTON_RIGHT, true, true); await maus(p, MOUSE_BUTTON_RIGHT, false)
		await frames(10)
		check(sim.focus[0] == id, "Doppelter Rechtsklick markiert ihn fuer alle Tuerme")
	await frames(20)
	await shot("neu_markiert")
	# Explosion
	while sim.count > 0: sim._remove(sim.count - 1)
	var weg := sim.grid.route()
	for i in 120: feind(sim, [0, 1, 4, 5][i % 4], weg[(i * 3) % weg.size()], 100.0)
	ziel(45, 50, 60)
	await frames(30)
	main.send({"type": "produktion", "an": true})
	for n in 4:
		await frames(9 if n < 3 else 40)
		await shot("neu_explosion_%d" % n)
	check(sim.producing and range(sim.count).all(func(i: int) -> bool: return sim.e_cx[i] > 70.0), "Die Explosion hat das Maze leergefegt")
	await frames(60 * 12)
	ziel(120, 50, 60)
	await frames(20)
	check(ober.naechstes.was.is_empty(), "Im Angriff kein Knopf")
	await shot("neu_angriff")
	await _arten(sim)

## Alle Arten nebeneinander
func pruef_arten() -> void:
	await _arten(spiel())

func _arten(sim: Sim) -> void:
	main.fog.hide()
	while sim.count > 0: sim._remove(sim.count - 1)
	sim.units.clear()
	sim.paused = true
	for i in 6: if sim.types[i].has("anzahl"): for r in 2: feind(sim, i, Vector2i(108 + 3 * i, 48 + 4 * r))
	main._day = 1.0
	Regler.tag = 1.0
	Regler.mische()
	main.grafik.regler_an()
	ziel(116, 50, 12)
	await frames(3)
	main.fog.hide()
	main.set_process(false)
	main.ober.hide()
	main.grafik.draw_enemies()
	main.grafik.draw_own()
	await shot("neu_arten")
	main.set_process(true)
	main.ober.show()
