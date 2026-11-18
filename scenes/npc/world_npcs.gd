class_name WorldNpcs
extends RefCounted
## The scheduled NPCs both worlds share, plus the one navigation grid they all
## walk on. A world calls build_nav_grid() once, then setup() with its own
## conversions, so each NPC's plan (written in room spots and clock hours) plays
## out identically in Top-Down and Isometric.
##
##   orange       (the existing NPC)  shuttles between the shop (east room) and the main room,
##                                    favor_id "Wanderer" -- giftable, a 2nd real NPC to test against
##   yellow                           stands around, then follows the player 9:00-10:00,
##                                    favor_id "Passerby"
##   vendor                           stands still in the shop; sells every priced ItemDb item
##   blacksmith                       stands still in the shop; sells its OWN separate stock
##                                    (tools + clothes only, see blacksmith_stock()) -- proves
##                                    ShopScreen's stock is per-vendor, not one shared list

const NPC_SCENE := preload("res://scenes/npc/npc.tscn")

const ORANGE_SHOP := ["east", 1, 2]
const ORANGE_MAIN := ["main", 7, 6]
const YELLOW_HOME := ["main", 8, 1]
const VENDOR_SPOT := ["east", 4, 7]
const BLACKSMITH_SPOT := ["east", 5, 2]

const YELLOW_TINT := Color(1.0, 0.92, 0.25)
const VENDOR_TINT := Color(0.45, 0.85, 0.85)
const BLACKSMITH_TINT := Color(0.75, 0.55, 0.35)


static func orange_schedule() -> NpcSchedule:
	var shop := NpcSchedule.spot(ORANGE_SHOP[0], ORANGE_SHOP[1], ORANGE_SHOP[2])
	var main := NpcSchedule.spot(ORANGE_MAIN[0], ORANGE_MAIN[1], ORANGE_MAIN[2])
	return NpcSchedule.new([[5.0, shop], [7.0, main], [10.0, shop], [13.0, main], [16.0, shop], [19.0, main], [22.0, shop]])


static func yellow_schedule() -> NpcSchedule:
	var home := NpcSchedule.spot(YELLOW_HOME[0], YELLOW_HOME[1], YELLOW_HOME[2])
	return NpcSchedule.new([[5.0, home], [9.0, NpcSchedule.follow()], [10.0, home]])


## The blacksmith's own separate stock (see NPC.vendor_stock): just tools and
## clothes, unlike the general vendor's "every ItemDb item with a price" --
## a second vendor proving the shop is per-vendor rather than one shared list.
static func blacksmith_stock() -> Array[Item]:
	var ids: Array[StringName] = [
		&"wooden_sword", &"wooden_pickaxe",
		&"leather_cap", &"cloth_tunic", &"leather_boots", &"copper_ring", &"lucky_amulet",
	]
	var stock: Array[Item] = []
	for id in ids:
		stock.append(ItemDb.get_item(id))
	return stock


## One AStarGrid2D covering every floor cell (`floor_cells`: Array of grid cells);
## everything else -- walls, the void -- is solid. Placed objects toggle cells
## later through the world's set_cell_blocked().
static func build_nav_grid(floor_cells: Array) -> AStarGrid2D:
	var low := Vector2i(1 << 30, 1 << 30)
	var high := Vector2i(-(1 << 30), -(1 << 30))
	for cell: Vector2i in floor_cells:
		low = Vector2i(mini(low.x, cell.x), mini(low.y, cell.y))
		high = Vector2i(maxi(high.x, cell.x), maxi(high.y, cell.y))
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(low - Vector2i.ONE, high - low + Vector2i(3, 3))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	grid.fill_solid_region(grid.region, true)
	for cell: Vector2i in floor_cells:
		grid.set_point_solid(cell, false)
	return grid


## Puts orange on its schedule and adds the yellow follower and the vendor.
## `world` provides room_cell(area, across, up) -> cell and grid_cell_at(pos);
## `cell_to_world` and `dir_map` are the same ones the world gives every NPC.
static func setup(world: Node, player: Node, nav_grid: AStarGrid2D, cell_to_world: Callable, dir_map: Dictionary, isometric: bool) -> void:
	var room_cell := Callable(world, "room_cell")
	var pos_to_cell := Callable(world, "grid_cell_at")

	var orange: NPC = world.get_node("NPC")
	orange.favor_id = "Wanderer"  # own Favor identity (separate from Yellow's "Passerby") --
	# gives Gifting/Social a SECOND real NPC to test against; still
	# voiced as "Passerby" in dialogue (shares the one placeholder Dialogic character/
	# timeline with Yellow) -- cosmetic only, doesn't affect Favor/gifting at all.
	_schedule(orange, orange_schedule(), null, nav_grid, cell_to_world, dir_map, room_cell, pos_to_cell)
	orange.player_range_changed.connect(player.set_nearby_npc)

	var yellow := _spawn(world, "YellowNPC", YELLOW_TINT, isometric, NPC.NPCType.INTERACTABLE)
	yellow.favor_id = "Passerby"  # matches npc_intro_placeholder.dtl's character
	yellow.chat_timeline_path = "res://dialogic/timelines/npc_chat_placeholder.dtl"
	_schedule(yellow, yellow_schedule(), player, nav_grid, cell_to_world, dir_map, room_cell, pos_to_cell)
	yellow.player_range_changed.connect(player.set_nearby_npc)

	var vendor := _spawn(world, "VendorNPC", VENDOR_TINT, isometric, NPC.NPCType.VENDOR)
	vendor.stationary = true
	var vendor_cell: Vector2i = room_cell.call(VENDOR_SPOT[0], VENDOR_SPOT[1], VENDOR_SPOT[2])
	vendor.configure_at_cells(cell_to_world, vendor_cell, vendor_cell, nav_grid, dir_map)
	vendor.sprite.play_idle("south")
	vendor.player_range_changed.connect(player.set_nearby_npc)

	var blacksmith := _spawn(world, "BlacksmithNPC", BLACKSMITH_TINT, isometric, NPC.NPCType.VENDOR)
	blacksmith.stationary = true
	blacksmith.shop_name = "Herrería"
	blacksmith.vendor_stock = blacksmith_stock()
	var blacksmith_cell: Vector2i = room_cell.call(BLACKSMITH_SPOT[0], BLACKSMITH_SPOT[1], BLACKSMITH_SPOT[2])
	blacksmith.configure_at_cells(cell_to_world, blacksmith_cell, blacksmith_cell, nav_grid, dir_map)
	blacksmith.sprite.play_idle("south")
	blacksmith.player_range_changed.connect(player.set_nearby_npc)


static func _spawn(world: Node, node_name: String, tint: Color, isometric: bool, type: NPC.NPCType) -> NPC:
	var npc: NPC = NPC_SCENE.instantiate()
	npc.name = node_name
	npc.npc_type = type
	var sprite: CharacterSprite = npc.get_node("Sprite")
	sprite.tint = tint
	sprite.is_isometric = isometric
	world.add_child(npc)
	return npc


## Starts `npc` on `schedule`, standing where its plan for the current hour says.
static func _schedule(npc: NPC, schedule: NpcSchedule, follow_target: Node2D, nav_grid: AStarGrid2D, cell_to_world: Callable,
		dir_map: Dictionary, room_cell: Callable, pos_to_cell: Callable) -> void:
	var action := schedule.action_at(GameClock.get_clock_hour())
	var start: Vector2i
	if action.has("spot"):
		start = room_cell.call(action["spot"][0], action["spot"][1], action["spot"][2])
	else:  # already following at the start: begin at the home spot of the plan
		var first: Dictionary = schedule.entries[0][1]
		start = room_cell.call(first["spot"][0], first["spot"][1], first["spot"][2])
	npc.configure_at_cells(cell_to_world, start, start, nav_grid, dir_map)
	npc.set_schedule(schedule, room_cell, follow_target, pos_to_cell)
