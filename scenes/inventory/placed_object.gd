class_name PlacedObject
extends StaticBody2D
## A placeable item standing on one OR MORE grid cells of a world (furniture,
## blocks): solid, saved with the game (by item + cell) -- multi-cell fixtures
## are always `fixture` (see below) and skip saving entirely, this doesn't
## apply to them yet -- and taken back by a tool with `can_break` (it comes
## back as a pickup) -- unless Item.unbreakable, which skips that entirely
## (arcade machines and the like). Each cell's own footprint is the world's
## own cell shape -- a square in Top-Down, a diamond in Isometric -- so it
## lines up with the grid in both. Most placeables are ONE cell (Item.size
## (1,1), the default): a flat tile in Top-Down, and in Isometric a
## one-cell-tall cube (half as tall as the two-tall walls); a bigger
## Item.size (e.g. a 1x2 bed) spans that many cells instead, via `extra_cells`
## (see spawn()/cells_for()) -- only a fixture spawner that resolves those
## cells itself actually honors Item.size, see Item.size's own doc comment.
## The placeholder is just the item's color; real art replaces it.
##
## Interact hook: when Item.minigame_id is set (arcade machines),
## Item.opens_crafting is set (the Workbench), Item.sleeps is set (the bed),
## Item.opens_achievements is set (the achievements pedestal), or
## Item.opens_minimap is set (the minimap pedestal), a ProximityArea like
## NPC's tracks the player and this object becomes a valid Interact target
## (see player_range_changed, and Player/IsoPlayerMover's generalized
## "nearest interactable" tracking) -- Interact opens MinigameLauncher,
## CraftingScreen, SleepConfirmScreen, AchievementsScreen or MinimapScreen
## instead of doing nothing, same shape as NPC.interact(). Ordinary placeables
## (furniture, blocks) skip all of this; Interact near them still falls
## through to whatever the active hotbar item does (see ItemUse).

const CUBE_HEIGHT := 32.0
const INTERACT_RADIUS := 48.0  # matches NPC's own ProximityArea

## Bit 3 (value 4, BLOCK_MASK over in player.gd/iso_player_mover.gd) --
## deliberately NOT bit 1 (WALL_MASK there), which every world's own wall/
## boundary collision uses instead, so the player's jump ability can drop
## JUST this bit from its own collision_mask to climb onto a block
## specifically, without a wall (which never carries this bit) ever giving
## it that same free pass. Anything else that still needs to treat a placed
## block as solid (NPCs) has to ask for this bit in its own mask now too --
## see npc.tscn's collision_mask (was 1, now 1|4 = 5).
const COLLISION_LAYER := 4

## Emitted like NPC.player_range_changed, for arcade machines only -- the
## world/spawner wires this to the player's set_nearby_npc().
signal player_range_changed(obj: PlacedObject, in_range: bool)

var item: Item
## The anchor cell -- the first entry of `cells`, and still what `cell`s
## worth of save data (SaveStore) and single-cell callers (e.g.
## SaveStore.apply_pending()'s own restore, which never passes extra_cells)
## key off. For a multi-cell object this is just ONE of the cells it
## occupies, not its center -- see `cells`/`_centroid` for the whole footprint.
var cell := Vector2i.ZERO
## Every cell this object occupies, anchor first -- Item.size (1,1) (the
## common case) means this is always exactly [cell]; a bigger size adds
## `extra_cells` (see spawn()) here too.
var cells: Array[Vector2i] = []
## True for a machine spawned by the world itself (a fixed room fixture, not
## placed by the player) -- SaveStore.snapshot() skips these: the world's own
## _ready() recreates them every time, same as NPCs aren't saved by position.
## Every multi-cell object is one of these for now (SaveStore's own "placed"
## format only ever stores a single `cell`, see snapshot()'s own doc) -- a
## player-placed multi-cell item isn't a real path yet (see Item.size).
var fixture := false

## One outline per cell in `cells`, same order, each relative to `position`
## (which sits at the ANCHOR cell's centre, not the footprint's own centre).
var _footprints: Array[PackedVector2Array] = []
## Centre of every cell's own centre, relative to `position` -- where the
## item's letter label and the interact ProximityArea are anchored instead of
## the (possibly off-centre, for a multi-cell object) anchor cell itself.
var _centroid := Vector2.ZERO
var _isometric := false
## Screen-space vector from this object's cell toward the cell it "faces" (a
## sittable chair: where the sitter looks). ZERO = no orientation. Set by
## spawn()'s `facing_cell_delta`; _draw() turns it into the rotated letter + arrow.
var facing := Vector2.ZERO


## Every world cell a `size`-shaped fixture anchored at room coordinates
## (`area`, across, up) covers, via `room_cell` (each world's own
## room_cell(area, across, up) -> Vector2i, same Callable every LAYOUT-driven
## spawner already takes) -- first entry is the anchor (pass as `at_cell` to
## spawn()), the rest as `extra_cells`. Kept generic (not just for the one
## 1x2 bed it was built for) so any future multi-cell fixture reuses it
## instead of re-deriving this per spawner.
static func cells_for(room_cell: Callable, area: String, across: int, up: int, size: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dv in size.y:
		for du in size.x:
			result.append(room_cell.call(area, across + du, up + dv))
	return result


## Places `placed_item` on `at_cell` of `world` (which implements the world
## grid API), and on `extra_cells` too if it's bigger than one cell (see
## cells_for()) -- PlacedObject itself stays agnostic to room/world axes,
## just treating `at_cell` + `extra_cells` as one flat list of cells to
## occupy; the CALLER resolves every cell (through its own room-space
## coordinates) since only it knows which direction the footprint should
## extend in. `as_fixture` marks a machine the world spawns itself rather
## than the player placing it (see `fixture` above).
static func spawn(world: Node, placed_item: Item, at_cell: Vector2i, as_fixture: bool = false, extra_cells: Array[Vector2i] = [], facing_cell_delta := Vector2i.ZERO) -> PlacedObject:
	var obj := PlacedObject.new()
	obj.item = placed_item
	obj.cell = at_cell
	obj.cells = [at_cell]
	obj.cells.append_array(extra_cells)
	obj.fixture = as_fixture
	var anchor: Vector2 = world.grid_cell_center(at_cell)
	for c in obj.cells:
		var cell_center: Vector2 = world.grid_cell_center(c)
		obj._centroid += cell_center - anchor
		var footprint := PackedVector2Array()
		for point: Vector2 in world.grid_cell_polygon(c):
			footprint.append(point - anchor)
		obj._footprints.append(footprint)
	obj._centroid /= obj.cells.size()
	obj._isometric = world.grid_is_isometric()
	if facing_cell_delta != Vector2i.ZERO:
		obj.facing = (world.grid_cell_center(at_cell + facing_cell_delta) - anchor).normalized()
	obj.position = (world as Node2D).to_local(anchor)
	world.add_child(obj)
	for c in obj.cells:
		_block_cell(world, c, true)
	if placed_item.is_interactable():
		var player := world.get_tree().get_first_node_in_group("player")
		if player != null and player.has_method("set_nearby_npc"):
			obj.player_range_changed.connect(player.set_nearby_npc)
	return obj


## NPCs path around placed objects: tell the world's navigation grid.
static func _block_cell(world: Node, target: Vector2i, blocked: bool) -> void:
	if world != null and world.has_method("set_cell_blocked"):
		world.set_cell_blocked(target, blocked)


static func at_cell(tree: SceneTree, target: Vector2i) -> PlacedObject:
	for node in tree.get_nodes_in_group("placed"):
		var obj := node as PlacedObject
		if obj != null and obj.cells.has(target) and not obj.is_queued_for_deletion():
			return obj
	return null


func _ready() -> void:
	add_to_group("placed")
	collision_layer = COLLISION_LAYER
	for footprint in _footprints:
		var shape := CollisionPolygon2D.new()
		shape.polygon = footprint
		add_child(shape)
	if item != null and (item.is_interactable()):
		_setup_interact_area()


func _setup_interact_area() -> void:
	var area := Area2D.new()
	area.position = _centroid
	area.collision_layer = 0
	area.collision_mask = 2  # the player's layer (same as NPC's ProximityArea)
	var circle := CircleShape2D.new()
	circle.radius = INTERACT_RADIUS
	var area_shape := CollisionShape2D.new()
	area_shape.shape = circle
	area.add_child(area_shape)
	add_child(area)
	area.body_entered.connect(_on_proximity_entered)
	area.body_exited.connect(_on_proximity_exited)


func _on_proximity_entered(body: Node) -> void:
	if body.is_in_group("player"):
		player_range_changed.emit(self, true)


func _on_proximity_exited(body: Node) -> void:
	if body.is_in_group("player"):
		player_range_changed.emit(self, false)


## Called by the player's Interact click when this machine is the current
## target (see player_range_changed above) -- mirrors NPC.interact().
func interact(player: Node) -> void:
	if item == null:
		return
	if item.minigame_id != &"":
		MinigameLauncher.open(item.minigame_id, player, _isometric)
	elif item.opens_crafting:
		CraftingScreen.open(player)
	elif item.sleeps:
		SleepConfirmScreen.open(player)
	elif item.opens_achievements:
		AchievementsScreen.open(player)
	elif item.opens_minimap:
		MinimapScreen.open(player)
	elif item.sittable:
		SeatedState.sit(player, global_position + _centroid, facing)


## Removes it, dropping its item where it stood. Item.unbreakable skips this
## entirely -- see PlayerCombat.attack()'s guard.
func break_object() -> void:
	ItemPickup.spawn_dropped(get_parent(), item, 1, global_position)
	for c in cells:
		_block_cell(get_parent(), c, false)
	queue_free()


## Draws every cell's own footprint (each exactly the single-cell look this
## always had) at its own offset, then one label centred over the WHOLE
## footprint (_centroid) instead of the anchor cell alone -- a multi-cell
## object reads as one fixture, not one labelled cell plus unlabelled others.
func _draw() -> void:
	if item == null:
		return
	# Back to front (smaller south-corner y first): a nearer cube must paint
	# over a farther one's faces, never the other way around -- _footprints is
	# in `cells` order, which has no relation to screen depth.
	var ordered: Array[PackedVector2Array] = _footprints.duplicate()
	ordered.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool: return a[2].y < b[2].y if a.size() == 4 and b.size() == 4 else false)
	for footprint in ordered:
		if footprint.size() == 4:
			_draw_cell(footprint)
	var letter := Loc.t(item.display_name).left(1).to_upper()
	var font := ThemeDB.fallback_font
	if facing != Vector2.ZERO and not ordered.is_empty() and ordered.back().size() == 4:
		_draw_oriented_letter(letter, font, ordered.back())
		return
	var label_y := _centroid.y + (7.0 if not _isometric else -CUBE_HEIGHT + 8.0)
	draw_string(font, Vector2(_centroid.x - 8, label_y), letter, HORIZONTAL_ALIGNMENT_CENTER, 16, 20, Color.WHITE)


## The letter as part of the TOP texture, rotated to `facing`, with a small
## arrow on the side the sitter looks toward. Top-Down: a rotated flat tile.
## Isometric: the same square-local drawing skewed onto the top face's diamond
## (local x runs along the north->east edge, local y along north->west), so the
## letter lies on the cube's top like a floor decal. The letter is upright when
## the facing is local +y ("down" in that square).
func _draw_oriented_letter(letter: String, font: Font, footprint: PackedVector2Array) -> void:
	const SIDE := 32.0
	var center := Vector2(SIDE, SIDE) / 2.0
	var local_facing := facing  # top-down: screen axes are the local axes
	var base := Transform2D(0.0, footprint[0] + (footprint[2] - footprint[0]) / 2.0 - center)
	if _isometric:
		var top_north: Vector2 = footprint[0] + Vector2(0, -CUBE_HEIGHT)
		var bx: Vector2 = footprint[1] - footprint[0]
		var by: Vector2 = footprint[3] - footprint[0]
		base = Transform2D(bx / SIDE, by / SIDE, top_north)
		# Solve facing = fx * bx + fy * by for the local direction.
		var det := bx.x * by.y - bx.y * by.x
		local_facing = Vector2(
			(facing.x * by.y - facing.y * by.x) / det,
			(bx.x * facing.y - bx.y * facing.x) / det).normalized()
	var angle := local_facing.angle() - PI / 2.0
	draw_set_transform_matrix(base * Transform2D(angle, center))
	draw_string(font, Vector2(-8.0, 0.0), letter, HORIZONTAL_ALIGNMENT_CENTER, 16, 20, Color.WHITE)
	var arrow_color := item.color.darkened(0.6)
	draw_colored_polygon(PackedVector2Array([Vector2(0, 14), Vector2(-5, 7), Vector2(5, 7)]), arrow_color)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## One cell's own look -- a flat tile in Top-Down, a one-cell-tall cube in
## Isometric -- exactly what _draw() used to do inline for its single
## `_footprint` before a placeable could span more than one cell.
func _draw_cell(footprint: PackedVector2Array) -> void:
	if not _isometric:
		draw_colored_polygon(footprint, item.color)
		var outline := footprint.duplicate()
		outline.append(footprint[0])
		draw_polyline(outline, item.color.darkened(0.5), 2.0)
		return

	# Isometric cube standing on the cell: the top face is the cell's diamond lifted by CUBE_HEIGHT.
	var lift := Vector2(0, -CUBE_HEIGHT)
	var top := PackedVector2Array()
	for point in footprint:
		top.append(point + lift)
	# footprint order: north(top) corner, east, south(bottom), west
	draw_colored_polygon(PackedVector2Array([footprint[3], footprint[2], top[2], top[3]]), item.color.darkened(0.25))  # left face
	draw_colored_polygon(PackedVector2Array([footprint[2], footprint[1], top[1], top[2]]), item.color.darkened(0.45))  # right face
	draw_colored_polygon(top, item.color)
	var top_outline := top.duplicate()
	top_outline.append(top[0])
	draw_polyline(top_outline, item.color.darkened(0.5), 2.0)
	# The cube's 3 visible vertical edges: without them two adjacent cells of
	# the same colour blur into one irregular block (a multi-cell fixture like
	# the bed), since only the top faces' outlines would mark the seam.
	var edge_color := item.color.darkened(0.6)
	for i in [1, 2, 3]:
		draw_line(footprint[i], top[i], edge_color, 1.5)
