class_name Heldblock
extends Guss
## Unten links: Bild, Leben und Erfahrung des eigenen Helden, darunter Q, E und R. Eingeklappt ist alles so hoch
## wie das Baumenue.

const BREIT := 484.0
const OFFEN := 171.0
const SYMBOLE := {                    # Q, E und R je Held
	"soldat": ["flaeche.svg", "berserker.svg", "granatsturm.svg"], "ghost": ["snipe.svg", "magazin.svg", "atombombe.svg"],
	"nahkaempfer": ["hieb.svg", "blutrausch.svg", "klingensturm.svg"], "supporter": ["staerken.svg", "schwaechen.svg", "drohne.png"],
	"tank": ["schockwelle.svg", "schild.svg", "kuppel.svg"], "magier": ["feuerball.svg", "frostring.svg", "meteoriten.svg"]}
const IM_TURM := {"tank": ["schockwelle.svg", "magnetfeld.svg", "energiewand.svg"]}     # wer im Heldenturm andere Faehigkeiten hat
const KACHEL := 0.88                  # Groesse der Faehigkeiten gegenueber den Kacheln im Baumenue

var v: Node                           # view/main.gd
var bild: UiTeile.Bildnis
var leben: UiTeile.Balken
var erfahrung: UiTeile.Balken
var q: UiTeile.Faehigkeit
var e: UiTeile.Faehigkeit
var r: UiTeile.Faehigkeit
var griff: UiTeile.Griff
var zu := false
var _im_turm := false                 # welche Symbole gerade zu sehen sind


func setup(ansicht: Node) -> void:
	v = ansicht
	haenge(PRESET_BOTTOM_LEFT)
	bild = UiTeile.Bildnis.new(0, 156, 28)
	leben = UiTeile.Balken.new(30, Color("cc4030"))
	erfahrung = UiTeile.Balken.new(10, Color("3f8df0"))
	q = UiTeile.Faehigkeit.new("Q", "flaeche.svg", "")
	q.pressed.connect(func() -> void: v.aim_by_click())
	e = UiTeile.Faehigkeit.new("E", "berserker.svg", "")
	e.pressed.connect(func() -> void: v.go_berserk())
	r = UiTeile.Faehigkeit.new("R", "granatsturm.svg", "")
	r.pressed.connect(func() -> void: v.go_ultimate())
	for i in 3:
		var f: UiTeile.Faehigkeit = [q, e, r][i]
		f.scale = Vector2.ONE * KACHEL
		f.position = Vector2(170 + i * 94, -98)
	griff = UiTeile.Griff.new(Vector2(24, 88))
	griff.position = Vector2(454, -98)
	griff.pressed.connect(func() -> void: klappe(not zu))
	for c: Control in [bild, leben, erfahrung, q, e, r, griff]: add_child(c)
	klappe(false)


func neue_runde() -> void:
	var art: String = v.hero().art
	bild.zeige(v.me, art)
	_symbole(art, v.hero().state == Heroes.State.DOCKED)


func _symbole(art: String, im_turm: bool) -> void:
	_im_turm = im_turm
	for i in 3: [q, e, r][i].zeige(IM_TURM.get(art, SYMBOLE[art])[i] if im_turm else SYMBOLE[art][i])


func klappe(ein: bool) -> void:
	zu = ein
	bild.flach = zu
	bild.size = Vector2(156, 54 if zu else 156)
	bild.position = Vector2(4, -107 if zu else -163)
	bild.queue_redraw()
	leben.position = Vector2(4, -49) if zu else Vector2(170, -163)
	leben.size = Vector2(156, 30) if zu else Vector2(308, 34)
	erfahrung.position = Vector2(4, -15) if zu else Vector2(170, -122)
	erfahrung.size = Vector2(156, 10) if zu else Vector2(308, 13)
	var hoch := Baumenue.HOCH if zu else OFFEN
	form([Vector2(-20, -hoch), Vector2(BREIT, -hoch), Vector2(BREIT, 20), Vector2(-20, 20)], -hoch, 0)


func aktualisieren() -> void:
	var sim: Sim = v.sim
	var h: Heroes.Hero = v.hero()
	var top := Heroes.max_hp(sim, h)
	if _im_turm != (h.state == Heroes.State.DOCKED): _symbole(h.art, not _im_turm)
	bild.setze(h.level, ceili(h.timer) if h.state == Heroes.State.DEAD else -1)
	bild.tooltip_text = _ueber_mich(h)
	leben.setze(clampf(h.hp / top, 0, 1), "%s / %s" % [UiTeile.zahl(maxf(0, h.hp)), UiTeile.zahl(top)])
	erfahrung.setze(h.xp / Heroes.xp_needed(h.level))
	var f: Dictionary = Heroes.val(sim, h, "flaeche")
	var b: Dictionary = Heroes.val(sim, h, "berserker")
	var u: Dictionary = Heroes.val(sim, h, "ultimate")
	q.setze(h.cd_area, f.abklingzeit_s, h.bombs if f.ladungen > 1 else -1, h.buff / f.dauer_s if h.buff > 0.0 else 0.0)
	q.waehle(v.aiming and v.aim_key == KEY_Q)
	e.setze(h.cd_rage, b.abklingzeit_s, -1, h.rage / (b.magnet_s if _im_turm and b.has("magnet_s") else b.dauer_s))
	r.setze(h.cd_ult, u.abklingzeit_s, -1, h.ult / (u.wand_s if _im_turm and u.has("wand_s") else u.dauer_s))
	r.waehle(v.aiming and v.aim_key == KEY_R)
	var texte := tipps(sim, h)
	for i in 3: [q, e, r][i].tooltip_text = texte[i]
	griff.setze(Vector2.UP if zu else Vector2.DOWN)
	griff.tooltip_text = "Ausklappen" if zu else "Einklappen"


## Was Q, E und R bei diesem Helden tun
static func tipps(sim: Sim, h: Heroes.Hero) -> PackedStringArray:
	var k: Dictionary = sim.cfg.helden[h.art]
	var f: Dictionary = Heroes.val(sim, h, "flaeche")
	var b: Dictionary = Heroes.val(sim, h, "berserker")
	var u: Dictionary = Heroes.val(sim, h, "ultimate")
	var pro := func(x: float) -> int: return roundi(x * 100)
	var t := PackedStringArray()
	match h.art:
		"ghost": t = ["Q halten zum Zielen, Loslassen schießt. Oder hier klicken, dann auf das Ziel. Die Kugel fliegt bis ans Ende und trifft jeden auf ihrer Bahn mit vollem Schaden",
			"%d Schüsse direkt hintereinander. Stirbt das Ziel, gehen die übrigen auf den nächsten Gegner" % b.schuesse,
			"R halten zum Zielen, Loslassen wirft. Schlägt nach %d s ein, alle sehen den Zielpunkt. Gegen Gebäude nur %d %% Schaden" % [u.dauer_s, pro.call(u.gebaeude_anteil)]]
		"nahkaempfer": t = ["Trifft alle vor ihm. Im Turm: Q halten zum Zielen, dann springt er dorthin, schlägt zu und springt zurück",
			"%d s: +%d %% Schaden, +%d %% Angriffstempo, +%d %% Lauftempo, heilt sich um %d %% des Schadens" % [b.dauer_s, pro.call(b.schaden), pro.call(b.angriff), pro.call(b.tempo), pro.call(b.lebensraub)],
			"%d s: springt im Umkreis von Gegner zu Gegner und ist dabei unverwundbar" % u.dauer_s]
		"supporter": t = ["%d s: Türme, Einheiten und Helden im Umkreis machen %d %% mehr Schaden" % [f.dauer_s, pro.call(Faehigkeiten.buff_power(sim, h))],
			"%d s: Gegner im Umkreis nehmen %d %% mehr Schaden und sind %d %% langsamer und schwächer" % [b.dauer_s, pro.call(b.verletzlich), pro.call(b.schwaecher)],
			"%d s: Die Drohne kreist um dich, schießt mit Splash und heilt alle in der Nähe" % u.dauer_s]
		"tank":
			t = ["Q halten zum Zielen, Loslassen schickt sie los. Oder hier klicken, dann in die Richtung. Trifft alle auf ihrer Bahn, auch hinter Mauern, und stößt sie zurück"]
			if h.state == Heroes.State.DOCKED: t.append_array(["Zieht alle Gegner im Umkreis bis zu %d Felder auf ihrem Weg zurück und hält sie dann kurz fest" % b.zurueck,
				"R halten zum Zielen, Loslassen setzt sie quer auf den Weg. %d s lang stauen sich Gegner davor, dann explodiert sie. Den Boss hält sie nicht auf" % u.wand_s])
			else: t.append_array(["%d s: Gegner im Umkreis greifen nur dich an, du steckst %d %% weniger ein. Am Ende explodiert, was der Schild abbekommen hat" % [b.dauer_s, pro.call(-b.verwundbar)],
				"%d s: Unter der Kuppel nehmen Helden und Einheiten keinen Schaden. Sie bleibt stehen, wo du sie setzt" % u.dauer_s])
		"magier": t = ["Q halten zum Zielen, Loslassen wirft. Oder hier klicken, dann auf das Ziel. Explodiert, danach brennt der Boden %d s" % f.brand_s,
			"Friert Gegner im Umkreis kurz ein, danach sind sie %d s lang %d %% langsamer" % [b.langsam_s, pro.call(b.langsamer)],
			"R halten zum Zielen, Loslassen ruft den Schauer. %d s lang schlagen Meteoriten in der Fläche ein" % u.dauer_s]
		_: t = ["Q halten zum Zielen, Loslassen wirft. Oder hier klicken, dann auf das Ziel",
			"%d s: +%d %% Schaden, +%d %% Reichweite, +%d %% Tempo. %s" % [b.dauer_s, pro.call(b.schaden), pro.call(b.reichweite), pro.call(b.tempo), "Unverwundbar" if b.verwundbar <= -1.0 else "Du steckst %d %% mehr Schaden ein" % pro.call(b.verwundbar)],
			"%d s: Jeder Schuss ist eine Granate, so schnell wie sonst die MG" % u.dauer_s]
	var turm: bool = h.state == Heroes.State.DOCKED and k.has("e_maze")
	var namen := [k.q[0], k.e_maze[0] if turm else k.e[0], k.r_maze[0] if turm else k.r[0]]
	var laedt := [f.abklingzeit_s, b.abklingzeit_s, u.abklingzeit_s]
	for i in 3: t[i] = "%s: %s. Lädt %d s" % [namen[i], t[i], laedt[i]]
	return t


## Schaden, Rolle und Karten, wenn die Maus auf dem Bild steht
func _ueber_mich(h: Heroes.Hero) -> String:
	var a: Economy.Account = v.sim.eco.list[v.me]
	var t := "%s, Level %d, %d Schaden pro Sekunde" % [v.cfg.helden[h.art].name, h.level, Heroes.damage(v.sim, h) / Heroes.every(v.sim, h)]
	if a.role != "": t += "\nRolle: %s" % v.cfg.rollen[a.role].name
	var namen := {}
	for k in a.cards: namen[v.cfg.karten[k].name] = namen.get(v.cfg.karten[k].name, 0) + 1
	var liste := PackedStringArray()
	for n: String in namen: liste.append(n if namen[n] == 1 else "%s ×%d" % [n, namen[n]])
	if a.held > 0: t += "\nUpgrades: " + ", ".join(v.cfg.held_stufen.slice(0, a.held).map(func(st: Dictionary) -> String: return st.name))
	return t if liste.is_empty() else t + "\nKarten: " + ", ".join(liste)
