class_name Oberflaeche
extends Control
## Alles, was waehrend der Runde ueber dem Spielfeld liegt. Liest nur und ruft fuer Eingaben Funktionen der Ansicht auf.
## Aufteilung fuer 1600 x 900, groessere Fenster skaliert Godot. Alle Platten sitzen buendig am Rand:
##   oben links Uhr und Schaden (uhr.gd)   oben Mitte Phase, Boss, Ansagen, nur zum Lesen   oben rechts Tempo, Kerne, Gold, Mitspieler (team.gd)
##   unten links Minimap (minikarte.gd) und Held (heldblock.gd)   unten Mitte, was als Naechstes ansteht (naechstes.gd)   unten rechts Baumenue (baumenue.gd)

var v: Node                         # view/main.gd
var uhr: Uhr
var team: Team
var mitte: Team.Mitte
var held: Heldblock
var bau: Baumenue
var karte: Minikarte                # ueber dem Heldblock, mit dem Balken fuer Maze oder Front
var minis: MiniKarten               # Kaertchen der Mini-Bosse, darueber
var naechstes: Naechstes
var blut: Blutrand
var kleines: Label                  # Tempo, Ping, bei F1 auch Bilder/s
var ansage := Ansage.new()          # was oben in der Mitte gemeldet wird
var meldung: Label
var auswahl: Turmkasten             # ausgewaehlter Turm, oben auf dem Baumenue


## Schrift und Aussehen fuer alle Fenster, auch Menue, Karten und Optionen
static func thema() -> Theme:
	var th := Theme.new()
	th.default_font = UiTeile.schrift()
	th.default_font_size = 20
	var fenster := _kasten(Color("2a2d2f"), 12, 12)
	fenster.border_color = Color("101112")
	fenster.set_border_width_all(2)
	fenster.shadow_color = Color(0, 0, 0, 0.45)
	fenster.shadow_size = 9
	th.set_stylebox("panel", "PanelContainer", fenster)
	for s: Array in [["normal", "4a4e50"], ["hover", "5b6062"], ["pressed", "8b6f24"], ["hover_pressed", "a08030"], ["disabled", "313436"]]:
		var b := _kasten(Color(s[1]), 8, 10)
		b.border_color = Color("101112")
		b.set_border_width_all(1)
		th.set_stylebox(s[0], "Button", b)
	th.set_color("font_color", "Button", UiTeile.HELL)
	th.set_color("font_disabled_color", "Button", Color("85827b"))
	var tipp := _kasten(Color("141516f2"), 6, 8)
	th.set_stylebox("panel", "TooltipPanel", tipp)
	th.set_color("font_color", "TooltipLabel", UiTeile.HELL)
	th.set_font_size("font_size", "TooltipLabel", 18)
	return th


static func _kasten(c: Color, radius: int, innen: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(innen)
	return b


func setup(ansicht: Node) -> void:
	v = ansicht
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	blut = Blutrand.new()
	add_child(blut)
	kleines = _wort(17, 5)
	meldung = _wort(19, 5)
	mitte = Team.Mitte.new()
	add_child(mitte)
	mitte.haenge(PRESET_CENTER_TOP)
	mitte.hide()
	uhr = Uhr.new()
	team = Team.new()
	held = Heldblock.new()
	bau = Baumenue.new()
	karte = Minikarte.new()
	for c: Guss in [uhr, team, karte, held, bau]:
		add_child(c)
		c.setup(v)
	minis = MiniKarten.new()
	add_child(minis)
	minis.setup(v)
	naechstes = Naechstes.new()
	add_child(naechstes)
	naechstes.setup(v)
	move_child(bau, -1)              # seine Auswahl liegt ueber den Knoepfen in der Mitte
	move_child(meldung, -1)
	kleines.position = Vector2(Uhr.BREIT + 14, 12)
	meldung.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	meldung.grow_vertical = GROW_DIRECTION_BEGIN
	meldung.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meldung.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	meldung.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	auswahl = bau.auswahl


func _wort(groesse: int, rand: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UiTeile.schrift(true))
	l.add_theme_font_size_override("font_size", groesse)
	l.add_theme_color_override("font_color", UiTeile.HELL)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", rand)
	l.add_theme_constant_override("line_spacing", -2)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## Neue Runde oder neuer Stand vom Host
func neue_runde() -> void:
	for c: Guss in [uhr, team, held, bau]: c.neue_runde()
	minis.leere()
	ansage.leere()


# --- Jedes Bild --------------------------------------------------------------

func aktualisieren(delta: float) -> void:
	v._fill_select()
	uhr.aktualisieren()
	team.aktualisieren(delta)
	held.aktualisieren()
	karte.aktualisieren(Baumenue.HOCH if held.zu else Heldblock.OFFEN, delta)
	minis.aktualisieren(size.y - karte.hoch, Uhr.HOCH + Uhr.GRIFF + 12.0, delta)
	bau.aktualisieren(team.unten() + 10.0)
	naechstes.aktualisieren()
	var h: Heroes.Hero = v.hero()
	blut.aktualisieren(h.hp / Heroes.max_hp(v.sim, h), h.present() and not v.sim.ended(), delta)
	ansage.schritt(0.0 if v.sim.paused else delta)
	mitte.setze(_was_zaehlt(), ansage.jetzt())
	_kleines()
	_meldung()


## Warum etwas nicht geht, steht unten zwischen den Bloecken, bei offener Spalte darueber.
func _meldung() -> void:
	var schmal := (size.x - Heldblock.BREIT * 2.0 - 20.0) / 2.0
	var hoch := naechstes.hoch() + 6.0
	if bau.offen == Baumenue.WAHL: hoch += Baumenue.REIHE
	for p in bau.spalte: if p.visible and size.x / 2.0 + p.position.x - Baumenue.Infobox.MASS.x - 20.0 < schmal: hoch = maxf(hoch, 24.0 - p.position.y)
	meldung.offset_left = size.x / 2.0 - schmal
	meldung.offset_right = -meldung.offset_left
	meldung.offset_bottom = -hoch
	meldung.offset_top = -hoch


## Banner oben: erst die Phase, dann der Boss. Nur Auskunft, angeklickt wird unten in der Mitte.
func _was_zaehlt() -> Array[Dictionary]:
	var sim: Sim = v.sim
	var akt := "Akt %d   " % sim.act
	if sim.ended(): return [{"titel": "Gewonnen" if sim.won else "Verloren", "wert": 1.0, "farbe": UiTeile.GRUEN if sim.won else UiTeile.ROT}]
	match sim.stage:
		Sim.Stage.CARDS: return [{"titel": akt + "Geschafft", "wert": 1.0, "farbe": UiTeile.GOLD}]
		Sim.Stage.WARN: return [{"titel": akt + "Boss landet in %d s" % ceili(sim.stage_left), "wert": sim.stage_left / maxf(1.0, v.cfg.base.boss_warnung_s), "farbe": Color("d0483a")}]
		Sim.Stage.BUILD, Sim.Stage.BOSS:
			var b := sim.boss()
			if b < 0: return [{"titel": akt + "Bosskampf", "wert": 0.0, "farbe": Color("d0483a")}]
			return [{"titel": akt + "Boss   %s / %s" % [UiTeile.zahl(ceili(sim.e_hp[b])), UiTeile.zahl(ceili(sim.e_max[b]))], "wert": sim.e_hp[b] / sim.e_max[b], "farbe": Color("e03a2c"),
				"text": "Setzt eure Türme, dann bereit melden" if sim.stage == Sim.Stage.BUILD else "Jetzt ist er verwundbar" if sim.fight.cracked else "Im Maze besiegen"}]
	if sim.opening > 0.0: return [{"titel": akt + "Angriff in %d s" % ceili(sim.opening), "wert": sim.opening / maxf(1.0, v.cfg.direkt.vorlauf_s), "farbe": UiTeile.GRUEN, "text": "Upgrades wählen und Einheiten kaufen"}]
	if sim.waiting: return [{"titel": akt + "Vorbereitung", "text": "Baut in Ruhe auf. Es kommt niemand, bis alle bereit sind"}]
	# Wie weit die Front ist, zeigt der Balken ueber der Minimap.
	if sim.producing: return [{"titel": akt + "Angriffsphase", "text": _naechstes_ziel()}]
	var kosten := sim.eco.phase_cost(sim, v.me)
	var hat := mini(kosten[0], kosten[0] - kosten[1] + sim.eco.list[v.me].kerne)
	var was: String = ["zur zweiten Turmlinie", "zum ersten Synergie-Turm", "zum zweiten Synergie-Turm"][mini(sim.act, 3) - 1]
	var frei := sim.eco.phase_free(sim, v.me)
	var text := "Angriffsphase verfügbar" if frei else "%d von %d Kernen bis %s" % [hat, kosten[0], was]
	if sim.maze_waves == 0 and sim.spawn_timer > 0.0: text = "Gegner in %s" % v._clock(sim.spawn_timer)
	return [{"titel": akt + "Verteidigungsphase", "wert": 1.0 if frei else hat / float(maxi(1, kosten[0])), "farbe": UiTeile.GRUEN if frei else UiTeile.KERN, "text": text}]


func _naechstes_ziel() -> String:
	var b: EnemyBase = v.sim.base
	if v.sim.sweeping: return "Maze räumen, noch %d Gegner" % v.sim.foes_behind()
	if b.list[0].state != EnemyBase.OURS: return "Front über Störsender 1 schieben"
	if b.list[EnemyBase.SECOND].state != EnemyBase.OURS: return "Front über Störsender 2 schieben"
	var seite := b.outer_left()
	if seite > 0: return "Noch %d Spawner an den Seiten, %d Gebäude in der Base" % [seite, b.standing() - seite]
	return "Base zerstören, noch %d Gebäude" % b.standing()


func _kleines() -> void:
	var sim: Sim = v.sim
	var t := PackedStringArray()
	if v.is_client: t.append("Ping %d ms" % v.netz.ping_ms())
	var slow: String = v.netz.waiting_for()
	if slow != "": t.append("Warte auf %s" % slow)
	if v.dev_panel.visible: t.append("%d Bilder/s     %d Gegner     %d eigene     Laufweg %d m     %d Bauteile" % [Engine.get_frames_per_second(), sim.count, sim.units.alive, sim.grid.route_length(), sim.parts.size()])
	var offen := sim.queue.open_for(sim, v.me)
	if offen[0] > 0: t.append("Vorgemerkt: %d für %s Gold" % [offen[0], UiTeile.zahl(ceilf(offen[1]))])
	var neu := "     ".join(t)
	if kleines.text != neu: kleines.text = neu
