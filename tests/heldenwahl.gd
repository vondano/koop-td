extends "res://tests/steuerung.gd"
## Heldenwahl und die Faehigkeiten aller Helden mit echten Klicks und Tasten. Aufruf: -- <Ordner>

func klick(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	await mouse(p)
	await button(MOUSE_BUTTON_LEFT, true, p)
	await button(MOUSE_BUTTON_LEFT, false, p)
	await wait(300)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.own_cfg = GameConfig.load_defaults()
	main.own_cfg.ansicht.schatten = 0
	main.own_cfg.ansicht.rand_tempo = 0.0
	main.menu.set_controls("maus")
	print("--- Allein")
	main.restart()
	await wait(300)
	var w: Heldenwahl = main.wahl
	var sim: Sim = main.sim
	check(w.is_visible_in_tree() and not main.hud.visible and sim.selecting, "Vor der Runde steht die Heldenwahl, das HUD ist weg")
	check(w.fertig.disabled and w.karten.size() == 6 and w.karten.all(func(k: Heldenwahl.Karte) -> bool: return not k.disabled), "Sechs Helden zur Wahl, Bestaetigen gesperrt")
	await wait(500)
	check(sim.time == 0.0, "Die Zeit steht")
	await klick(w.karten[1])
	check(main.hero().wahl == "ghost" and not main.hero().fest and sim.selecting and not w.fertig.disabled, "Klick waehlt nur vor")
	await tap_key(KEY_4); await frames(6)
	check(main.hero().wahl == "supporter", "Taste 4 waehlt den vierten")
	await tap_key(KEY_5); await frames(6)
	check(main.hero().wahl == "tank", "Taste 5 waehlt den Tank")
	await tap_key(KEY_6); await frames(6)
	check(main.hero().wahl == "magier", "Taste 6 waehlt den Magier")
	await tap_key(KEY_4); await frames(6)
	await tap_key(KEY_ESCAPE)
	check(main.menu.visible, "Esc oeffnet das Menue")
	await tap_key(KEY_ESCAPE)
	check(not main.menu.visible and w.is_visible_in_tree(), "und wieder zurueck zur Auswahl")
	await klick(w.fertig)
	check(not sim.selecting and main.hero().art == "supporter" and not w.visible and main.hud.visible, "Bestaetigen startet die Runde mit dem Supporter")
	await wait(500)
	check(sim.time > 0.0, "Die Zeit laeuft")
	print("--- Zu dritt")
	main.netz.names.assign(["Carlo", "Anna", "Ben"])
	main.netz.mode = Netz.Mode.HOST
	var c: Dictionary = main.own_cfg.duplicate(true)
	c.spiel.spieler = 3
	sim = Sim.new(c, 7, 3)
	main._begin(sim, true)
	sim.submit({"type": "held_wahl", "held": "ghost", "player": 0}); sim.submit({"type": "held_wahl", "held": "ghost", "player": 1})
	sim.submit({"type": "held_fest", "an": true, "player": 1}); sim.submit({"type": "held_fest", "an": true, "player": 0}); sim.tick()
	await frames(4)
	check(w._wer("ghost") == [[0, "Carlo", true], [1, "Anna", true]], "Beide stehen auf derselben Karte")
	check(w.fertig.text == "Doch noch ändern", "Bestaetigt laesst sich zuruecknehmen")
	sim.submit({"type": "held_fest", "an": false, "player": 0}); sim.tick()
	await frames(4)
	check(w._wer("ghost")[0][2] == false and sim.selecting, "Zurueckgenommen, die anderen sehen es")
	main.netz.names.assign(["Carlo"])
	main.netz.mode = Netz.Mode.OFF
	print("--- Faehigkeiten")
	for art: String in ["soldat", "ghost", "nahkaempfer", "supporter", "tank", "magier"]:
		main.auto_held = art
		main.restart()
		await frames(8)
		sim = main.sim
		var h: Heroes.Hero = main.hero()
		check(h.art == art and h.ready(), "%s ist im Spiel" % art)
		sim.spawning = false
		sim.submit({"type": "gegner", "anzahl": 30}); sim.tick()
		main.focus = Vector3(h.pos.x, 0, h.pos.y)
		await frames(3)
		await mouse(spot(h.pos.x + 3.0, h.pos.y + 2.0))
		var voll := h.bombs
		await tap_key(KEY_Q); await frames(8)
		check(h.bombs < voll, "%s: Q" % art)
		await tap_key(KEY_E); await frames(8)
		check(h.cd_rage > 0.0 or h.rage > 0.0 or h.mag > 0, "%s: E" % art)
		await wait(700)
		await tap_key(KEY_R); await frames(8)
		check(h.cd_ult > 0.0 or h.ult > 0.0, "%s: R" % art)
		await wait(400)
	# Tank: im Turm und im Kampf andere Faehigkeiten und Symbole
	main.auto_held = "tank"
	main.restart()
	await frames(8)
	var tank: Heroes.Hero = main.hero()
	var block: Heldblock = main.ober.held
	check(block.e.symbol == UiTeile.bild("magnetfeld.svg") and block.r.symbol == UiTeile.bild("energiewand.svg") and "Magnetfeld" in block.e.tooltip_text, "Im Turm stehen Magnetfeld und Energiewand unten links")
	main.focus = Vector3(tank.pos.x, 0, tank.pos.y)
	await frames(3)
	await mouse(spot(tank.pos.x + 5.0, tank.pos.y))
	main.go_ultimate()
	await frames(4)
	check(main.aiming and main.hero_fx._waende.any(func(n: MeshInstance3D) -> bool: return n.visible), "Beim Zielen ist die Wand zu sehen")
	main.aiming = false
	main.sim.submit({"type": "produktion", "an": true}); main.sim.tick()
	await wait(2600)
	check(tank.state == Heroes.State.ALIVE and block.e.symbol == UiTeile.bild("schild.svg") and block.r.symbol == UiTeile.bild("kuppel.svg"), "Im Kampf Schild und Kuppel")
	main.go_ultimate()
	await frames(8)
	check(not main.aiming and main.sim.heroes.kunst.domes.size() == 1, "Die Kuppel kommt ohne Zielen")
	# R als Kachel: der Ghost zielt erst, Rechtsklick bricht ab
	main.auto_held = "ghost"
	main.restart()
	await wait(300)
	main.go_ultimate()
	check(main.aiming and main.hero().cd_ult <= 0.0, "Kachel R zielt erst")
	await right(spot(main.hero().pos.x + 3, main.hero().pos.y))
	check(not main.aiming and main.hero().cd_ult <= 0.0, "Rechtsklick bricht das Zielen ab")
	main.go_ultimate()
	var ziel := spot(main.hero().pos.x + 3, main.hero().pos.y)
	await mouse(ziel); await button(MOUSE_BUTTON_LEFT, true, ziel); await button(MOUSE_BUTTON_LEFT, false, ziel)
	await wait(300)
	check(main.hero().ult > 0.0 and main.sim.heroes.kunst.nukes.size() == 1, "Klick ins Feld wirft die Bombe")
	print("ALLES OK" if bad == 0 else "%d FEHLER" % bad)
	quit(bad)
