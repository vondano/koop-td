extends RefCounted
## Feste Balancewerte, damit die Tests nicht an config/balance.json haengen.

static func config() -> Dictionary:
	var cfg := GameConfig.load_defaults()
	cfg.start.andocktuerme = 0       # leeres Maze, der Teil "start" prueft den echten Anfang
	cfg.gegner_strom.merge({"gruppe_alle_s": 20.0, "vorlauf_s": 30.0, "rampe_s": 240.0, "rampe_start": 0.2, "schaden": 1.0, "spieler_basis": 0.4, "je_spieler": 0.1, "gruppe_dauer_s": 10.0, "anmarsch_tempo": 0.0, "staerke": 1.0}, true)
	cfg.gegner_strom.merge({"vor_maze_m": 0.0, "mehr_je_welle": 0.0, "mehr_danach": 0.0}, true)   # der Teil "neu" prueft beides
	cfg.akte.anstieg_danach = 0.0
	cfg.schalter.tunnel = 1
	cfg.schalter.karten = 1
	cfg.front.erster_trupp_mindestens = 0
	cfg.front.erster_trupp_staerke = 0.0
	cfg.front.explosion = 0
	cfg.front.erster_schub_s = 0.0
	cfg.start.bereit = 0             # der Teil "los" prueft den Anfang mit Bereit
	cfg.gegner_strom.auffuellen = 0.0
	for k: String in ["springer", "spucker"]: cfg.gegner[k].merge({"anzahl": 0, "ab_s": 1e9}, true)
	cfg.gegner.soldat.angriff_reichweite = 4.0
	cfg.spiel.startgold = 600
	for k: String in ["schwaermer", "soldat", "brecher"]: cfg.gegner[k].erase("rampe_start")
	cfg.gegner.schwaermer.merge({"anzahl": 6, "leben": 60, "tempo": 3.5, "gold": 3, "xp": 7, "angriff_je_s": 6}, true)
	cfg.gegner.soldat.merge({"anzahl": 5, "ab_s": 180, "leben": 100, "tempo": 3.0, "gold": 4, "xp": 10, "angriff_je_s": 8}, true)
	cfg.gegner.brecher.merge({"anzahl": 1, "ab_s": 420, "leben": 340, "tempo": 2.0, "gold": 10, "xp": 28, "angriff_je_s": 25}, true)
	cfg.base.merge({"spawner_leben": 40000, "turm_leben": 12000, "turm_schaden_je_s": 20.0, "turm_schuss_alle_s": 0.5, "turm_reichweite": 12.0, "ausbruch": 25, "start_gebaeude": 1, "start_gebaeude_folge": 1, "spawner_anteil": 1.0, "bau_alle_s": 45.0, "bauzeit_s": 30.0}, true)
	cfg.stoersender.merge({"wache_1": 0, "wache_2": 0, "schaden_1": 0.0, "schaden_2": 0.0, "eigener_schaden_1": 90.0, "eigener_schaden_2": 90.0}, true)
	cfg.stoersender.moerser.merge({"schaden": 0.0, "eigener_schaden": 0.0}, true)
	cfg.akte.merge({"anstieg_1": 4.0, "anstieg_2": 2.0, "anstieg_3": 2.0, "anstieg_s": 1e9, "anstieg_belohnung": 0.0, "anstieg_front": 1.0, "haerte_1": 1.0, "haerte_2": 1.0, "haerte_3": 1.0, "folgeakt_voll": 0, "schaden_2": 1.0, "schaden_3": 1.0, "grundwert_2": 4.1, "grundwert_3": 9.6, "boss_2": 0.6, "boss_3": 0.35, "einheiten_1": 1.0, "einheiten_2": 1.6, "einheiten_3": 2.8, "einheiten_schaden_1": 1.0, "einheiten_schaden_2": 1.0, "einheiten_schaden_3": 1.2}, true)
	cfg.bauteile.geschuetz.einheit_alle_s = 30.0
	cfg.minibosse.merge({"jede_welle": 0, "leben": 0.75}, true)
	cfg.gegner.boss.leben = 40000
	cfg.front.gummiband = 0.5
	cfg.front.gummiband_gegner = 0.5
	cfg.front.gegendruck = 1.0
	cfg.front.gegendruck_ende = 1.0
	cfg.front.merge({"nachschub_min": 1.0, "nachschub_max": 1.0}, true)
	cfg.front.gegendruck_je_mitspieler = 0.0
	cfg.schalter.merge({"arbeiter": 1, "bank": 1, "gold_anfragen": 1, "rollen": 1}, true)
	cfg.held.merge({"schaden": 10, "schuss_alle_s": 0.5, "xp_faktor": 1.0}, true)
	cfg.held.flaeche.merge({"schaden_faktor": 4.0, "radius": 3.0, "abklingzeit_s": 8.0}, true)
	cfg.akte.merge({"level_1": 20, "level_2": 27}, true)
	return cfg
