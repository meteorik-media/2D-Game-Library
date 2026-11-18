extends Node2D
## Devtools "Mostrar hitboxes": redraws every frame while on, over the whole
## room -- every CollisionShape2D / tile collision polygon (color-coded), plus
## transient flashes for the Attack arc and hostile contact hits (see
## DevTools.report_arc / report_circle). Godot's own "visible collision
## shapes" only works in editor/debug runs, so a Dev export needs this.
##
##   green   the player's body          orange  NPC bodies
##   cyan    Area2Ds (NPC ProximityArea = interact/contact range)
##   red     walls / everything else    yellow  Attack arc (fades)
##   purple  placed objects

const FILL_ALPHA := 0.28
const PLAYER_COLOR := Color(0.3, 1, 0.4)
const NPC_COLOR := Color(1, 0.6, 0.2)
const AREA_COLOR := Color(0.3, 0.9, 1)
const OTHER_COLOR := Color(1, 0.3, 0.3)
const ARC_COLOR := Color(1, 0.9, 0.2)
const PLACED_COLOR := Color(0.8, 0.5, 1.0, FILL_ALPHA)
const ARC_SEGMENTS := 12


func _ready() -> void:
	visible = false
	z_index = 100
	z_as_relative = false
	set_process(false)
	DevTools.changed.connect(_on_devtools_changed)


func _on_devtools_changed(flag: StringName, value: bool) -> void:
	if flag != &"show_hitboxes":
		return
	visible = value
	set_process(value)
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var world := get_parent().get_parent()
	if world == null:
		return
	var to_local_xform := get_global_transform().affine_inverse()
	_draw_node(world, to_local_xform)

	draw_set_transform_matrix(to_local_xform)
	var now := Time.get_ticks_msec()
	for f: Dictionary in DevTools.active_flashes():
		var alpha := clampf(float(f["until_msec"] - now) / (DevTools.FLASH_SECONDS * 1000.0), 0.0, 1.0)
		if f["kind"] == "arc":
			_draw_arc_wedge(f, alpha)
		else:
			draw_circle(f["pos"], f["radius"], Color(1, 0.3, 0.3, 0.45 * alpha))


func _draw_node(node: Node, to_local_xform: Transform2D) -> void:
	if node is CollisionShape2D and not node.disabled and node.shape != null:
		draw_set_transform_matrix(to_local_xform * node.global_transform)
		node.shape.draw(get_canvas_item(), _color_for(node))
	elif node is CollisionPolygon2D and not node.disabled:
		draw_set_transform_matrix(to_local_xform * node.global_transform)
		draw_colored_polygon(node.polygon, OTHER_COLOR if not node.get_parent().is_in_group("placed") else PLACED_COLOR)
	elif node is TileMapLayer and node.tile_set != null and node.tile_set.get_physics_layers_count() > 0:
		_draw_tile_collisions(node, to_local_xform)
	for child in node.get_children():
		_draw_node(child, to_local_xform)


func _color_for(shape_node: CollisionShape2D) -> Color:
	var owner_node := shape_node.get_parent()
	var color := OTHER_COLOR
	if owner_node is Area2D:
		color = AREA_COLOR
	elif owner_node.is_in_group("player"):
		color = PLAYER_COLOR
	elif owner_node is NPC:
		color = NPC_COLOR
	color.a = FILL_ALPHA
	return color


func _draw_tile_collisions(layer: TileMapLayer, to_local_xform: Transform2D) -> void:
	var color := OTHER_COLOR
	color.a = FILL_ALPHA
	for cell in layer.get_used_cells():
		var data := layer.get_cell_tile_data(cell)
		if data == null:
			continue
		draw_set_transform_matrix(to_local_xform * layer.global_transform * Transform2D(0.0, layer.map_to_local(cell)))
		for i in data.get_collision_polygons_count(0):
			draw_colored_polygon(data.get_collision_polygon_points(0, i), color)


func _draw_arc_wedge(f: Dictionary, alpha: float) -> void:
	var facing: Vector2 = f["facing"]
	var half: float = f["half_angle"]
	var points := PackedVector2Array([f["pos"]])
	for i in ARC_SEGMENTS + 1:
		var a := -half + (2.0 * half) * float(i) / float(ARC_SEGMENTS)
		points.append(f["pos"] + facing.normalized().rotated(a) * f["range"])
	var color := ARC_COLOR
	color.a = 0.45 * alpha
	draw_colored_polygon(points, color)
