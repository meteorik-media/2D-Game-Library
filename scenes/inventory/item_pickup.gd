class_name ItemPickup
extends Area2D
## An item lying in the world. Walk onto it and it goes into the Inventory
## (whatever doesn't fit stays, and is retried while you stand on it). A
## floating "+N Name" shows what was picked up. Fully collected pickups are
## recorded in SaveStore.collected (by node name) so a save/load doesn't bring
## them back.
##
## Drawn in code as the same placeholder as an inventory slot -- a colored
## square with the item's first letter -- bobbing gently, until real art exists.

const PICKUP_RADIUS := 22.0
const BOX_SIZE := 26.0
const BOB_HEIGHT := 3.0

var item: Item
var count := 1
## True for items thrown out of the inventory or dropped by a mob (they have
## no fixed spot in the room, so SaveStore saves them by position instead of
## by name).
var dropped := false
## This stack's origin (see Inventory.TAG_*) -- carried through to
## Inventory.add() on collection so it isn't lost just because the item
## spent time on the floor. "" (untagged) for spawn()'s fixed world loot
## unless the caller passes one (NorthRoomLoot passes TAG_LOOTED).
var tag: StringName = &""

## A drop at the player's feet mustn't jump straight back into the bag: it
## can't be collected until the player has stepped off it.
var _ignore_until_exit := false

var _player_inside := false
var _time := 0.0


## Places a pickup in `parent` at `world_pos`. `pickup_id` becomes the node
## name and must be unique within the world (it is the save key).
static func spawn(parent: Node, pickup_item: Item, pickup_count: int, world_pos: Vector2, pickup_id: String, pickup_tag: StringName = &"") -> ItemPickup:
	var pickup := ItemPickup.new()
	pickup.name = pickup_id
	pickup.item = pickup_item
	pickup.count = pickup_count
	pickup.position = world_pos
	pickup.tag = pickup_tag
	parent.add_child(pickup)
	return pickup


## A thrown/dropped item: no fixed id (Godot names it), flagged `dropped`.
static func spawn_dropped(parent: Node, pickup_item: Item, pickup_count: int, world_pos: Vector2, ignore_until_exit: bool = false, pickup_tag: StringName = &"") -> ItemPickup:
	var pickup := ItemPickup.new()
	pickup.dropped = true
	pickup.item = pickup_item
	pickup.count = pickup_count
	pickup.position = world_pos
	pickup._ignore_until_exit = ignore_until_exit
	pickup.tag = pickup_tag
	parent.add_child(pickup)
	return pickup


func _init() -> void:
	collision_layer = 0
	collision_mask = 2  # the player's layer (same as an NPC's ProximityArea)


func _ready() -> void:
	add_to_group("pickups")
	_time = randf() * TAU
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = PICKUP_RADIUS
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if _player_inside:
		_try_collect()  # inventory was full last time? retry as room frees up


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = true
		_try_collect()


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		_ignore_until_exit = false


func _try_collect() -> void:
	if count <= 0 or item == null or _ignore_until_exit:
		return
	var leftover := Inventory.add(item, count, tag)
	var taken := count - leftover
	if taken > 0:
		_show_toast(taken)
	count = leftover
	if count <= 0:
		if not dropped:
			SaveStore.collected[String(name)] = true
		set_physics_process(false)
		set_process(false)
		set_deferred("monitoring", false)
		queue_free()


func _show_toast(taken: int) -> void:
	var toast := Label.new()
	toast.text = "+%d %s" % [taken, Loc.t(item.display_name)]
	toast.z_index = 100
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	toast.add_theme_constant_override("outline_size", 6)
	toast.position = position + Vector2(-50, -56)
	get_parent().add_child(toast)
	var tween := toast.create_tween().set_parallel(true)
	tween.tween_property(toast, "position:y", toast.position.y - 30.0, 0.9)
	tween.tween_property(toast, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tween.chain().tween_callback(toast.queue_free)


func _draw() -> void:
	if item == null:
		return
	var bob := sin(_time * 3.0) * BOB_HEIGHT
	draw_rect(Rect2(-BOX_SIZE * 0.4, BOX_SIZE * 0.55, BOX_SIZE * 0.8, 4.0), Color(0, 0, 0, 0.35))  # shadow
	var box := Rect2(-BOX_SIZE / 2.0, -BOX_SIZE / 2.0 - 6.0 + bob, BOX_SIZE, BOX_SIZE)
	draw_rect(box, item.color)
	draw_rect(box, item.color.darkened(0.5), false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, box.position + Vector2(0, BOX_SIZE - 6.0), Loc.t(item.display_name).left(1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, BOX_SIZE, 18, Color.WHITE)
	if count > 1:
		draw_string(font, box.position + Vector2(BOX_SIZE - 4.0, BOX_SIZE + 12.0), "x%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
