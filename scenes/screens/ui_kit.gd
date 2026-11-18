class_name UiKit
## Shared palette + small UI builder helpers for The Library's menu/screen
## system. Colors/shapes come from whichever theme OptionsStore.theme names
## (see THEMES below) -- apply_theme() repoints the static vars every call
## site already reads (UiKit.PANEL_BG, UiKit.ACCENT, ...), so switching
## themes needs ZERO changes at any of those call sites across the project:
## they just read whatever's current the next time they build something.
## Only a screen that's built ONCE and stays resident (PauseMenu) needs to
## explicitly restyle its already-built Buttons/panel -- see restyle_button()/
## restyle_tab_button() and PauseMenu._on_theme_changed().

## One entry per selectable theme (OptionsStore.THEMES lists the same ids for
## the Options picker). "cozy" is the project default -- see
## OptionsStore.DEFAULT_THEME. Keys mirror the static vars below exactly;
## `btn_*` is the look of a normal (primary) button, `btn2_*` a secondary/
## outline one (see button()'s `secondary` param -- used for back/cancel/quit
## actions so they read as the LESS prominent choice next to a primary one).
const THEMES := {
	&"cozy": {
		"bg": Color("#17171c"), "panel_bg": Color("#f4e8d0"), "panel_border": Color("#6b4a30"), "panel_radius": 16, "panel_border_width": 2,
		"accent": Color("#a3652c"), "text": Color("#4a3423"), "locked": Color("#8a6f52"),
		"btn_radius": 999, "btn_border_width": 2,
		"btn_fill": Color("#d98f4e"), "btn_fill_hover": Color("#e39f5f"), "btn_fill_pressed": Color("#c67f3e"), "btn_border": Color("#a3652c"), "btn_text": Color("#2e1b0d"),
		"btn2_fill": Color("#f4e8d0"), "btn2_fill_hover": Color("#ecd9b3"), "btn2_fill_pressed": Color("#e2cda3"), "btn2_text": Color("#6b4a30"),
		"tab_active_bg": Color("#f4e8d0"), "tab_active_text": Color("#6b4a30"), "tab_inactive_bg": Color("#caa06b"), "tab_inactive_text": Color("#5a3d24"),
	},
	&"arcade": {
		"bg": Color("#17171c"), "panel_bg": Color("#24242b"), "panel_border": Color(0.498, 0.839, 1.0, 0.3), "panel_radius": 10, "panel_border_width": 2,
		"accent": Color("#7fd6ff"), "text": Color("#e6e6e6"), "locked": Color("#6f6f7a"),
		"btn_radius": 10, "btn_border_width": 1,
		"btn_fill": Color("#7fd6ff"), "btn_fill_hover": Color("#a3e4ff"), "btn_fill_pressed": Color("#63b8e0"), "btn_border": Color("#7fd6ff"), "btn_text": Color("#10222b"),
		"btn2_fill": Color(0, 0, 0, 0), "btn2_fill_hover": Color(0.498, 0.839, 1.0, 0.08), "btn2_fill_pressed": Color(0.498, 0.839, 1.0, 0.16), "btn2_text": Color("#cfd3d8"),
		"tab_active_bg": Color("#24242b"), "tab_active_text": Color("#7fd6ff"), "tab_inactive_bg": Color("#1c1c22"), "tab_inactive_text": Color("#9a9aa5"),
	},
	&"pixel": {
		"bg": Color("#17171c"), "panel_bg": Color("#1e1b2e"), "panel_border": Color("#0d0b14"), "panel_radius": 0, "panel_border_width": 2,
		"accent": Color("#ffe066"), "text": Color("#e6e6e6"), "locked": Color("#8b86a8"),
		"btn_radius": 0, "btn_border_width": 3,
		"btn_fill": Color("#ffe066"), "btn_fill_hover": Color("#fff0a3"), "btn_fill_pressed": Color("#d9bb52"), "btn_border": Color("#0d0b14"), "btn_text": Color("#2a2210"),
		"btn2_fill": Color("#2a2640"), "btn2_fill_hover": Color("#352f52"), "btn2_fill_pressed": Color("#221f36"), "btn2_text": Color("#cfc9ec"),
		"tab_active_bg": Color("#1e1b2e"), "tab_active_text": Color("#ffe066"), "tab_inactive_bg": Color("#2a2640"), "tab_inactive_text": Color("#9d97c4"),
	},
	# Retro PC green: a phosphor-terminal look, chunkier border widths than the
	# other 3 themes (panel 4px / buttons 3px vs. their 2-3px) since that's
	## part of the look, not an oversight -- an intentional final look.
	&"retro": {
		"bg": Color("#05100b"), "panel_bg": Color("#0c1f16"), "panel_border": Color("#5affc2"), "panel_radius": 4, "panel_border_width": 4,
		"accent": Color("#5affc2"), "text": Color("#8fe6c4"), "locked": Color("#5f8f7a"),
		"btn_radius": 2, "btn_border_width": 3,
		"btn_fill": Color("#123524"), "btn_fill_hover": Color("#1c4a34"), "btn_fill_pressed": Color("#0d2a1c"), "btn_border": Color("#5affc2"), "btn_text": Color("#baffe4"),
		"btn2_fill": Color(0, 0, 0, 0), "btn2_fill_hover": Color(0.353, 1.0, 0.761, 0.08), "btn2_fill_pressed": Color(0.353, 1.0, 0.761, 0.16), "btn2_text": Color("#8fe6c4"),
		"tab_active_bg": Color("#0c1f16"), "tab_active_text": Color("#5affc2"), "tab_inactive_bg": Color("#081812"), "tab_inactive_text": Color("#4d7c68"),
	},
	# Cute: a light beige panel (not pink -- after seeing an
	# all-pink first pass) with pink kept only as the accent/outline/button
	# color, plus the roundest panel_radius of any theme (24) for the bubbly
	# feel.
	&"cute": {
		"bg": Color("#241620"), "panel_bg": Color("#f6e7d8"), "panel_border": Color("#ff8fc7"), "panel_radius": 24, "panel_border_width": 2,
		"accent": Color("#b82c74"), "text": Color("#6b4550"), "locked": Color("#85604f"),
		"btn_radius": 999, "btn_border_width": 2,
		"btn_fill": Color("#ffb3d9"), "btn_fill_hover": Color("#ffc7e3"), "btn_fill_pressed": Color("#ff9dc9"), "btn_border": Color("#ff5fa8"), "btn_text": Color("#4f1f3a"),
		"btn2_fill": Color("#f6e7d8"), "btn2_fill_hover": Color("#efdcc9"), "btn2_fill_pressed": Color("#e8d0ba"), "btn2_text": Color("#6b4550"),
		"tab_active_bg": Color("#f6e7d8"), "tab_active_text": Color("#b82c74"), "tab_inactive_bg": Color("#e9c9b8"), "tab_inactive_text": Color("#8a5a55"),
	},
	# Parchment: an aged fantasy-map scroll -- tan paper, dark sepia ink
	# borders (chunky, like a map's drawn frame), near-square corners, and a
	# cartographer's red as the accent.
	&"parchment": {
		"bg": Color("#1c140b"), "panel_bg": Color("#ead7a8"), "panel_border": Color("#4a3018"), "panel_radius": 3, "panel_border_width": 4,
		"accent": Color("#9c2f1f"), "text": Color("#3a2814"), "locked": Color("#6e5a36"),
		"btn_radius": 3, "btn_border_width": 3,
		"btn_fill": Color("#d8bb7c"), "btn_fill_hover": Color("#e3c88f"), "btn_fill_pressed": Color("#c8a967"), "btn_border": Color("#4a3018"), "btn_text": Color("#3a2814"),
		"btn2_fill": Color("#ead7a8"), "btn2_fill_hover": Color("#dfc88f"), "btn2_fill_pressed": Color("#d3b97c"), "btn2_text": Color("#4a3018"),
		"tab_active_bg": Color("#ead7a8"), "tab_active_text": Color("#9c2f1f"), "tab_inactive_bg": Color("#c9ab6c"), "tab_inactive_text": Color("#5a4020"),
	},
	# Web Light / Web Dark: a plain, flat website-GUI pair (thin 1px borders,
	# small radius, a single violet accent, filled primary buttons).
	# Dark is the neutral-gray equivalent of Light -- same shapes, only the
	# palette flips.
	&"web_light": {
		"bg": Color("#17171c"), "panel_bg": Color("#ffffff"), "panel_border": Color("#d0d7de"), "panel_radius": 6, "panel_border_width": 1,
		"accent": Color("#6639ba"), "text": Color("#1f2328"), "locked": Color("#8c959f"),
		"btn_radius": 6, "btn_border_width": 1,
		"btn_fill": Color("#6639ba"), "btn_fill_hover": Color("#5a32a3"), "btn_fill_pressed": Color("#4c2889"), "btn_border": Color("#6639ba"), "btn_text": Color("#ffffff"),
		"btn2_fill": Color("#f6f8fa"), "btn2_fill_hover": Color("#eaeef2"), "btn2_fill_pressed": Color("#dde3ea"), "btn2_text": Color("#24292f"),
		"tab_active_bg": Color("#ffffff"), "tab_active_text": Color("#6639ba"), "tab_inactive_bg": Color("#eaeef2"), "tab_inactive_text": Color("#57606a"),
	},
	&"web_dark": {
		"bg": Color("#0d1117"), "panel_bg": Color("#2b2f36"), "panel_border": Color("#454b54"), "panel_radius": 6, "panel_border_width": 1,
		"accent": Color("#b392f0"), "text": Color("#e6e8eb"), "locked": Color("#7d8590"),
		"btn_radius": 6, "btn_border_width": 1,
		"btn_fill": Color("#7b47d6"), "btn_fill_hover": Color("#8957e5"), "btn_fill_pressed": Color("#6a39bf"), "btn_border": Color("#8957e5"), "btn_text": Color("#ffffff"),
		"btn2_fill": Color("#363b43"), "btn2_fill_hover": Color("#40464f"), "btn2_fill_pressed": Color("#2f343b"), "btn2_text": Color("#e6e8eb"),
		"tab_active_bg": Color("#2b2f36"), "tab_active_text": Color("#b392f0"), "tab_inactive_bg": Color("#22262c"), "tab_inactive_text": Color("#9198a1"),
	},
	# Velvet: crimson + black with a rosa mexicano accent (swapped in from an
	# earlier gold pass that didn't land) -- name's a placeholder, rename
	# freely if a better one comes up.
	&"velvet": {
		"bg": Color("#0d0507"), "panel_bg": Color("#1a0a0f"), "panel_border": Color("#7a1f2b"), "panel_radius": 6, "panel_border_width": 2,
		"accent": Color("#e4007c"), "text": Color("#e6d2b8"), "locked": Color("#9a7078"),
		"btn_radius": 4, "btn_border_width": 2,
		"btn_fill": Color("#5c1420"), "btn_fill_hover": Color("#7a1c2c"), "btn_fill_pressed": Color("#430e17"), "btn_border": Color("#e4007c"), "btn_text": Color("#f3e3c4"),
		"btn2_fill": Color(0, 0, 0, 0), "btn2_fill_hover": Color(0.894, 0.0, 0.486, 0.08), "btn2_fill_pressed": Color(0.894, 0.0, 0.486, 0.16), "btn2_text": Color("#d8b98a"),
		"tab_active_bg": Color("#1a0a0f"), "tab_active_text": Color("#e4007c"), "tab_inactive_bg": Color("#120609"), "tab_inactive_text": Color("#7a5a5e"),
	},
}

## Fallback values (the "arcade" theme, the project's original look) so these
## are never garbage before OptionsStore._ready() calls apply_theme() with
## the saved/default theme -- OptionsStore is an autoload, so that always
## happens before any menu is actually built, but a stray direct read of a
## static var before that shouldn't see nonsense either.
static var THEME_ID: StringName = &"arcade"
static var BG := Color("#17171c")
static var PANEL_BG := Color("#24242b")
static var PANEL_BORDER := Color(0.498, 0.839, 1.0, 0.3)
static var PANEL_RADIUS := 10
static var ACCENT := Color("#7fd6ff")
static var TEXT := Color("#e6e6e6")
static var LOCKED := Color("#6f6f7a")
static var BTN_RADIUS := 10
static var BTN_BORDER_WIDTH := 1
static var BTN_FILL := Color("#7fd6ff")
static var BTN_FILL_HOVER := Color("#a3e4ff")
static var BTN_FILL_PRESSED := Color("#63b8e0")
static var BTN_BORDER := Color("#7fd6ff")
static var BTN_TEXT := Color("#10222b")
static var BTN2_FILL := Color(0, 0, 0, 0)
static var BTN2_FILL_HOVER := Color(0.498, 0.839, 1.0, 0.08)
static var BTN2_FILL_PRESSED := Color(0.498, 0.839, 1.0, 0.16)
static var BTN2_TEXT := Color("#cfd3d8")
static var TAB_ACTIVE_BG := Color("#24242b")
static var TAB_ACTIVE_TEXT := Color("#7fd6ff")
static var TAB_INACTIVE_BG := Color("#1c1c22")
static var TAB_INACTIVE_TEXT := Color("#9a9aa5")

## Shared body/button/label text size across the menu system, matching the
## Keybinds tab's rows (which never override font_size, so they render at
## the project theme's default_font_size). Kept as one constant so it stays
## a single source of truth rather than each caller guessing the same
## number. Doesn't apply to purpose-built title/description text (splash
## screen, Main Menu title, Choose World Type's per-card title/description)
## which intentionally sit outside this shared size for layout/hierarchy
## reasons.
const TEXT_SIZE := 24


## Repoints every static var above from THEMES[id] (falling back to
## "arcade" for an unknown id). Called once at boot by OptionsStore._apply()
## and again on every OptionsStore.set_theme() -- see that autoload. A
## freshly-built screen (anything opened via ScreenBase.open(), i.e. almost
## everything except PauseMenu) automatically picks up whatever's current
## just by reading these vars at build time; PauseMenu is the one resident
## exception, see restyle_button()/restyle_tab_button() and its own
## _on_theme_changed().
static func apply_theme(id: StringName) -> void:
	var t: Dictionary = THEMES.get(id, THEMES[&"arcade"])
	THEME_ID = id if THEMES.has(id) else &"arcade"
	BG = t["bg"]
	PANEL_BG = t["panel_bg"]
	PANEL_BORDER = t["panel_border"]
	PANEL_RADIUS = t["panel_radius"]
	PANEL_BORDER_WIDTH = t["panel_border_width"]
	ACCENT = t["accent"]
	TEXT = t["text"]
	LOCKED = t["locked"]
	BTN_RADIUS = t["btn_radius"]
	BTN_BORDER_WIDTH = t["btn_border_width"]
	BTN_FILL = t["btn_fill"]
	BTN_FILL_HOVER = t["btn_fill_hover"]
	BTN_FILL_PRESSED = t["btn_fill_pressed"]
	BTN_BORDER = t["btn_border"]
	BTN_TEXT = t["btn_text"]
	BTN2_FILL = t["btn2_fill"]
	BTN2_FILL_HOVER = t["btn2_fill_hover"]
	BTN2_FILL_PRESSED = t["btn2_fill_pressed"]
	BTN2_TEXT = t["btn2_text"]
	TAB_ACTIVE_BG = t["tab_active_bg"]
	TAB_ACTIVE_TEXT = t["tab_active_text"]
	TAB_INACTIVE_BG = t["tab_inactive_bg"]
	TAB_INACTIVE_TEXT = t["tab_inactive_text"]


## `text` is looked up through Loc.t() -- pass the Spanish source string
## (the project default) and it auto-translates when OptionsStore.language
## is "en". See scenes/screens/loc.gd.
##
## `color` is almost always one of the theme statics above (TEXT/ACCENT/
## LOCKED), passed as a plain Color value -- since a resident screen (only
## PauseMenu today) builds its labels once and a theme change needs to
## recolor them later, this tags the Label with WHICH static it matched at
## build time (see restyle_label()/retheme_tree()) so that later pass knows
## what to re-read without every one of this function's ~40 call sites
## needing to say so itself. A one-off literal color (an HP bar's red, say)
## just doesn't match any of the three and is correctly left untagged --
## retheme_tree() leaves it alone.
static func label(text: String, size: int = TEXT_SIZE, color: Color = TEXT) -> Label:
	var l := Label.new()
	Loc.bind(l, text)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if color == ACCENT:
		l.set_meta("uikit_role_color", "accent")
	elif color == LOCKED:
		l.set_meta("uikit_role_color", "locked")
	elif color == TEXT:
		l.set_meta("uikit_role_color", "text")
	return l


static func body_text(text: String, size := TEXT_SIZE, color: Color = TEXT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## `secondary` gives it the LESS prominent look (outline/ghost instead of a
## filled primary button) -- used for back/cancel/quit actions so they don't
## visually compete with whatever the primary action on the same screen is.
static func button(text: String, size := TEXT_SIZE, secondary := false) -> Button:
	var b := Button.new()
	Loc.bind(b, text)
	b.custom_minimum_size = Vector2(220, 0)
	b.add_theme_font_size_override("font_size", size)
	style_button(b, secondary)
	return b


static func spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


static func tab_button(text: String) -> Button:
	var b := Button.new()
	Loc.bind(b, text)
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(140, 40)
	b.add_theme_font_size_override("font_size", TEXT_SIZE)
	b.focus_mode = Control.FOCUS_NONE
	style_tab_button(b)
	return b


## A themed panel background (bg/border/rounded corners, all from whichever
## theme is current) -- shared by ScreenBase.build_panel() and every screen
## that builds its own outer PanelContainer by hand (ShopScreen, GiftScreen,
## CraftingScreen, MinigameLauncher) instead of going through ScreenBase, so
## all of them stay visually one family under every theme.
## Theme-driven like BTN_BORDER_WIDTH (Retro's is thicker, 4px, than the other
## themes' 2px -- part of its chunky-terminal look). PauseMenu reuses this
## exact value to sink TabStrip into Panel's top edge by that many px (see
## _tab_stylebox()'s `seamless_bottom` + PauseMenu._position_tab_strip_above_
## panel()), so the active tab's own (now borderless) bottom edge draws over
## Panel's top border instead of leaving a seam next to it -- since this can
## now change live on a theme switch, PauseMenu._on_theme_changed() re-calls
## _position_tab_strip_above_panel() too, not just the panel restyle.
static var PANEL_BORDER_WIDTH := 2.0


static func panel_stylebox(margin: float = 24.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = PANEL_BORDER
	sb.set_border_width_all(PANEL_BORDER_WIDTH)
	sb.set_corner_radius_all(PANEL_RADIUS)
	sb.set_content_margin_all(margin)
	# Opt-in marker for ThemeFx: draws this theme's texture/gradient finish
	# over any PanelContainer using this stylebox.
	sb.set_meta("uikit_fx", true)
	return sb


## Builds one of the 4 Button state styleboxes (normal/hover/pressed/
## disabled) -- a plain filled rounded rect, radius/border width from the
## current theme.
static func _button_stylebox(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(BTN_BORDER_WIDTH)
	sb.set_corner_radius_all(BTN_RADIUS)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	return sb


## Applies the current theme's button look to an already-built Button --
## what button() calls at construction time, and what retheme_tree() calls
## again on every already-built Button when the theme changes under a
## resident screen (PauseMenu). Stashes `secondary` as meta so a later
## restyle_button() call (which only gets the Button, not the flag it was
## built with) knows which of the two palettes to reapply.
static func style_button(b: Button, secondary: bool = false) -> void:
	b.set_meta("uikit_role", "button")
	b.set_meta("uikit_secondary", secondary)
	var fill: Color = BTN2_FILL if secondary else BTN_FILL
	var fill_hover: Color = BTN2_FILL_HOVER if secondary else BTN_FILL_HOVER
	var fill_pressed: Color = BTN2_FILL_PRESSED if secondary else BTN_FILL_PRESSED
	# A secondary/outline button shares PANEL_BORDER (not its own knob) so its
	# line color always matches whatever panel it sits next to/inside (e.g.
	# Choose World Type's Volver under the two card panels) -- a separately
	# tuned btn2 border drifted out of sync with PANEL_BORDER in Arcade
	# specifically (neutral gray vs. the panels' cyan-tinted border).
	var border: Color = PANEL_BORDER if secondary else BTN_BORDER
	var text_color: Color = BTN2_TEXT if secondary else BTN_TEXT
	b.add_theme_stylebox_override("normal", _button_stylebox(fill, border))
	b.add_theme_stylebox_override("hover", _button_stylebox(fill_hover, border))
	b.add_theme_stylebox_override("pressed", _button_stylebox(fill_pressed, border))
	b.add_theme_stylebox_override("focus", _button_stylebox(fill, ACCENT))
	b.add_theme_stylebox_override("disabled", _button_stylebox(PANEL_BG, LOCKED))
	b.add_theme_color_override("font_color", text_color)
	b.add_theme_color_override("font_hover_color", text_color)
	b.add_theme_color_override("font_pressed_color", text_color)
	b.add_theme_color_override("font_focus_color", text_color)
	b.add_theme_color_override("font_disabled_color", LOCKED)


## Re-applies style_button() to a Button built by an EARLIER call to
## button() -- see PauseMenu._on_theme_changed(). Reads back the `secondary`
## flag style_button() stashed on it, so a resident screen doesn't need to
## remember which buttons were secondary itself.
static func restyle_button(b: Button) -> void:
	style_button(b, b.get_meta("uikit_secondary", false))


## Tab styleboxes only round the TOP corners (they sit flush against the
## content panel below them, like a sticking-out folder tab) -- the inactive/
## active look is which of the two `pressed` states a toggle-mode Button is
## currently in, not a separate widget. `seamless_bottom` (the active look
## only) drops the bottom border so it doesn't draw a seam against Panel's
## own top border once TabStrip is sunk PANEL_BORDER_WIDTH px into Panel
## (see PauseMenu._position_tab_strip_above_panel()) -- TAB_ACTIVE_BG matches
## PANEL_BG in every theme specifically so that overlap reads as one
## continuous fill instead of two panels touching.
static func _tab_stylebox(fill: Color, seamless_bottom: bool = false) -> StyleBoxFlat:
	var sb := _button_stylebox(fill, PANEL_BORDER)
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	# Smaller than a regular button's own content margins (10 top/bottom) --
	# tab_button() fixes the button height at 40px itself (see UiKit.
	# tab_button()), and the full 10+10 pushes the stylebox's own required
	# minimum height past that, growing the whole TabStrip (verified by
	# tests/save_test.gd's own "Inventario fits its area with no dead space"
	# check, which this exact regression broke once already).
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	if seamless_bottom:
		sb.border_width_bottom = 0
	return sb


static func style_tab_button(b: Button) -> void:
	b.set_meta("uikit_role", "tab")
	var inactive := _tab_stylebox(TAB_INACTIVE_BG)
	var active := _tab_stylebox(TAB_ACTIVE_BG, true)
	b.add_theme_stylebox_override("normal", inactive)
	b.add_theme_stylebox_override("hover", inactive)
	b.add_theme_stylebox_override("pressed", active)
	b.add_theme_stylebox_override("hover_pressed", active)
	b.add_theme_stylebox_override("focus", active)
	b.add_theme_color_override("font_color", TAB_INACTIVE_TEXT)
	b.add_theme_color_override("font_hover_color", TAB_INACTIVE_TEXT)
	b.add_theme_color_override("font_pressed_color", TAB_ACTIVE_TEXT)
	b.add_theme_color_override("font_hover_pressed_color", TAB_ACTIVE_TEXT)
	b.add_theme_color_override("font_focus_color", TAB_ACTIVE_TEXT)


## Re-applies style_tab_button() to a Button built by an EARLIER call to
## tab_button() -- see TabStrip.restyle()/PauseMenu._on_theme_changed().
static func restyle_tab_button(b: Button) -> void:
	style_tab_button(b)


## `text` is looked up through Loc.t() same as button()/tab_button().
static func check_button(text: String) -> CheckButton:
	var cb := CheckButton.new()
	Loc.bind(cb, text)
	cb.add_theme_font_size_override("font_size", TEXT_SIZE)
	style_check_button(cb)
	return cb


## CheckButton was previously left at the engine's own default font colors
## (built via a raw CheckButton.new(), never routed through UiKit) -- fine on
## Arcade/Pixel's dark backgrounds by accident, but the default is a pale
## near-white that's almost unreadable against Cozy's cream panel (PauseMenu's
## Devtools tab, OptionsScreen's "Pantalla completa"). TEXT already resolves
## to a dark color in Cozy specifically for this kind of body text.
##
## button_checked_color is CheckButton's own dedicated theme color for its
## toggle switch's CHECKED-state icon (found via ThemeDB.get_default_theme().
## get_color_list("CheckButton") -- the icon theme slots are actually named
## "checked"/"unchecked", not "on"/"off", and the generic Button icon_*_color
## overrides don't touch them at all). Recoloring only the checked state to
## ACCENT (leaving unchecked at the engine default gray) reads as "this
## toggle is ON, in this theme's color" instead of always-white regardless of
## theme/pressed state.
static func style_check_button(cb: CheckButton) -> void:
	cb.set_meta("uikit_role", "check")
	cb.add_theme_color_override("font_color", TEXT)
	cb.add_theme_color_override("font_hover_color", TEXT)
	cb.add_theme_color_override("font_pressed_color", TEXT)
	cb.add_theme_color_override("font_focus_color", TEXT)
	cb.add_theme_color_override("font_disabled_color", LOCKED)
	cb.add_theme_color_override("button_checked_color", ACCENT)


## Re-applies style_check_button() to a CheckButton built by an earlier call
## to check_button() -- see retheme_tree().
static func restyle_check_button(cb: CheckButton) -> void:
	style_check_button(cb)


## Re-applies whichever of style_button()/style_tab_button()/
## style_check_button() a Button was originally built with (see their own
## `uikit_role` meta) -- see retheme_tree(), which is what actually calls
## this over a live tree. Without the "check" branch, a live theme switch
## would route a CheckButton through restyle_button() (the default case)
## instead, which paints it with a REGULAR filled-button stylebox -- wrong
## for a toggle switch, and inconsistent with how it looks freshly built.
static func restyle_any(b: Button) -> void:
	match b.get_meta("uikit_role", "button"):
		"tab":
			restyle_tab_button(b)
		"check":
			restyle_check_button(b)
		_:
			restyle_button(b)


## A themed pill/rect track + solid fill for a ProgressBar (health bars,
## gauges, ...) -- track color/border/corner radius come from the current
## theme (radius mirrors BTN_RADIUS so a bar reads as "the same family" as
## this theme's buttons: pill in Cozy, rounded in Arcade, square in Pixel),
## `fill_color` is the bar's own fixed meaning-color (HP red, say) that
## should NOT change across themes, same as InventorySlot's item art never
## re-themes even though its border does.
static func style_progress_bar(bar: ProgressBar, fill_color: Color) -> void:
	bar.set_meta("uikit_role", "progress")
	bar.set_meta("uikit_fill_color", fill_color)
	var radius: int = mini(BTN_RADIUS, 8)
	var track := StyleBoxFlat.new()
	track.bg_color = PANEL_BG.darkened(0.35)
	track.border_color = PANEL_BORDER
	track.set_border_width_all(BTN_BORDER_WIDTH)
	track.set_corner_radius_all(radius)
	bar.add_theme_stylebox_override("background", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(radius)
	bar.add_theme_stylebox_override("fill", fill)


## Re-applies style_progress_bar() to a bar built by an earlier call to it,
## reading back the `fill_color` it stashed as meta -- see the in-game HUDs'
## own _apply_theme_chrome()/theme_changed hookups (ProgressBar isn't part of
## retheme_tree()'s generic sweep, same reasoning as Panel chrome below it).
static func restyle_progress_bar(bar: ProgressBar) -> void:
	style_progress_bar(bar, bar.get_meta("uikit_fill_color", Color.WHITE))


## A plain Label built outside label() (its text is set later, say) joins the theme's
## TEXT color, and follows it when the theme changes. Without this it keeps the engine's
## default light font, unreadable on a light panel.
static func tag_text(l: Label) -> Label:
	l.add_theme_color_override("font_color", TEXT)
	l.set_meta("uikit_role_color", "text")
	return l


## The color of a short "it worked" status line, readable on the current panel.
static func good_color() -> Color:
	var light_panel := PANEL_BG.get_luminance() > 0.4
	return Color(0.1, 0.42, 0.18) if light_panel else Color(0.7, 1, 0.7)


## Re-applies whichever theme color a Label's `color` matched at build time
## (see label()'s own doc comment) -- a no-op for a Label that was given a
## one-off literal color instead of a theme static.
static func restyle_label(l: Label) -> void:
	match l.get_meta("uikit_role_color", ""):
		"accent": l.add_theme_color_override("font_color", ACCENT)
		"locked": l.add_theme_color_override("font_color", LOCKED)
		"text": l.add_theme_color_override("font_color", TEXT)


## Walks `root` and its whole descendant tree re-applying the CURRENT theme
## to every Button and theme-tagged Label it finds in place -- no node is
## freed or rebuilt, so this is always safe to call even on a tree with
## signal connections that couldn't be safely re-established (Favor.
## favor_changed in PauseMenu's Social tab, say). Mirrors Loc.retranslate_tree()
## exactly, and is called the same way -- see OptionsStore.set_theme().
static func retheme_tree(root: Node) -> void:
	if root is Button:
		restyle_any(root)
	elif root is Label:
		restyle_label(root)
	for child in root.get_children():
		retheme_tree(child)


## Wires a subtle hover-in feedback (scale + glow) onto `control`, growing it
## by `growth` (relative to its own current scale, never an absolute
## Vector2.ONE -- see the NPC squash-tween in grid_actor.gd for why) and
## fading its modulate up, reverting both on hover-out.
##
## The in-flight Tween is stashed on `control` itself via set_meta/get_meta
## rather than a variable captured by the two mouse_entered/mouse_exited
## lambdas below: GDScript lambdas snapshot captured locals by value at
## creation time, so two separately-created lambdas would each get their own
## frozen copy and couldn't see/kill each other's tween. Node metadata is
## shared external state both callbacks read and write, so the usual
## "always kill the in-flight tween before starting a new one" rule holds.
static func add_hover_scale(control: Control, growth := 0.025, duration := 0.15) -> void:
	control.pivot_offset = control.size / 2.0
	var rest_scale := control.scale

	control.mouse_entered.connect(func() -> void:
		var t: Tween = control.get_meta("hover_tween") if control.has_meta("hover_tween") else null
		if t:
			t.kill()
		t = control.create_tween()
		t.set_parallel(true)
		t.tween_property(control, "scale", rest_scale * (1.0 + growth), duration)
		t.tween_property(control, "modulate", Color(1.15, 1.15, 1.15), duration)
		control.set_meta("hover_tween", t)
	)
	control.mouse_exited.connect(func() -> void:
		var t: Tween = control.get_meta("hover_tween") if control.has_meta("hover_tween") else null
		if t:
			t.kill()
		t = control.create_tween()
		t.set_parallel(true)
		t.tween_property(control, "scale", rest_scale, duration)
		t.tween_property(control, "modulate", Color.WHITE, duration)
		control.set_meta("hover_tween", t)
	)
