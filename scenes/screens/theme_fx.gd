class_name ThemeFx
## Subtle per-theme texture + gradient finish drawn OVER a themed panel's flat
## StyleBoxFlat fill (and a faint gloss over primary buttons), like the
## parchment grain / CRT scanlines / velvet sheen layered on top of each
## theme's flat palette.
##
## StyleBoxFlat can't hold a gradient or a texture, and its native draw()
## can't be overridden from script, so this draws through the CONTROL's own
## `draw` signal instead -- emitted right after the Control's own stylebox is
## drawn and BEFORE any of its children, so the finish sits between the panel
## fill and its content (text/buttons stay crisp on top). No nodes get added,
## so no code that walks a panel's children is affected.
##
## Opt-in marker: `UiKit.panel_stylebox()` tags its StyleBoxFlat with meta
## `uikit_fx`; `UiKit.style_button()` tags a Button's `uikit_role`. OptionsStore
## routes every `node_added` through _on_node_added(), which (deferred, so the
## stylebox/role is already set) connects a draw handler to any PanelContainer/
## primary Button carrying one of those markers. Other panels (inventory
## slots, Dialogic's own) are left alone.
##
## Corner handling: no shader/mask per panel -- see _draw_layer() for how the
## finish follows each rounded corner.

static var _cache: Dictionary = {}
static var _tree: SceneTree


## Called once by OptionsStore._ready(): watches every node entering the tree
## (to attach the finish) and every theme change (to redraw already-attached
## nodes). One shared connection each, not one per node -- a static callable
## can't be connected to the same signal twice with different bound args.
static func install(store: Node) -> void:
	_tree = store.get_tree()
	_tree.node_added.connect(Callable(ThemeFx, "_on_node_added"))
	store.theme_changed.connect(Callable(ThemeFx, "_on_theme_changed"))


static func _on_theme_changed(_theme: String) -> void:
	redraw_all()


## Repaints every node currently carrying the finish -- on a theme change, and
## when OptionsStore.set_textures() flips the whole finish on/off.
static func redraw_all() -> void:
	_tree.call_group("uikit_fx_nodes", "queue_redraw")


static func _on_node_added(node: Node) -> void:
	if node is PanelContainer or node is Button:
		Callable(ThemeFx, "_attach").bind(node).call_deferred()


static func _attach(node: Node) -> void:
	if not is_instance_valid(node) or node.has_meta("uikit_fx_attached"):
		return
	if node is Button:
		if node.get_meta("uikit_role", "") != "button":
			return
		node.draw.connect(Callable(ThemeFx, "draw_button").bind(node))
	else:
		var sb := (node as Control).get_theme_stylebox("panel")
		if sb == null or not sb.has_meta("uikit_fx"):
			return
		node.draw.connect(Callable(ThemeFx, "draw_panel").bind(node))
	node.set_meta("uikit_fx_attached", true)
	node.add_to_group("uikit_fx_nodes")
	# Attached after the node's first draw (deferred) -- repaint to include the finish.
	(node as CanvasItem).queue_redraw()


static func draw_panel(panel: Control) -> void:
	var spec := _spec(UiKit.THEME_ID)
	if spec.is_empty() or not OptionsStore.textures:
		return
	var bw := float(UiKit.PANEL_BORDER_WIDTH)
	var rect := Rect2(Vector2(bw, bw), panel.size - Vector2(bw, bw) * 2.0)
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var radius := float(UiKit.PANEL_RADIUS)
	if spec.has("grad"):
		_draw_layer(panel, rect, radius, spec["grad"], Vector2.ZERO)
	if spec.has("pat"):
		_draw_layer(panel, rect, radius, spec["pat"], spec["period"])


static func draw_button(button: Button) -> void:
	if button.get_meta("uikit_secondary", false) or button.disabled or not OptionsStore.textures:
		return
	var spec := _spec(UiKit.THEME_ID)
	if not spec.has("gloss"):
		return
	var bw := float(UiKit.BTN_BORDER_WIDTH)
	var rect := Rect2(Vector2(bw, bw), button.size - Vector2(bw, bw) * 2.0)
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	_draw_layer(button, rect, float(UiKit.BTN_RADIUS), spec["gloss"], Vector2.ZERO)


## Draws `tex` over `rect`, respecting its rounded corners (`radius`).
## `period` > 0 means "tile this texture at 1:1 with that tile size" (a
## pattern); ZERO means "stretch it across the whole rect" (a gradient).
##  - Gradient: the middle band plus 1px-tall strips down each corner, each
##    inset by the corner arc, each mapped to its own matching slice of the
##    texture so the gradient reads continuous.
##  - Pattern, radius <= 6: the whole rect (a few px of bleed into a tiny
##    corner is invisible at these opacities).
##  - Pattern, bigger radius: 3 rects skipping each corner's radius square,
##    rounded UP to a whole tile so the rects' tiles stay phase-aligned.
static func _draw_layer(ci: CanvasItem, rect: Rect2, radius: float, tex: Texture2D, period: Vector2) -> void:
	var tiled := period.x > 0.0
	var r := minf(radius, minf(rect.size.x, rect.size.y) / 2.0)
	var pieces: Array[Rect2] = []
	if r < 1.0 or (tiled and r <= 6.0):
		pieces.append(rect)
	elif tiled:
		var rx := ceilf(r / period.x) * period.x
		var ry := ceilf(r / period.y) * period.y
		if rx * 2.0 >= rect.size.x or ry * 2.0 >= rect.size.y:
			pieces.append(rect)
		else:
			# The bottom band starts on a whole tile boundary (measured from
			# the rect's own top edge) so its tiles line up with the middle's.
			var bottom_y := floorf((rect.size.y - ry) / period.y) * period.y
			pieces.append(Rect2(rect.position + Vector2(0.0, ry), Vector2(rect.size.x, bottom_y - ry)))
			pieces.append(Rect2(rect.position + Vector2(rx, 0.0), Vector2(rect.size.x - rx * 2.0, ry)))
			pieces.append(Rect2(rect.position + Vector2(rx, bottom_y), Vector2(rect.size.x - rx * 2.0, rect.size.y - bottom_y)))
	else:
		pieces.append(Rect2(rect.position + Vector2(0.0, r), Vector2(rect.size.x, rect.size.y - r * 2.0)))
		for i in int(r):
			var dy := r - (float(i) + 0.5)
			var dx := r - sqrt(maxf(r * r - dy * dy, 0.0))
			var w := rect.size.x - dx * 2.0
			pieces.append(Rect2(rect.position + Vector2(dx, float(i)), Vector2(w, 1.0)))
			pieces.append(Rect2(rect.position + Vector2(dx, rect.size.y - 1.0 - float(i)), Vector2(w, 1.0)))

	var tex_size := tex.get_size()
	for piece in pieces:
		if piece.size.x <= 0.0 or piece.size.y <= 0.0:
			continue
		if tiled:
			ci.draw_texture_rect(tex, piece, true)
		else:
			var src := Rect2((piece.position - rect.position) / rect.size * tex_size, piece.size / rect.size * tex_size)
			ci.draw_texture_rect_region(tex, piece, src)


## Per-theme finish: {"grad": Texture2D, "pat": Texture2D, "period": Vector2,
## "gloss": Texture2D}, each key optional. Mirrors the HTML theme preview's
## proposal one-for-one. Built lazily + cached (textures are tiny).
static func _spec(id: StringName) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var s: Dictionary = {}
	match id:
		&"cozy":
			s["grad"] = _linear([0.0, 1.0], [Color(1, 1, 1, 0.38), Color(0.42, 0.29, 0.19, 0.06)], Vector2(0, 0), Vector2(0, 1))
			var img := _blank(3, 3)
			for i in 3:
				img.set_pixel(i, 0, Color(0.42, 0.29, 0.19, 0.05))
				img.set_pixel(0, i, Color(0.42, 0.29, 0.19, 0.05))
			_set_pattern(s, img)
			s["gloss"] = _gloss(0.14, 0.07)
		&"arcade":
			s["grad"] = _radial([0.0, 1.0], [Color(0.5, 0.84, 1.0, 0.14), Color(0.5, 0.84, 1.0, 0.0)], Vector2(0.5, 0.0), Vector2(1.1, 0.0))
			var img := _blank(22, 22)
			for i in 22:
				img.set_pixel(i, 0, Color(0.5, 0.84, 1.0, 0.06))
				img.set_pixel(0, i, Color(0.5, 0.84, 1.0, 0.06))
			_set_pattern(s, img)
		&"pixel":
			s["grad"] = _linear([0.0, 0.45], [Color(1.0, 0.88, 0.4, 0.05), Color(1.0, 0.88, 0.4, 0.0)], Vector2(0, 0), Vector2(0, 1))
			var img := _blank(8, 8)
			for y in 4:
				for x in 4:
					img.set_pixel(x + 4, y, Color(1, 1, 1, 0.045))
					img.set_pixel(x, y + 4, Color(1, 1, 1, 0.045))
			_set_pattern(s, img)
		&"retro":
			s["grad"] = _radial([0.0, 1.0], [Color(0.35, 1.0, 0.76, 0.10), Color(0, 0, 0, 0.35)], Vector2(0.5, 0.45), Vector2(1.2, 0.45))
			var img := _blank(1, 3)
			img.set_pixel(0, 0, Color(0, 0, 0, 0.28))
			_set_pattern(s, img)
		&"cute":
			s["grad"] = _linear([0.0, 1.0], [Color(1, 1, 1, 0.35), Color(1.0, 0.56, 0.78, 0.14)], Vector2(0, 0), Vector2(0, 1))
			var img := _blank(20, 20)
			for y in 20:
				for x in 20:
					var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(10, 10))
					var a := clampf(2.6 - d, 0.0, 1.0)
					if a > 0.0:
						img.set_pixel(x, y, Color(1.0, 0.37, 0.66, 0.16 * a))
			_set_pattern(s, img)
			s["gloss"] = _gloss(0.14, 0.07)
		&"velvet":
			s["grad"] = _linear([0.0, 0.38, 1.0], [Color(0.89, 0.0, 0.49, 0.10), Color(0.89, 0.0, 0.49, 0.0), Color(0.48, 0.12, 0.17, 0.30)], Vector2(0, 0), Vector2(1, 1))
			var img := _blank(4, 1)
			img.set_pixel(0, 0, Color(1, 1, 1, 0.022))
			_set_pattern(s, img)
			s["gloss"] = _gloss(0.08, 0.18)
		&"parchment":
			s["grad"] = _radial([0.5, 1.0], [Color(0.47, 0.31, 0.12, 0.0), Color(0.47, 0.31, 0.12, 0.32)], Vector2(0.5, 0.5), Vector2(1.207, 0.5))
			var noise := FastNoiseLite.new()
			noise.frequency = 0.35
			noise.seed = 7
			var src := noise.get_seamless_image(128, 128)
			var img := _blank(128, 128)
			for y in 128:
				for x in 128:
					img.set_pixel(x, y, Color(0.35, 0.22, 0.08, clampf(src.get_pixel(x, y).r, 0.0, 1.0) * 0.20))
			_set_pattern(s, img)
		&"web_light":
			s["grad"] = _linear([0.0, 1.0], [Color(1, 1, 1, 0.0), Color(0.965, 0.973, 0.98, 0.9)], Vector2(0, 0), Vector2(0, 1))
			s["gloss"] = _gloss(0.10, 0.05)
		&"web_dark":
			s["grad"] = _linear([0.0, 0.45], [Color(1, 1, 1, 0.045), Color(1, 1, 1, 0.0)], Vector2(0, 0), Vector2(0, 1))
			s["gloss"] = _gloss(0.10, 0.10)
	_cache[id] = s
	return s


static func _blank(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _set_pattern(spec: Dictionary, img: Image) -> void:
	spec["pat"] = ImageTexture.create_from_image(img)
	spec["period"] = Vector2(img.get_width(), img.get_height())


static func _gloss(top_white: float, bottom_black: float) -> GradientTexture2D:
	return _linear([0.0, 1.0], [Color(1, 1, 1, top_white), Color(0, 0, 0, bottom_black)], Vector2(0, 0), Vector2(0, 1))


static func _gradient(offsets: Array, colors: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	return g


static func _linear(offsets: Array, colors: Array, from: Vector2, to: Vector2) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.gradient = _gradient(offsets, colors)
	t.width = 64
	t.height = 64
	t.fill = GradientTexture2D.FILL_LINEAR
	t.fill_from = from
	t.fill_to = to
	return t


static func _radial(offsets: Array, colors: Array, from: Vector2, to: Vector2) -> GradientTexture2D:
	var t := _linear(offsets, colors, from, to)
	t.fill = GradientTexture2D.FILL_RADIAL
	return t
