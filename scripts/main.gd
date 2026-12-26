extends Control
## Interface épurée : l'entrepôt en plein écran et des zones opaques par-dessus.
##   - en haut : une barre fine (bouton Menu, nom du niveau, bouton « Sorties ») ;
##   - au centre, par-dessus : un message à fermer (scénario au début du niveau) ou le menu
##     (recommencer, aide, retour au menu principal) ;
##   - en bas : lancement du code (Lancer + choix de l'attaque, Arrêter, vitesse) et résultat ;
##   - à gauche, collé au bord : l'éditeur du robot sur lequel on a cliqué (un éditeur par robot) ;
##   - à droite, collé au bord : les sorties (print, erreurs), toujours avec le nom du robot.

const Interp = preload("res://scripts/interpreter.gd")
const World = preload("res://scripts/world.gd")
const TitleScreen = preload("res://scripts/title_screen.gd")
## Écran d'accueil : "caisse" (gros plan sur une caisse, le menu est le ticket), "facade" (la rue au
## petit matin, le menu est la liste de courses) ou "entrepot" (l'ancien écran).
const ACCUEIL := "facade"
const ACCUEILS := {"caisse": "res://scripts/accueil/accueil_caisse.gd", "facade": "res://scripts/accueil/accueil_facade.gd"}
const RailView = preload("res://scripts/rail_view.gd")

const SAVE_PATH := "user://progression.cfg"
const TOP_H := 40
const BOTTOM_H := 64
const SPEEDS := [["Lent (2 s par tick)", 0.5, "×0,5"], ["Normal (1 s par tick)", 1.0, "×1"], ["Rapide (0,5 s par tick)", 2.0, "×2"], ["Flash (0,1 s par tick)", 10.0, "×10"]]
const GREEN := Color(0.16, 0.50, 0.28)
const ATTACK_TIP := "Journée à lancer : une nouvelle, ou une ancienne à rejouer pour déboguer"
const ERROR_LINE := Color(0.9, 0.25, 0.25, 0.30)
const REPLAY_COLOR := Color(1.0, 0.82, 0.45)
const EDITOR_W := 520  # largeurs par défaut, modifiables à la souris
const OUT_W := 360
const PANEL_MIN_W := 280
var editor_w := float(EDITOR_W)
var out_w := float(OUT_W)
const MODAL_W := 440
const PANEL_BG := Color(0.09, 0.10, 0.13)
const BORDER := Color(0.20, 0.22, 0.27)

var levels: Array = []
var unlocked := 1
var cur := 0
var codes: Dictionary = {}  # "niveau/robot" -> texte du programme
var world = null
var running := false
var timer := 0.0
var editors: Dictionary = {}  # id du robot -> CodeEdit
var marks: Dictionary = {}  # vue (id du robot, ou id#lib / id#prog) -> ligne surlignée
var views: Dictionary = {}  # vue -> CodeEdit : l'éditeur du joueur et les morceaux en lecture seule
var boxes: Dictionary = {}  # id du robot -> boîte qui contient ses vues
var offs: Dictionary = {}  # id du robot -> {"nlib", "ned"} : où commence chaque morceau du programme
var libs: Dictionary = {}  # id du robot -> fonctions reprises d'un niveau précédent (lecture seule)
var fixed: Dictionary = {}  # id du robot -> vrai si son programme est repris tel quel d'un autre niveau
var open_robot := ""
var tps := 1.0  # ticks par seconde
var sim_paused := false  # vrai tant que le choix de vitesse est ouvert
var attacks: Dictionary = {}  # id du niveau -> liste des attaques déjà jouées (n° 1, 2, 3...)
var attack_choice := -1  # -1 : nouvelle attaque ; k : rejouer l'attaque n° k+1
var run_replay := false
var out_count := 0  # sorties non lues (pastille rouge), plafonnée à 50
var out_badge: PanelContainer
var warn_icon: Texture2D
var replay_btn: Button
var replay_bubble: PopupPanel
var replay_title: Label
var replay_text: Label
var out_badge_label: Label

var view
var menu_btn: Button
var modal: Control
var modal_box: VBoxContainer
var modal_kind := ""  # "" (fermé), scenario, menu, aide, principal
var unlock_all := false
var help_tab := "interface"
var result_info: Dictionary = {}
var title_label: Label
var mec_gauge: Control
var clock_label: Label
var btn_run: Button
var btn_stop: Button
var speed_btn: Button
var speed_menu: PopupMenu
var attack_menu: PopupMenu
var attack_btn: Button
var out_btn: Button
var out_panel: PanelContainer
var editor_panel: PanelContainer
var toolbox: VBoxContainer  # boîte à outils : rappel des fonctions utilisables (repliable)
var toolbox_btn: Button
var title: Control  # écran d'accueil
var cam_btn: Button
var cam_follow := true  # caméra automatique : suit le robot dont l'éditeur est ouvert
var tex_cam_on: Texture2D
var tex_cam_off: Texture2D
var tex_cam_paused: Texture2D
var cam_paused := false  # le joueur a déplacé la vue : suivi suspendu jusqu'à la prochaine ouverture de l'éditeur
var tex_tb_open: Texture2D
var tex_tb_closed: Texture2D
const TOOLBOX_BG := Color(0.13, 0.15, 0.20)
var editor_title: Label
var mem_label: Label  # compteur de caractères (missions à mémoire limitée)
var editor_holder: VBoxContainer
var console: RichTextLabel


const FONT_MONNAIE := preload("res://fonts/DejaVuSans-Bold.ttf")  # (le texte de l'interface est assez gras)


## Le symbole du pyastre (⦶) n'existe que dans nos polices DejaVu : on les met en secours de la police
## par défaut de l'interface (énoncés, boîte à outils, sorties), qui ne l'a pas.
func _symbole_monnaie() -> void:
	var fonts: Array = [ThemeDB.fallback_font]
	if ThemeDB.get_default_theme() != null:
		fonts.append(ThemeDB.get_default_theme().default_font)
	for df in fonts:
		if df != null and df is Font:
			var fb: Array[Font] = []
			fb.assign(df.fallbacks)
			if not fb.has(FONT_MONNAIE):
				fb.push_front(FONT_MONNAIE)
				df.fallbacks = fb


func _ready() -> void:
	_symbole_monnaie()
	_load_levels()
	_load_progress()
	_build_ui()
	_select_level(mini(unlocked - 1, levels.size() - 1))
	_build_title()
	_show_title()


# ---------- écran d'accueil ----------

func _build_title() -> void:
	title = load(ACCUEILS[ACCUEIL]).new() if ACCUEILS.has(ACCUEIL) else TitleScreen.new()
	add_child(title)
	move_child(modal, -1)  # les fenêtres (choix du niveau, confirmation) s'ouvrent par-dessus l'accueil
	title.new_game.connect(func():
		if FileAccess.file_exists(SAVE_PATH):
			_show_modal("nouvelle_partie")
		else:
			_start_new_game())
	title.load_game.connect(func():
		_hide_title()
		_select_level(mini(unlocked - 1, levels.size() - 1)))
	title.choose_level.connect(func(): _show_modal("principal"))
	title.quit_game.connect(func(): get_tree().quit())


func _show_title() -> void:
	_save_editors()
	_stop()
	_close_modal()
	_close_editor()
	title.refresh(FileAccess.file_exists(SAVE_PATH))
	title.visible = true


func _hide_title() -> void:
	if title != null:
		title.visible = false


## Nouvelle partie : la progression et les programmes enregistrés sont effacés, on commence au tuto.
func _start_new_game() -> void:
	unlocked = 1
	codes.clear()
	_save_progress()
	_hide_title()
	_select_level(0)


# ---------- données ----------

func _load_levels() -> void:
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://levels/index.json"))
	for id in index:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://levels/%s.json" % id))
		if d is Dictionary:
			levels.append(d)


func _load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		unlocked = clampi(int(cfg.get_value("progression", "debloques", 1)), 1, maxi(1, levels.size()))
		if cfg.has_section("codes"):
			for k in cfg.get_section_keys("codes"):
				codes[k] = cfg.get_value("codes", k)


func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progression", "debloques", unlocked)
	for k in codes:
		cfg.set_value("codes", k, codes[k])
	cfg.save(SAVE_PATH)


## Libellé d'un niveau : « Tuto 3/6 » pour les scènes du tuto, « Niveau n » (hors tuto) pour les autres.
func _tag(i: int) -> String:
	if levels[i].has("etiquette"):
		return levels[i].etiquette
	var n := 0
	for j in i + 1:
		if not levels[j].has("etiquette"):
			n += 1
	return "Niveau %d" % n


func _key(robot_id: String) -> String:
	return "%s/%s" % [levels[cur].id, robot_id]


# ---------- construction de l'interface ----------

## Panneau opaque, à angles droits, avec un filet de séparation.
func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = BORDER
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l


func _spacer() -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


func _build_ui() -> void:
	# fond : l'entrepôt, plein écran
	view = RailView.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.inset_top = TOP_H  # l'entrepôt se centre entre les deux barres
	view.inset_bottom = BOTTOM_H
	view.robot_clicked.connect(_open_editor)
	view.background_clicked.connect(_close_editor)
	view.view_moved.connect(func():
		cam_paused = true
		_update_follow())
	add_child(view)

	_build_editor_panel()
	_build_output_panel()
	_add_resize_handle(editor_panel, false)
	_add_resize_handle(out_panel, true)
	_build_bottom_bar()
	_build_menu()
	_build_modal()


func _build_menu() -> void:
	# barre fine du haut : bouton de menu + nom du niveau
	var top := _panel()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size = Vector2(0, TOP_H)
	add_child(top)
	# nom du niveau, centré sur toute la largeur de la barre (derrière les boutons, sans capter les clics)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 16)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(title_label)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 12)
	top.add_child(th)
	menu_btn = Button.new()
	menu_btn.text = "☰ Menu"
	menu_btn.pressed.connect(func(): _show_modal("menu"))
	th.add_child(menu_btn)
	th.add_child(_spacer())
	# horloge du magasin (l'heure avance au fil de la partie)
	clock_label = Label.new()
	clock_label.add_theme_font_size_override("font_size", 15)
	clock_label.add_theme_color_override("font_color", Color(0.85, 0.87, 0.91))
	clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock_label.tooltip_text = "Heure au magasin"
	clock_label.mouse_filter = Control.MOUSE_FILTER_PASS
	clock_label.visible = false
	th.add_child(clock_label)
	# jauge de mécontentement des clients (magasin) : une case par client mécontent, jusqu'au seuil
	mec_gauge = Control.new()
	mec_gauge.custom_minimum_size = Vector2(330, 0)
	mec_gauge.mouse_filter = Control.MOUSE_FILTER_PASS
	mec_gauge.tooltip_text = "Chaque client qui marche dans une tache est mécontent. Si la jauge est pleine, le patron arrête l'expérience."
	mec_gauge.draw.connect(_draw_mec_gauge)
	mec_gauge.visible = false
	th.add_child(mec_gauge)
	out_btn = Button.new()
	out_btn.text = "▤ Sorties"
	out_btn.tooltip_text = "Affiche ou masque les sorties des programmes (print et erreurs)"
	out_btn.pressed.connect(func(): _set_out(not out_panel.visible))
	th.add_child(out_btn)
	# pastille rouge façon notification : nombre de sorties non lues
	out_badge = PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.85, 0.15, 0.15)
	bsb.set_corner_radius_all(9)
	bsb.content_margin_left = 5
	bsb.content_margin_right = 5
	bsb.content_margin_top = 0
	bsb.content_margin_bottom = 0
	out_badge.add_theme_stylebox_override("panel", bsb)
	out_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	out_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	out_badge.offset_top = -2
	out_badge.offset_right = 8
	out_badge.visible = false
	out_badge_label = Label.new()
	out_badge_label.add_theme_font_size_override("font_size", 12)
	out_badge.add_child(out_badge_label)
	out_btn.add_child(out_badge)


func _update_clock() -> void:
	if world == null or not world.store:
		clock_label.visible = false
		return
	clock_label.visible = true
	if world.evac:  # le test incendie, un samedi, magasin fermé : le chrono de l'évacuation
		if world.evac_alarme_t < 0:
			clock_label.text = "🕗 Samedi · magasin fermé"
		else:
			var sec := clampi(world.tick_n - world.evac_alarme_t, 0, world.evac_limite)
			clock_label.text = "🚨 Évacuation : %d s / %d s" % [sec, world.evac_limite]
		return
	var h: float = world.heure(maxf(0.0, float(world.tick_n - 1) + view.alpha))
	var hh := int(floor(h))
	var mm := int(floor((h - hh) * 60.0 / 5.0)) * 5  # par pas de 5 minutes
	clock_label.text = "🕗 %d h %02d" % [hh, mm]


func _draw_mec_gauge() -> void:
	if world == null or world.mec_max <= 0:
		return
	var font := ThemeDB.fallback_font
	var h := mec_gauge.size.y
	var n: int = world.mec_max
	var m: int = world.mecontentement
	mec_gauge.draw_string(font, Vector2(0, h / 2.0 + 5), "Mécontentement", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.87, 0.91))
	var bw := minf(19.0, 160.0 / float(n))
	var x0 := 122.0
	for k in n:
		var r := Rect2(x0 + k * bw, h / 2.0 - 8, bw - 4, 16)
		mec_gauge.draw_rect(r, Color(0.90, 0.33, 0.29) if k < m else Color(0.17, 0.19, 0.24))
		mec_gauge.draw_rect(r, Color(0.23, 0.25, 0.31), false, 1.0)
	mec_gauge.draw_string(font, Vector2(x0 + n * bw + 6, h / 2.0 + 5), "%d/%d" % [m, n], HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
		Color(1.0, 0.54, 0.50) if m > 0 else Color(0.85, 0.87, 0.91))


## Donne à un bouton un fond plein de couleur, à angles arrondis.
func _apply_colors(btn: BaseButton, color: Color, border := false) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		if state == "hover":
			sb.bg_color = color.lightened(0.15)
		elif state == "pressed" or state == "hover_pressed":
			sb.bg_color = color.darkened(0.2)
		elif state == "disabled":
			sb.bg_color = color.darkened(0.5)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(8)
		if border:
			sb.border_color = Color(0.32, 0.36, 0.45)
			sb.set_border_width_all(1)
		btn.add_theme_stylebox_override(state, sb)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.flat = false  # les MenuButton sont plats par défaut


## Bouton plein, de couleur, plus visible que les boutons par défaut.
func _styled_button(text: String, color: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(140, 46)
	btn.add_theme_font_size_override("font_size", 18)
	_apply_colors(btn, color)
	return btn


func _build_bottom_bar() -> void:
	var bottom := _panel()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.custom_minimum_size = Vector2(0, BOTTOM_H)
	add_child(bottom)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	bottom.add_child(bv)

	# ligne des commandes
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 12)
	bv.add_child(bh)
	# Lancer + petite flèche pour choisir l'attaque (nouvelle ou ancienne)
	var run_box := HBoxContainer.new()
	run_box.add_theme_constant_override("separation", 8)
	bh.add_child(run_box)
	btn_run = _styled_button("▶  Lancer", GREEN)
	btn_run.pressed.connect(_on_run)
	run_box.add_child(btn_run)
	attack_btn = Button.new()
	attack_btn.custom_minimum_size = Vector2(210, 46)
	attack_btn.add_theme_font_size_override("font_size", 16)
	attack_btn.tooltip_text = ATTACK_TIP
	_apply_colors(attack_btn, Color(0.17, 0.19, 0.24), true)
	# petit bouton d'avertissement, posé sur le bouton d'attaque (il a la priorité sur le clic)
	replay_btn = Button.new()
	replay_btn.flat = true
	replay_btn.icon = _warning_icon()
	replay_btn.tooltip_text = "Cliquer pour en savoir plus"
	replay_btn.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	replay_btn.offset_left = 6
	replay_btn.offset_right = 40
	replay_btn.offset_top = 4
	replay_btn.offset_bottom = -4
	replay_btn.visible = false
	replay_btn.pressed.connect(_show_replay_bubble)
	attack_btn.add_child(replay_btn)
	_build_replay_bubble()
	attack_menu = _make_popup()
	attack_menu.id_pressed.connect(_on_attack_chosen)
	attack_btn.pressed.connect(func(): _popup_above(attack_btn, attack_menu))
	run_box.add_child(attack_btn)
	btn_stop = _styled_button("■  Arrêter", Color(0.45, 0.20, 0.20))
	btn_stop.custom_minimum_size = Vector2(120, 46)
	btn_stop.pressed.connect(_on_stop)
	bh.add_child(btn_stop)
	# vitesse : petit bouton de couleur à icône de compteur ; les choix n'apparaissent qu'au clic,
	# et la simulation est en pause tant qu'on n'a pas choisi
	speed_btn = Button.new()
	speed_btn.icon = _gauge_icon()
	speed_btn.expand_icon = false
	speed_btn.custom_minimum_size = Vector2(46, 46)
	speed_btn.text = "×1"  # vitesse actuelle, à côté de l'icône
	speed_btn.add_theme_font_size_override("font_size", 15)
	speed_btn.tooltip_text = "Vitesse : Normal (1 s par tick)"
	_apply_colors(speed_btn, Color(0.20, 0.38, 0.62))
	speed_menu = _make_popup()
	for i in SPEEDS.size():
		speed_menu.add_radio_check_item(SPEEDS[i][0], i)
		speed_menu.set_item_checked(i, SPEEDS[i][1] == tps)
	speed_menu.id_pressed.connect(_on_speed_chosen)
	speed_menu.about_to_popup.connect(func(): sim_paused = true)
	speed_menu.popup_hide.connect(func(): sim_paused = false)
	speed_btn.pressed.connect(func(): _popup_above(speed_btn, speed_menu))
	bh.add_child(speed_btn)
	_rebuild_attack_menu()


## Liste déroulante au style du jeu (fond sombre, survol bleu, pastilles de choix).
func _make_popup() -> PopupMenu:
	var pm := PopupMenu.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.13, 0.17)
	bg.border_color = Color(0.32, 0.36, 0.45)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(8)
	bg.set_content_margin_all(6)
	bg.shadow_color = Color(0, 0, 0, 0.5)
	bg.shadow_size = 6
	pm.add_theme_stylebox_override("panel", bg)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.22, 0.38, 0.62)
	hover.set_corner_radius_all(5)
	pm.add_theme_stylebox_override("hover", hover)
	pm.add_theme_font_size_override("font_size", 17)
	pm.add_theme_constant_override("v_separation", 12)
	pm.add_theme_constant_override("h_separation", 12)
	pm.add_theme_constant_override("item_start_padding", 10)
	pm.add_theme_constant_override("item_end_padding", 14)
	pm.add_theme_color_override("font_separator_color", Color(0.6, 0.65, 0.75))
	pm.add_theme_icon_override("radio_checked", _dot_icon(true))
	pm.add_theme_icon_override("radio_unchecked", _dot_icon(false))
	pm.min_size = Vector2i(190, 0)
	pm.max_size = Vector2i(420, 380)
	add_child(pm)
	return pm


func _dot_icon(checked: bool) -> Texture2D:
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18">
<circle cx="9" cy="9" r="7" fill="none" stroke="#8a93a6" stroke-width="1.8"/>%s</svg>""" % ("<circle cx=\"9\" cy=\"9\" r=\"3.8\" fill=\"#6fd08c\"/>" if checked else "")
	var img := Image.new()
	img.load_svg_from_string(svg)
	return ImageTexture.create_from_image(img)


## Ouvre une liste juste au-dessus d'un bouton (les boutons sont en bas de l'écran).
func _popup_above(btn: Control, pm: PopupMenu) -> void:
	pm.reset_size()
	var sz := Vector2i(pm.get_contents_minimum_size())
	sz.x = maxi(sz.x, int(btn.size.x))
	sz.y = mini(sz.y, pm.max_size.y)
	var top_left := Vector2i(btn.get_screen_transform() * Vector2.ZERO)
	pm.popup(Rect2i(Vector2i(top_left.x, top_left.y - sz.y - 8), sz))


## Petite icône de compteur (cadran et aiguille), dessinée en SVG.
func _gauge_icon() -> Texture2D:
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="26" height="26" viewBox="0 0 24 24">
<path d="M3.5 18 A9 9 0 1 1 20.5 18" fill="none" stroke="white" stroke-width="2.2" stroke-linecap="round"/>
<line x1="12" y1="14.5" x2="16.8" y2="8.2" stroke="white" stroke-width="2.2" stroke-linecap="round"/>
<circle cx="12" cy="14.5" r="1.9" fill="white"/></svg>"""
	var img := Image.new()
	img.load_svg_from_string(svg)
	return ImageTexture.create_from_image(img)


func _on_speed_chosen(id: int) -> void:
	tps = SPEEDS[id][1]
	view.move_fraction = 0.55 if tps <= 1.0 else 1.0  # rapide : glissement continu sur tout le tick
	view.move_linear = tps > 1.0
	for i in SPEEDS.size():
		speed_menu.set_item_checked(i, i == id)
	speed_btn.tooltip_text = "Vitesse : %s" % String(SPEEDS[id][0])
	speed_btn.text = String(SPEEDS[id][2])


# ---------- attaques ----------

func _new_attack_id() -> int:
	return randi() % 100000


## Attaques déjà jouées sur le niveau courant (numérotées 1, 2, 3... dans l'ordre).
func _level_attacks() -> Array:
	var id: String = levels[cur].id
	if not attacks.has(id):
		attacks[id] = []
	return attacks[id]


func _rebuild_attack_menu() -> void:
	var pm := attack_menu
	pm.clear()
	pm.add_radio_check_item("Nouvelle journée", 0)
	var n := _level_attacks().size() if not levels.is_empty() else 0
	if n > 0:
		pm.add_separator("Journées déjà jouées")
	for k in n:
		pm.add_radio_check_item("Journée %d" % (k + 1), k + 1)
	for i in pm.item_count:
		if not pm.is_item_separator(i):
			pm.set_item_checked(i, pm.get_item_id(i) == attack_choice + 1)
	var replay := attack_choice >= 0
	attack_btn.text = ("Journée %d  ▾" % (attack_choice + 1)) if replay else "Nouvelle journée  ▾"
	replay_btn.visible = replay  # avertissement orange en rejeu
	attack_btn.tooltip_text = _replay_msg(attack_choice + 1) if replay else ATTACK_TIP


func _replay_msg(n: int) -> String:
	return "Rejeu de la journée %d : simple essai pour déboguer, cette partie ne valide pas le niveau." % n


func _on_attack_chosen(id: int) -> void:
	attack_choice = id - 1
	_rebuild_attack_menu()


func _build_editor_panel() -> void:
	# collé au bord gauche, entre la barre du haut et celle du bas
	editor_panel = _panel()
	editor_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	editor_panel.offset_left = 0
	editor_panel.offset_right = editor_w
	editor_panel.offset_top = TOP_H
	editor_panel.offset_bottom = -BOTTOM_H
	editor_panel.visible = false
	add_child(editor_panel)
	var ev := VBoxContainer.new()
	editor_panel.add_child(ev)
	var eh := HBoxContainer.new()
	ev.add_child(eh)
	editor_title = Label.new()
	editor_title.add_theme_font_size_override("font_size", 16)
	editor_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eh.add_child(editor_title)
	tex_cam_on = _svg_icon("""<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24">
<path d="M2 9.5a2 2 0 0 1 2-2h9.5a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2z" fill="#b8c4d8"/>
<path d="M16.5 11.5L22 8v9l-5.5-3.5z" fill="#b8c4d8"/>
<circle cx="6.2" cy="6" r="3" fill="#b8c4d8"/>
<circle cx="12" cy="6" r="3" fill="#b8c4d8"/>
<circle cx="6.2" cy="6" r="1.2" fill="#1a1d27"/>
<circle cx="12" cy="6" r="1.2" fill="#1a1d27"/></svg>""")
	tex_cam_paused = _svg_icon("""<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24">
<g opacity="0.55"><path d="M2 9.5a2 2 0 0 1 2-2h9.5a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2z" fill="#b8c4d8"/>
<path d="M16.5 11.5L22 8v9l-5.5-3.5z" fill="#b8c4d8"/>
<circle cx="6.2" cy="6" r="3" fill="#b8c4d8"/>
<circle cx="12" cy="6" r="3" fill="#b8c4d8"/>
<circle cx="6.2" cy="6" r="1.2" fill="#1a1d27"/>
<circle cx="12" cy="6" r="1.2" fill="#1a1d27"/></g>
<path d="M3 3L21 21" stroke="#1a1d27" stroke-width="4.6" stroke-linecap="round"/>
<path d="M3 3L21 21" stroke="#f5a524" stroke-width="2.4" stroke-linecap="butt" stroke-dasharray="3.4 2.6"/></svg>""")
	tex_cam_off = _svg_icon("""<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24">
<g opacity="0.55"><path d="M2 9.5a2 2 0 0 1 2-2h9.5a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2z" fill="#b8c4d8"/>
<path d="M16.5 11.5L22 8v9l-5.5-3.5z" fill="#b8c4d8"/>
<circle cx="6.2" cy="6" r="3" fill="#b8c4d8"/>
<circle cx="12" cy="6" r="3" fill="#b8c4d8"/>
<circle cx="6.2" cy="6" r="1.2" fill="#1a1d27"/>
<circle cx="12" cy="6" r="1.2" fill="#1a1d27"/></g>
<path d="M3 3L21 21" stroke="#1a1d27" stroke-width="4.6" stroke-linecap="round"/>
<path d="M3 3L21 21" stroke="#e5534b" stroke-width="2.4" stroke-linecap="round"/></svg>""")
	cam_btn = _icon_button(tex_cam_on, "")
	cam_btn.pressed.connect(func():
		if cam_paused:
			cam_paused = false  # reprendre le suivi tout de suite
		else:
			cam_follow = not cam_follow  # préférence : suivi activé / désactivé
		_update_follow())
	eh.add_child(cam_btn)
	tex_tb_closed = _svg_icon("""<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24">
<path d="M8.5 8V6a1.5 1.5 0 0 1 1.5-1.5h4A1.5 1.5 0 0 1 15.5 6v2" fill="none" stroke="#b8c4d8" stroke-width="2"/>
<rect x="3" y="8" width="18" height="12" rx="2" fill="#b8c4d8"/>
<rect x="3" y="12.2" width="18" height="1.6" fill="#1a1d27"/>
<rect x="10.5" y="11" width="3" height="4" rx="0.8" fill="#f5a524"/></svg>""")
	tex_tb_open = _svg_icon("""<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24">
<rect x="5.5" y="11" width="3" height="3.5" rx="0.6" fill="#6b7689"/>
<rect x="15.5" y="11" width="3" height="3.5" rx="0.6" fill="#6b7689"/>
<rect x="3" y="3" width="18" height="9" rx="2" fill="#b8c4d8"/>
<rect x="5" y="5" width="14" height="5" rx="1" fill="#6b7689"/>
<path d="M3 13.8h18V18a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z" fill="#b8c4d8"/>
<rect x="10.5" y="13.8" width="3" height="3.4" rx="0.8" fill="#f5a524"/></svg>""")
	toolbox_btn = _icon_button(tex_tb_closed,
		"Boîte à outils : rappel des fonctions du niveau (un clic sur l'une d'elles l'insère)")
	toolbox_btn.toggle_mode = true
	var sb_on := StyleBoxFlat.new()
	sb_on.bg_color = TOOLBOX_BG
	sb_on.corner_radius_top_left = 6
	sb_on.corner_radius_top_right = 6
	sb_on.set_content_margin_all(4)
	toolbox_btn.add_theme_stylebox_override("pressed", sb_on)
	toolbox_btn.add_theme_stylebox_override("hover_pressed", sb_on)
	toolbox_btn.toggled.connect(func(on):
		toolbox.visible = on
		toolbox_btn.icon = tex_tb_open if on else tex_tb_closed)
	eh.add_child(toolbox_btn)
	var b_reset := _icon_button(_svg_icon("""<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24">
<path d="M20 12a8 8 0 1 1-2.6-5.9" fill="none" stroke="#b8c4d8" stroke-width="2.2" stroke-linecap="round"/>
<path d="M20.5 3.5v5h-5" fill="none" stroke="#b8c4d8" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>"""),
		"Remettre le code de départ")
	b_reset.pressed.connect(_on_reset_code)
	eh.add_child(b_reset)
	var b_close := Button.new()
	b_close.text = "✕"
	b_close.flat = true
	b_close.pressed.connect(_close_editor)
	eh.add_child(b_close)
	toolbox = VBoxContainer.new()
	toolbox.visible = false
	ev.add_child(toolbox)
	editor_holder = VBoxContainer.new()
	editor_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ev.add_child(editor_holder)
	mem_label = Label.new()  # « x caractères restants », comme un vieux SMS
	mem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mem_label.visible = false
	ev.add_child(mem_label)


func _toggle_toolbox() -> void:
	toolbox_btn.button_pressed = not toolbox_btn.button_pressed


func _svg_icon(svg: String) -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string(svg)
	return ImageTexture.create_from_image(img)


func _icon_button(tex: Texture2D, tip: String) -> Button:
	var b := Button.new()
	b.icon = tex
	b.flat = true
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	return b


## Boîte à outils : les fonctions (et notions de syntaxe) disponibles dans le niveau en cours.
## Un clic sur une fonction l'insère dans l'éditeur à la position du curseur.
func _refresh_toolbox() -> void:
	for c in toolbox.get_children():
		toolbox.remove_child(c)
		c.queue_free()
	var lv: Dictionary = levels[cur]
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = TOOLBOX_BG
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", sb)
	var link := Control.new()  # languette reliant le panneau à l'icône de la boîte à outils
	link.custom_minimum_size = Vector2(0, 6)
	link.draw.connect(func():
		var x: float = toolbox_btn.global_position.x + toolbox_btn.size.x / 2.0 - link.global_position.x
		var w: float = toolbox_btn.size.x
		link.draw_rect(Rect2(x - w / 2.0, 0, w, 6), TOOLBOX_BG))
	toolbox.add_theme_constant_override("separation", 0)
	toolbox.add_child(link)
	toolbox.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	box.add_child(col)
	var items: Array = []  # [code à insérer, nom affiché, description]
	var tools: Array = _robot_api(open_robot).duplicate()
	for f in lv.get("acquis", []):
		tools.append(f)
	for f in tools:
		var doc: String = _api_doc(f)
		var parts := doc.split(" : ", true, 1)
		var args: String = {"tourner": "est", "deplacer": "est", "regarder": "nord", "attendre": "1", "envoyer": "taches"}.get(f, "1") if World.API_ARITY.get(f, 2) == 1 else ("8, 13" if World.API_ARITY.get(f, 2) == 2 else "")
		items.append([f + "(" + args + ")", String(parts[0]), String(parts[1]) if parts.size() > 1 else ""])
	for it in items:
		var row := HBoxContainer.new()
		var btn := Button.new()
		btn.text = it[1]
		btn.flat = true
		btn.custom_minimum_size.x = 150
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.85, 0.95, 1.0))
		btn.pressed.connect(_insert_snippet.bind(it[0]))
		row.add_child(btn)
		var d := Label.new()
		d.text = it[2]
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.add_theme_font_size_override("font_size", 13)
		d.add_theme_color_override("font_color", Color(0.78, 0.80, 0.86))
		row.add_child(d)
		col.add_child(row)


func _insert_snippet(code: String) -> void:
	if open_robot == "" or running or not editors.has(open_robot):
		return
	var ed: TextEdit = editors[open_robot]
	ed.insert_text_at_caret(code)
	ed.grab_focus()


## Poignée de redimensionnement sur le bord intérieur d'un panneau (à glisser à la souris).
func _add_resize_handle(panel: PanelContainer, on_left: bool) -> void:
	var h := Control.new()
	h.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	h.anchor_left = 1.0 if on_left else 0.0  # poignée du panneau de droite : ancrée au bord droit de l'écran
	h.anchor_right = h.anchor_left
	h.anchor_top = 0.0
	h.anchor_bottom = 1.0
	h.offset_top = TOP_H
	h.offset_bottom = -BOTTOM_H
	add_child(h)
	h.visible = false
	panel.visibility_changed.connect(func(): h.visible = panel.visible)
	var drag := {"on": false}
	var place := func():
		h.offset_left = (panel.offset_left if on_left else panel.offset_right) - 5.0
		h.offset_right = h.offset_left + 10.0
	place.call()
	h.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			drag.on = ev.pressed
		elif ev is InputEventMouseMotion and drag.on:
			var mx: float = get_viewport().get_mouse_position().x
			var maxw: float = size.x * 0.75
			if on_left:
				out_w = clampf(size.x - mx, PANEL_MIN_W, maxw)
				panel.offset_left = -out_w
			else:
				editor_w = clampf(mx, PANEL_MIN_W, maxw)
				panel.offset_right = editor_w
			place.call()
			_update_view_insets())


## Fenêtre des sorties, collée au bord droit : print, erreurs et remarques, avec le nom du robot.
func _build_output_panel() -> void:
	out_panel = _panel()
	out_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	out_panel.offset_left = -out_w
	out_panel.offset_right = 0
	out_panel.offset_top = TOP_H
	out_panel.offset_bottom = -BOTTOM_H
	out_panel.visible = false
	add_child(out_panel)
	var ov := VBoxContainer.new()
	out_panel.add_child(ov)
	var oh := HBoxContainer.new()
	ov.add_child(oh)
	var t := _label("Sorties")
	t.add_theme_font_size_override("font_size", 16)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oh.add_child(t)
	var b_clear := Button.new()
	b_clear.text = "Effacer"
	b_clear.flat = true
	b_clear.pressed.connect(func(): console.clear())
	oh.add_child(b_clear)
	var b_close := Button.new()
	b_close.text = "✕"
	b_close.flat = true
	b_close.pressed.connect(func(): _set_out(false))
	oh.add_child(b_close)
	console = RichTextLabel.new()
	console.bbcode_enabled = true
	console.scroll_following = true
	console.selection_enabled = true
	console.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ov.add_child(console)


## Grosse bulle d'explication qui s'ouvre au clic sur l'avertissement orange.
func _build_replay_bubble() -> void:
	replay_bubble = PopupPanel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.13, 0.17)
	sb.border_color = Color(0.96, 0.65, 0.14)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	replay_bubble.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	replay_bubble.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var ic := TextureRect.new()
	ic.texture = _warning_icon()
	ic.custom_minimum_size = Vector2(22, 22)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(ic)
	replay_title = _label("")
	replay_title.add_theme_font_size_override("font_size", 19)
	head.add_child(replay_title)
	replay_text = _label("Cette partie sert uniquement à déboguer : le niveau ne sera pas validé, même si ton robot gagne.\n\nPour jouer une journée pour de vrai, choisis « Nouvelle journée ».")
	replay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	replay_text.custom_minimum_size = Vector2(360, 0)
	replay_text.add_theme_font_size_override("font_size", 16)
	v.add_child(replay_text)
	add_child(replay_bubble)


func _show_replay_bubble() -> void:
	replay_title.text = "Rejeu de la journée %d" % (attack_choice + 1)
	replay_bubble.reset_size()
	var top_left := Vector2i(replay_btn.get_screen_transform() * Vector2.ZERO)
	replay_bubble.popup(Rect2i(Vector2i(top_left.x, top_left.y - 220), Vector2i(400, 10)))
	await get_tree().process_frame
	replay_bubble.position = Vector2i(top_left.x, top_left.y - replay_bubble.size.y - 14)


func _warning_icon() -> Texture2D:
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24">
<path d="M12 3 L22 20.5 H2 Z" fill="#f5a524" stroke="#f5a524" stroke-width="2" stroke-linejoin="round"/>
<rect x="11" y="9" width="2" height="6.5" rx="1" fill="#1a1a1a"/><circle cx="12" cy="17.6" r="1.2" fill="#1a1a1a"/></svg>"""
	var img := Image.new()
	img.load_svg_from_string(svg)
	return ImageTexture.create_from_image(img)


func _set_out(show: bool) -> void:
	out_panel.visible = show
	_update_view_insets()
	if show:
		_reset_out_count()


func _reset_out_count() -> void:
	out_count = 0
	if out_badge != null:
		out_badge.visible = false


func _count_out() -> void:
	out_count = mini(out_count + 1, 50)
	out_badge_label.text = "50+" if out_count >= 50 else str(out_count)
	out_badge.visible = true


func _make_editor() -> CodeEdit:
	var e := CodeEdit.new()
	e.size_flags_vertical = Control.SIZE_EXPAND_FILL
	e.gutters_draw_line_numbers = true
	e.indent_use_spaces = true
	e.indent_size = 4
	e.indent_automatic = true
	e.auto_brace_completion_enabled = true
	e.highlight_current_line = true
	e.add_theme_font_size_override("font_size", 16)
	var hl := CodeHighlighter.new()
	hl.number_color = Color(0.95, 0.75, 0.4)
	hl.symbol_color = Color(0.8, 0.8, 0.85)
	hl.function_color = Color(0.45, 0.75, 1.0)
	hl.member_variable_color = Color(0.9, 0.9, 0.9)
	for kw in ["while", "if", "elif", "else", "for", "in", "and", "or", "not", "pass", "break", "continue", "def", "return", "True", "False", "None"]:
		hl.add_keyword_color(kw, Color(0.95, 0.5, 0.6))
	hl.add_color_region("#", "", Color(0.5, 0.55, 0.6), true)
	hl.add_color_region("\"", "\"", Color(0.6, 0.85, 0.5))
	hl.add_color_region("'", "'", Color(0.6, 0.85, 0.5))
	e.syntax_highlighter = hl
	e.code_completion_enabled = true
	e.code_completion_requested.connect(func(): _complete(e))
	e.text_changed.connect(func(): _maybe_complete(e))
	e.visible = false
	return e


## Autocomplétion : dès qu'on tape le début d'un nom, propose les fonctions du niveau,
## les mots-clés débloqués, les directions et les variables déjà écrites dans le programme.
func _maybe_complete(e: CodeEdit) -> void:
	var line := e.get_line(e.get_caret_line())
	var col := e.get_caret_column()
	var before := line.substr(0, col)
	if before.count("#") > 0 or before.count("\"") % 2 == 1:  # dans un commentaire ou une chaîne
		return
	var m := RegEx.create_from_string("[A-Za-z_][A-Za-z_0-9]*$").search(before)
	if m != null:
		e.request_code_completion()


func _complete(e: CodeEdit) -> void:
	var lv: Dictionary = levels[cur]
	var syn: Array = lv.get("syntaxe", [])
	var api: Array = _robot_api(open_robot)
	var cands: Dictionary = {}  # texte affiché -> [texte inséré, type]
	for f in api + Array(lv.get("acquis", [])):
		cands[f] = [f + ("()" if int(World.API_ARITY.get(f, 1)) == 0 else "("), CodeEdit.KIND_FUNCTION]
	for b in lv.get("builtins", []):
		cands[b] = [b + "(", CodeEdit.KIND_FUNCTION]
	if api.has("tourner") or api.has("deplacer") or api.has("regarder"):
		for d in ["nord", "sud", "est", "ouest"]:
			cands[d] = [d, CodeEdit.KIND_CONSTANT]
	var kws: Array = []
	if syn.has("boucle_while"):
		kws += ["while", "True", "False", "break"]
	if syn.has("boucle_for"):
		kws += ["for", "in", "range"]
	if syn.has("conditions"):
		kws += ["if", "elif", "else", "and", "or", "not", "True", "False"]
	for k in kws:
		if k == "range":
			continue
		cands[k] = [k, CodeEdit.KIND_PLAIN_TEXT]
	# variables : affectations et variables de boucle déjà présentes dans le programme
	for mm in RegEx.create_from_string("(?m)^\\s*([A-Za-z_][A-Za-z_0-9]*)\\s*=[^=]|\\bfor\\s+([A-Za-z_][A-Za-z_0-9]*)\\s+in\\b").search_all(e.text):
		var v := mm.get_string(1) if mm.get_string(1) != "" else mm.get_string(2)
		if not cands.has(v):
			cands[v] = [v, CodeEdit.KIND_VARIABLE]
	var line := e.get_line(e.get_caret_line()).substr(0, e.get_caret_column())
	var m := RegEx.create_from_string("[A-Za-z_][A-Za-z_0-9]*$").search(line)
	var prefix := m.get_string() if m != null else ""
	var names: Array = cands.keys()
	names.sort()
	var n := 0
	for name in names:
		if name.begins_with(prefix) and name != prefix:
			e.add_code_completion_option(cands[name][1], name, cands[name][0])
			n += 1
	if n > 0:
		e.update_code_completion_options(true)
	else:
		e.cancel_code_completion()


func _is_unlocked(i: int) -> bool:
	return unlock_all or i < unlocked or bool(levels[i].get("debug", false))


# ---------- fenêtre centrale (scénario, menu, aide, menu principal) ----------

func _build_modal() -> void:
	modal = Control.new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP  # bloque les clics sur le jeu derrière
	modal.visible = false
	add_child(modal)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(center)
	var panel := _panel()
	panel.get_theme_stylebox("panel").set_content_margin_all(22)
	panel.custom_minimum_size = Vector2(MODAL_W, 0)
	center.add_child(panel)
	modal_box = VBoxContainer.new()
	modal_box.add_theme_constant_override("separation", 12)
	panel.add_child(modal_box)
	# un clic en dehors de la fenêtre (ou la touche Échap) la ferme, sauf pour la confirmation de remise à zéro
	modal.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not panel.get_global_rect().has_point(ev.global_position) and not _modal_locked():
				_close_modal())


func _modal_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(cb)
	return b


func _modal_title(text: String, closable: bool) -> void:
	var row := HBoxContainer.new()
	modal_box.add_child(row)
	var t := _label(text)
	t.add_theme_font_size_override("font_size", 20)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	if closable:
		var x := Button.new()
		x.text = "✕"
		x.flat = true
		x.pressed.connect(_close_modal)
		row.add_child(x)


func _show_modal(kind: String) -> void:
	modal_kind = kind
	for c in modal_box.get_children():
		modal_box.remove_child(c)
		c.queue_free()
	match kind:
		"scenario":
			var lv_s: Dictionary = levels[cur]
			_modal_title("%s — %s" % [_tag(cur), lv_s.titre], false)
			var l := _label(String(lv_s.get("enonce", "")) if String(lv_s.get("enonce", "")) != "" else "Scénario à venir.")
			l.add_theme_font_size_override("font_size", 17)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(MODAL_W - 20, 0)
			modal_box.add_child(l)
			if int(lv_s.get("memoire", 0)) > 0:
				var m := _label("Mémoire du robot : %d caractères au maximum (commentaires non comptés)." % int(lv_s.memoire))
				m.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35))
				m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				m.custom_minimum_size = Vector2(MODAL_W - 20, 0)
				modal_box.add_child(m)
			modal_box.add_child(_modal_button("C'est parti", _close_modal))
		"reset_code":
			_modal_title("Remettre le code de départ ?", false)
			var warn := _label("Le programme de %s sera remplacé par le code de départ du niveau. Cette action est définitive." % _robot_name(open_robot))
			warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			warn.custom_minimum_size = Vector2(380, 0)
			modal_box.add_child(warn)
			modal_box.add_child(_modal_button("Remettre le code de départ", _do_reset_code))
			modal_box.add_child(_modal_button("Annuler", _close_modal))
		"menu":
			_modal_title("Menu", true)
			modal_box.add_child(_modal_button("Recommencer le niveau", _restart_level))
			modal_box.add_child(_modal_button("Aide", func(): _show_modal("aide")))
			modal_box.add_child(_modal_button("Retour à l'accueil", _show_title))
		"aide":
			_modal_title("Aide", true)
			var tabs := HBoxContainer.new()
			tabs.add_theme_constant_override("separation", 8)
			modal_box.add_child(tabs)
			for tb in [["interface", "L'interface"], ["python", "Python"], ["robot", "Le robot"]]:
				var b := _modal_button(tb[1], func(): help_tab = tb[0]; _show_modal("aide"))
				b.toggle_mode = true
				b.button_pressed = (help_tab == tb[0])
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				tabs.add_child(b)
			var sc := ScrollContainer.new()
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			sc.custom_minimum_size = Vector2(620, minf(360.0, maxf(120.0, get_viewport_rect().size.y - 260.0)))
			modal_box.add_child(sc)
			var rt := RichTextLabel.new()
			rt.bbcode_enabled = true
			rt.fit_content = true
			rt.scroll_active = false
			rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var mono := SystemFont.new()
			mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Courier New", "monospace"])
			mono.fallbacks = [preload("res://fonts/DejaVuSansMono.ttf")]
			rt.add_theme_font_override("mono_font", mono)
			rt.add_theme_color_override("default_color", Color(0.88, 0.9, 0.95))
			rt.text = _help_text(help_tab)
			sc.add_child(rt)
			modal_box.add_child(_modal_button("Retour", func(): _show_modal("menu")))
		"resultat":
			var rt := _label(String(result_info.title))
			rt.add_theme_font_size_override("font_size", 28)
			rt.add_theme_color_override("font_color", result_info.color)
			rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rt.custom_minimum_size = Vector2(0, 60)
			rt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			modal_box.add_child(rt)
			if result_info.title == "Échec":  # la cause de la défaite, pas pour une victoire
				var body := _label(String(result_info.text))
				body.add_theme_font_size_override("font_size", 17)
				body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				body.custom_minimum_size = Vector2(MODAL_W - 20, 0)
				modal_box.add_child(body)
			if result_info.next:
				modal_box.add_child(_modal_button("Suite" if levels[cur + 1].has("etiquette") else "Niveau suivant", func(): _select_level(cur + 1)))
			if not result_info.next:  # après une victoire suivie d'un autre niveau, on passe obligatoirement à la suite
				modal_box.add_child(_modal_button("Fermer", _close_modal))
		"nouvelle_partie":
			_modal_title("Nouvelle partie", true)
			var warn := _label("Ta partie en cours (niveaux débloqués et programmes) sera effacée. Cette action est définitive.")
			warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			warn.custom_minimum_size = Vector2(MODAL_W - 20, 0)
			modal_box.add_child(warn)
			modal_box.add_child(_modal_button("Effacer et commencer", _start_new_game))
			modal_box.add_child(_modal_button("Annuler", _close_modal))
		"principal":
			_modal_title("Choisir un niveau", true)
			# la liste défile si la fenêtre est trop petite pour tous les niveaux
			var lsc := ScrollContainer.new()
			lsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			lsc.custom_minimum_size = Vector2(0, minf(float(levels.size()) * 56.0, maxf(120.0, get_viewport_rect().size.y - 230.0)))
			modal_box.add_child(lsc)
			var lbox := VBoxContainer.new()
			lbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbox.add_theme_constant_override("separation", 12)
			lsc.add_child(lbox)
			for i in levels.size():
				var b := _modal_button("%s — %s" % [_tag(i), levels[i].titre], func(): _select_level(i))
				b.disabled = not _is_unlocked(i)
				lbox.add_child(b)
			var cb := CheckBox.new()
			cb.text = "Tout débloquer"
			cb.button_pressed = unlock_all
			cb.toggled.connect(func(on): unlock_all = on; _show_modal("principal"))
			modal_box.add_child(cb)
	modal.visible = true


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and modal.visible:
		if _modal_locked():
			return
		_close_modal()
		get_viewport().set_input_as_handled()


# Après une victoire suivie d'un autre niveau, la fenêtre de résultat ne se ferme pas : on passe obligatoirement à la suite.
func _modal_locked() -> bool:
	return modal.visible and modal_kind == "resultat" and bool(result_info.get("next", false))


func _close_modal() -> void:
	modal_kind = ""
	modal.visible = false


func _restart_level() -> void:
	_stop()
	console.clear()
	_reset_out_count()
	out_panel.visible = false
	_update_view_insets()
	attack_choice = -1
	_rebuild_attack_menu()
	var lv_view: Dictionary = levels[cur].duplicate()
	lv_view["apercu"] = true
	world = World.new(lv_view, {}, 0)
	view.world = world
	view.alpha = 1.0
	view.queue_redraw()
	_close_modal()


func _help_text(tab: String) -> String:
	var lv: Dictionary = levels[cur]
	var syn: Array = lv.get("syntaxe", [])
	var api: Array = lv.get("api", [])
	var t := ""
	match tab:
		"interface":
			t += "[b]L'entrepôt[/b]\nTon robot circule dans le couloir. Des voleurs forcent une fenêtre, volent un objet dans une salle puis essaient de ressortir avec : il doit les arrêter avant qu'ils ne sortent.\n\n"
			t += "[b]Programmer un robot[/b]\nClique sur un robot : son éditeur s'ouvre à gauche. Chaque robot a son propre programme. la petite boîte à outils déplie un rappel des fonctions du robot (un clic sur l'une d'elles l'insère dans ton code), ↻ remet le code de départ (après confirmation), ✕ ferme l'éditeur.\n\n"
			t += "[b]Lancer[/b]\n▶ Lancer (ou Ouverture, quand le magasin accueille des clients) démarre la journée. La petite flèche ▲ permet de choisir une nouvelle journée, ou de rejouer une ancienne (Journée 1, 2, 3…) pour déboguer : un rejeu ne valide pas le niveau. ■ Arrêter interrompt la simulation.\n\n"
			t += "[b]Vitesse[/b]\nLe bouton compteur règle la vitesse. La simulation est en pause tant qu'on n'a pas choisi.\n\n"
			t += "[b]Réflexion[/b]\nSi le programme calcule trop longtemps avant d'agir, le robot perd son tour : une bulle de pensée s'affiche au-dessus de lui.\n\n"
			t += "[b]Sorties[/b]\nLa fenêtre de droite affiche les print et les erreurs, toujours avec le nom du robot concerné.\n\n"
			t += "[b]Menu[/b]\nRecommencer le niveau, ouvrir cette aide, retourner au menu principal."
		"python":
			var store_api := api.has("deplacer")
			var mv := "deplacer(est)" if api.has("deplacer") or not api.has("avancer") else "avancer()"
			t += "[b]Un programme[/b]\nUn programme est une suite d'instructions, une par ligne, exécutées dans l'ordre. Appeler une fonction s'écrit avec des parenthèses :\n[code]%s[/code]" % mv + "\nUn # commence un commentaire, ignoré par l'ordinateur. L'indentation (4 espaces) compte : elle indique ce qui appartient à un bloc.\n\n"
			if "boucle_while" in syn:
				t += "[b]Répéter : while[/b]\n[code]while True:\n    %s[/code]" % mv + "\nTrue signifie « vrai, toujours » : le bloc indenté se répète sans fin.\n\n"
			if "conditions" in syn:
				var cond := "regarder(est) == \"mur\"" if store_api else "regarder() == \"mur\""
				var alt := "deplacer(ouest)" if store_api else "tourner(ouest)"
				t += "[b]Décider : if / elif / else[/b]\n[code]if %s:\n    %s\nelse:\n    %s[/code]\nOn compare avec ==, !=, <, <=, >, >= et on combine avec and, or, not. elif signifie « sinon si ».\n\n" % [cond, alt if store_api else mv, mv if store_api else alt]
			if "variables" in syn:
				t += "[b]Variables[/b]\n[code]n = 3\nwhile n > 0:\n    %s\n    n = n - 1[/code]" % mv + "\nUne variable garde une valeur ; on peut la modifier.\n\n"
			if "arithmetique" in syn:
				t += "[b]Calculs[/b]\n[code]+  -  *  //  %[/code]\n// est la division entière (7 // 2 vaut 3) et % le reste (7 % 2 vaut 1).\n\n"
			if "boucle_for" in syn:
				t += "[b]Répéter n fois : for[/b]\n[code]for i in range(3):\n    %s[/code]" % mv + "\n\n"
			t += "[color=gray]D'autres notions se débloquent au fil des niveaux.[/color]"
		"robot":
			t += "[b]Fonctions du robot (ce niveau)[/b]\n"
			for f in api:
				t += "• " + _api_doc(f) + "\n"
			for b in lv.get("builtins", []):
				if b == "print":
					t += "• print(...) : affiche dans la fenêtre des sorties\n"
				elif b == "range":
					t += "• range(n) : à utiliser avec for\n"
	return t


# ---------- niveaux ----------

func _save_editors() -> void:
	if cur < levels.size():
		for id in editors:
			if not fixed.get(id, false):
				codes[_key(id)] = editors[id].text


func _select_level(idx: int) -> void:
	if levels.is_empty():
		return
	_hide_title()
	_save_editors()
	_stop()
	cur = idx
	var lv: Dictionary = levels[cur]
	title_label.text = "Tutoriel" if String(lv.get("etiquette", "")).begins_with("Tuto") else _tag(cur)
	# magasin ouvert aux clients : on lance la journée en ouvrant les portes
	_update_run_label(false)
	# un éditeur par robot
	for id in boxes:
		boxes[id].queue_free()
	editors.clear()
	boxes.clear()
	views.clear()
	offs.clear()
	libs.clear()
	fixed.clear()
	marks.clear()
	open_robot = ""
	editor_panel.visible = false
	view.reset_view()
	_update_view_insets()
	for spec in lv.get("robots", [{"id": "robot", "nom": "Robot"}]):
		var box := VBoxContainer.new()
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.visible = false
		editor_holder.add_child(box)
		boxes[spec.id] = box
		var e := _make_editor()
		e.visible = true
		var src_fixed := _code_from(spec.get("fige", ""), spec.get("fige_robot", spec.id))
		fixed[spec.id] = spec.has("fige")
		libs[spec.id] = ""
		if spec.has("importe"):
			libs[spec.id] = _code_from(spec.importe.niveau, spec.importe.get("robot", spec.id))
			var lab := _wlabel("Tes fonctions, écrites au niveau « %s » (lecture seule) :" % _level_title(spec.importe.niveau))
			box.add_child(lab)
			var lv_lib := _ro_view(libs[spec.id])
			box.add_child(lv_lib)
			views[spec.id + "#lib"] = lv_lib
		if spec.get("lecture_seule", false):
			fixed[spec.id] = true
			e.text = ""
			e.editable = false
			e.visible = false
		elif fixed[spec.id]:
			box.add_child(_wlabel("Ton programme du niveau « %s », repris tel quel (lecture seule) :" % _level_title(spec.fige)))
			e.text = src_fixed
			e.editable = false
		else:
			e.text = codes.get(_key(spec.id), spec.get("code_initial", lv.code_initial))
		if spec.get("zone", "") == "fonctions":
			box.add_child(_label("Tes fonctions :"))
		elif spec.has("importe"):
			box.add_child(_label("Ton programme :"))
		e.text_changed.connect(_update_memory)
		box.add_child(e)
		editors[spec.id] = e
		views[spec.id] = e
		if spec.has("programme"):
			box.add_child(_wlabel("Programme principal, installé par Otto (lecture seule) :"))
			var pv := _ro_view(spec.programme)
			box.add_child(pv)
			views[spec.id + "#prog"] = pv
	console.clear()
	_reset_out_count()
	out_panel.visible = false
	_update_view_insets()
	attack_choice = -1
	_rebuild_attack_menu()
	var lv_view: Dictionary = lv.duplicate()
	lv_view["apercu"] = true  # avant le lancement : pas de voleurs tirés au hasard
	world = World.new(lv_view, {}, 0)
	view.world = world
	view.alpha = 1.0
	view.queue_redraw()
	mec_gauge.visible = world.mec_max > 0
	mec_gauge.queue_redraw()
	_update_clock()
	_show_modal("scenario")  # le scénario s'affiche au début du niveau


# ---------- éditeurs ----------

## Matériel d'un robot : le sien s'il en a un (la caméra), sinon celui du niveau.
func _robot_api(id: String) -> Array:
	for sp in levels[cur].get("robots", []):
		if sp.id == id and sp.has("api"):
			return sp.api
	return levels[cur].get("api", [])


func _wlabel(t: String) -> Label:
	var l := _label(t)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 100
	return l


## Programme d'un robot dans un autre niveau : celui que le joueur y a écrit, sinon la solution.
func _code_from(level_id: String, robot_id: String) -> String:
	if level_id == "":
		return ""
	if codes.has("%s/%s" % [level_id, robot_id]):
		return codes["%s/%s" % [level_id, robot_id]]
	for l in levels:
		if l.id == level_id:
			return l.get("solutions", {}).get(robot_id, "")
	return ""


func _level_title(level_id: String) -> String:
	for l in levels:
		if l.id == level_id:
			return l.get("titre", level_id)
	return level_id


## Morceau de programme en lecture seule (aussi haut que son texte, sans barre de défilement).
func _ro_view(text: String) -> CodeEdit:
	var v := _make_editor()
	v.visible = true
	v.text = text.strip_edges(false, true)
	v.editable = false
	v.highlight_current_line = false
	v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	v.scroll_fit_content_height = true
	v.add_theme_color_override("background_color", Color(0.10, 0.11, 0.14))
	v.add_theme_color_override("font_readonly_color", Color(0.78, 0.80, 0.86))
	return v


## D'où vient la ligne n du programme assemblé : [vue, ligne dans cette vue].
func _locate(id: String, line: int) -> Array:
	if not offs.has(id):
		return [id, line]
	var o: Dictionary = offs[id]
	if line <= int(o.get("nacq", 0)):
		return [id + "#acq", line]  # dans une fonction de la boîte à outils (pas affichée)
	if line <= int(o.nlib):
		return [id + "#lib", line - int(o.get("nacq", 0))]
	if line <= int(o.nlib) + int(o.ned):
		return [id, line - int(o.nlib)]
	return [id + "#prog", line - int(o.nlib) - int(o.ned)]


func _where(id: String, line: int) -> String:
	var lc := _locate(id, line)
	if String(lc[0]).ends_with("#prog"):
		return "programme d'Otto, ligne %d" % lc[1]
	if String(lc[0]).ends_with("#acq"):
		return "dans une fonction de ta boîte à outils"
	if String(lc[0]).ends_with("#lib"):
		return "tes fonctions reprises, ligne %d" % lc[1]
	return "ligne %d" % lc[1]

func _robot_name(id: String) -> String:
	for spec in levels[cur].get("robots", []):
		if spec.id == id:
			return spec.get("nom", id)
	return id


## L'entrepôt se centre dans l'espace laissé libre par l'éditeur et par les sorties.
## Documentation d'une fonction du robot (dans le magasin, regarder() voit des clients).
func _api_doc(f: String) -> String:
	var od: Dictionary = levels[cur].get("api_doc", {})  # (un niveau peut décrire autrement son matériel)
	if od.has(f):
		return String(od[f])
	if Interp.ACQUIS.has(f):
		return Interp.ACQUIS[f].doc
	if String(levels[cur].get("theme", "")) == "magasin" and World.API_DOC_MAGASIN.has(f):
		return World.API_DOC_MAGASIN[f]
	return World.API_DOC.get(f, f + "()")


func _update_view_insets() -> void:
	view.inset_left = editor_w if editor_panel.visible else 0.0
	view.inset_right = out_w if out_panel.visible else 0.0
	_update_follow()
	view.queue_redraw()


## Caméra automatique : tant que l'éditeur d'un robot est ouvert, la vue est centrée sur lui et le suit.
func _update_follow() -> void:
	view.set_follow(open_robot if (cam_follow and not cam_paused and editor_panel.visible and open_robot != "") else "")
	if cam_btn == null:
		return
	if not cam_follow:
		cam_btn.icon = tex_cam_off
		cam_btn.tooltip_text = "Caméra automatique désactivée (cliquer pour que la vue suive le robot)"
	elif cam_paused:
		cam_btn.icon = tex_cam_paused
		cam_btn.tooltip_text = "Caméra automatique suspendue car tu as déplacé la vue (cliquer pour reprendre le suivi ; il reprend aussi à la réouverture de l'éditeur)"
	else:
		cam_btn.icon = tex_cam_on
		cam_btn.tooltip_text = "Caméra automatique : la vue suit le robot (cliquer pour désactiver)"


func _open_editor(id: String) -> void:
	if not editors.has(id):
		return
	_close_modal()
	open_robot = id
	cam_paused = false  # la vue se remet à suivre le robot dès qu'on (ré)ouvre un éditeur
	for k in boxes:
		boxes[k].visible = (k == id)
		editors[k].editable = not running and not fixed.get(k, false)
	editor_title.text = "Programme — %s" % _robot_name(id)
	_refresh_toolbox()
	_update_memory()
	editor_panel.visible = true
	_update_view_insets()


## Mémoire du robot : « x caractères restants » (rouge si on dépasse). Les commentaires ne comptent pas.
func _update_memory() -> void:
	var lim := int(levels[cur].get("memoire", 0))
	mem_label.visible = lim > 0
	if lim <= 0 or not editors.has(open_robot):
		return
	var left := lim - Interp.chars_used(editors[open_robot].text)
	if left >= 0:
		mem_label.text = "%d caractère%s restant%s" % [left, "s" if left > 1 else "", "s" if left > 1 else ""]
		mem_label.add_theme_color_override("font_color", Color(0.65, 0.85, 0.65) if left > 10 else Color(1.0, 0.75, 0.35))
	else:
		mem_label.text = "Mémoire pleine : %d caractère%s en trop" % [-left, "s" if -left > 1 else ""]
		mem_label.add_theme_color_override("font_color", Color(0.95, 0.35, 0.35))


func _close_editor() -> void:
	open_robot = ""
	editor_panel.visible = false
	_update_view_insets()


func _on_reset_code() -> void:
	if open_robot != "" and not running:
		_show_modal("reset_code")


func _do_reset_code() -> void:
	if open_robot != "" and editors.has(open_robot) and not fixed.get(open_robot, false):
		var spec0 := {}
		for sp in levels[cur].get("robots", []):
			if sp.id == open_robot:
				spec0 = sp
		editors[open_robot].text = spec0.get("code_initial", levels[cur].code_initial)
	_close_modal()
	_update_memory()


# ---------- exécution ----------

func _on_run() -> void:
	var lv: Dictionary = levels[cur]
	_close_modal()
	_save_editors()
	_save_progress()
	_clear_marks()
	console.clear()
	_reset_out_count()
	var compiled := {}
	var mem_limit := int(lv.get("memoire", 0))
	for id in editors:
		var spec := {}
		for sp in lv.get("robots", []):
			if sp.id == id:
				spec = sp
		var res := Interp.compile_robot(lv, spec, editors[id].text, libs.get(id, ""))
		offs[id] = {"nlib": int(res.get("nlib", 0)), "ned": int(res.get("ned", 0)), "nacq": int(res.get("nacq", 0))}
		if mem_limit > 0 and Interp.chars_used(editors[id].text) > mem_limit:
			res = {"ok": false, "line": int(offs[id].nlib) + 1, "msg": "Mémoire pleine : le programme fait %d caractères, le robot n'en retient que %d. Raccourcis-le (une boucle peut aider)." % [Interp.chars_used(editors[id].text), mem_limit]}
		if not res.ok:
			# le jeu ne s'arrête pas : ce robot est simplement hors service (HS)
			_log("[color=tomato]%s — %s : %s[/color]" % [_robot_name(id), _where(id, res.line), _esc(res.msg)])
			_mark_line(id, res.line, ERROR_LINE)
			compiled[id] = null
		else:
			compiled[id] = res.code
	var list := _level_attacks()
	var attack: int
	var number: int
	run_replay = attack_choice >= 0 and attack_choice < list.size()
	if run_replay:
		attack = list[attack_choice]  # même numéro = exactement la même attaque
		number = attack_choice + 1
	else:
		attack = _new_attack_id()
		list.append(attack)
		number = list.size()
		_rebuild_attack_menu()
	world = World.new(lv, compiled, attack)
	view.world = world
	view.alpha = 1.0
	_set_running(true)
	timer = 0.0
	view.queue_redraw()


## Bouton de lancement : « ▶ Ouverture » (ou « ▶ Lancer ») avant le premier essai, puis une flèche
## qui tourne (« ↻ ») : on recommence la journée depuis le début.
func _update_run_label(started: bool) -> void:
	var store_open := int(levels[cur].get("clients", {}).get("nombre", 0)) > 0
	var icon := "↻" if started else "▶"
	btn_run.text = "%s  %s" % [icon, levels[cur].get("bouton", "Ouverture" if store_open else "Lancer")]


func _set_running(r: bool) -> void:
	if r:
		_update_run_label(true)
	running = r
	attack_btn.disabled = r
	for id in editors:
		editors[id].editable = not r and not fixed.get(id, false)


func _on_stop() -> void:
	_stop()


func _stop() -> void:
	_set_running(false)
	_clear_marks()


func _process(delta: float) -> void:
	if world != null and world.store:  # les passants marchent toujours, même avant l'ouverture
		var live := running and not sim_paused and modal_kind == ""
		view.deco_t += delta * (float(tps) if live else 1.0)
		view.ev_t += delta  # (curiosités : en temps réel, quelle que soit la vitesse du jeu)
		if not live:
			view.queue_redraw()
	if not running or world == null or sim_paused or modal_kind != "":
		return
	var interval := 1.0 / float(tps)
	timer += delta
	var guard := 0
	while timer >= interval and running and guard < 60:
		timer -= interval
		guard += 1
		world.tick()
		_drain_prints()
		if world.status != "en_cours":
			_finish()
			break
		for rb in world.robots:
			if not rb.hs:
				_mark_line(rb.id, rb.vm.last_line)
	view.alpha = clampf(timer / interval, 0.0, 1.0) if running else 1.0
	view.queue_redraw()
	mec_gauge.queue_redraw()
	_update_clock()


## Échappe les crochets pour que le texte ne soit pas pris pour du BBCode.
func _esc(t: String) -> String:
	return t.replace("[", "[lb]")


func _drain_prints() -> void:
	for e in world.events:
		_log("[color=tomato]%s — %s : %s[/color]" % [e.nom, _where(e.id, e.line), _esc(str(e.msg))])
		_mark_line(e.id, e.line, ERROR_LINE)
	world.events.clear()
	for m in world.events_info:
		_log("[color=#f5c96b]%s[/color]" % _esc(str(m)))
	world.events_info.clear()
	for rb in world.robots:
		var vm = rb.vm
		for line in vm.printed:
			_log("[color=#9fd0ff]%s ›[/color] %s" % [rb.nom, _esc(str(line))])
		vm.printed.clear()


func _finish() -> void:
	_set_running(false)
	view.alpha = 1.0
	view.queue_redraw()
	var broken: Array = []
	for rb in world.robots:
		if rb.hs:
			broken.append(rb.nom)
	var info := {"text": world.message, "replay": run_replay, "next": false, "hs": ", ".join(broken)}
	if world.status == "victoire":
		info["title"] = "Victoire !"
		info["color"] = Color.LIGHT_GREEN
		if not run_replay:
			if cur + 1 == unlocked and unlocked < levels.size():
				unlocked += 1
				info["unlocked"] = unlocked
			info["next"] = cur + 1 < levels.size() and not bool(levels[cur + 1].get("debug", false))
			_save_progress()
	else:
		info["title"] = "Échec"
		info["color"] = Color.ORANGE
	result_info = info
	_show_modal("resultat")


## Ajoute une ligne aux sorties. La fenêtre ne s'ouvre jamais toute seule : si elle est fermée,
## la pastille rouge du bouton « Sorties » compte les nouvelles lignes (erreurs comprises).
func _log(bb: String) -> void:
	console.append_text(bb + "\n")
	if not out_panel.visible:
		_count_out()


# ---------- surlignage de la ligne courante ----------

func _clear_marks() -> void:
	for id in marks:
		var e: CodeEdit = views.get(id)
		if e != null and marks[id] >= 0 and marks[id] < e.get_line_count():
			e.set_line_background_color(marks[id], Color(0, 0, 0, 0))
	marks.clear()


func _mark_line(rid: String, line_glob: int, color := Color(0.3, 0.5, 0.9, 0.25)) -> void:
	var lc := _locate(rid, line_glob)
	var id: String = lc[0]
	var line_1based: int = lc[1]
	# une seule ligne surlignée par robot, quel que soit le morceau où elle se trouve
	for k in [rid, rid + "#lib", rid + "#prog"]:
		if k != id and marks.has(k):
			var ek: CodeEdit = views.get(k)
			if ek != null and marks[k] >= 0 and marks[k] < ek.get_line_count():
				ek.set_line_background_color(marks[k], Color(0, 0, 0, 0))
			marks.erase(k)
	var e: CodeEdit = views.get(id)
	if e == null:
		return
	if marks.has(id) and marks[id] >= 0 and marks[id] < e.get_line_count():
		e.set_line_background_color(marks[id], Color(0, 0, 0, 0))
	var i := line_1based - 1
	if i >= 0 and i < e.get_line_count():
		e.set_line_background_color(i, color)
		marks[id] = i
