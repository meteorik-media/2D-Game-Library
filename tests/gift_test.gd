extends Node
## NPC gifts (see NPC.favor_id/can_receive_gifts(), GiftScreen, the `gift`
## action in player.gd/iso_player_mover.gd): giving an owned item to a
## favor_id-having NPC removes it from the inventory and adds GiftScreen's
## flat GIFT_FAVOR to Favor -- v1, no per-item preferences yet (see TODOs.txt).
## Also covers the multi-NPC selector: when more than one giftable NPC is in
## range, GiftScreen should let you
## pick which one instead of always defaulting to the closest.
##   <godot> --headless res://tests/gift_test.tscn

const TOPDOWN := "res://scenes/worlds/topdown_world/topdown_world.tscn"

var _failures := 0


func _ready() -> void:
	Favor.set_state({})
	Inventory.clear()

	var world: Node = load(TOPDOWN).instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	var yellow: NPC = world.get_node("YellowNPC")
	var vendor: NPC = world.get_node("VendorNPC")
	var player: Node2D = world.get_node("Player")

	_check("YellowNPC has a favor_id and can receive gifts", yellow.favor_id == "Passerby" and yellow.can_receive_gifts())
	_check("an NPC with no favor_id (the vendor) can't receive gifts", not vendor.can_receive_gifts())

	var potion := ItemDb.get_item(&"health_potion")
	Inventory.add(potion, 3)

	var screen := GiftScreen.open([yellow], player)
	await get_tree().process_frame
	_check("the screen locks player movement while open", player.get("_movement_locked") == true)
	_check("a single candidate shows no NPC selector", screen._npc_buttons.is_empty())

	var row := _find_row(screen, potion)
	_check("an owned item shows up in the gift list, tagged with the flat favor amount",
		row != null and row.get_child(0).get_child(2).text == "+%.0f" % GiftScreen.GIFT_FAVOR)

	screen._on_gift_pressed(potion, &"")
	await get_tree().process_frame
	_check("gifting removes 1 from the inventory", Inventory.count_of(potion) == 2)
	var potion_mult: float = NpcProfiles.REACTION_MULTIPLIERS[NpcProfiles.reaction("Passerby", potion.id)]
	_check("gifting adds the flat favor amount (scaled by the NPC's reaction) to the NPC's favor_id",
		is_equal_approx(Favor.get_points("Passerby"), GiftScreen.GIFT_FAVOR * potion_mult))
	_check("...and remembers the reaction for the Social tab's Gustos list",
		Favor.known_gifts("Passerby").get("health_potion", "") == String(NpcProfiles.reaction("Passerby", potion.id)))
	_check("feedback text mentions the item and the NPC",
		screen._feedback_label.text.contains(potion.display_name) and screen._feedback_label.text.contains("Passerby"))

	screen.close_gift_screen()
	await get_tree().process_frame
	_check("closing frees the screen", not is_instance_valid(screen) or screen.is_queued_for_deletion())
	_check("closing unlocks player movement", player.get("_movement_locked") == false)

	await _test_multi_npc_selector(yellow, vendor, player)
	await _test_tag_multipliers(yellow, player)

	world.queue_free()
	await get_tree().process_frame
	Favor.set_state({})
	Inventory.clear()

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Temporarily gives the vendor a favor_id (orange/Wanderer and YellowNPC/
## Passerby already have real ones -- using the vendor instead just keeps
## this test independent of them) to get a second giftable candidate, so the
## multi-NPC selector row has something real to pick between.
func _test_multi_npc_selector(yellow: NPC, vendor: NPC, player_node: Node2D) -> void:
	vendor.favor_id = "Vendor"
	var player := player_node as Player

	player.set_nearby_npc(yellow, true)
	player.set_nearby_npc(vendor, true)
	var candidates: Array[NPC] = player._nearby_giftable_npcs()
	_check("both giftable NPCs in range are detected", candidates.size() == 2 and yellow in candidates and vendor in candidates)
	player.set_nearby_npc(yellow, false)
	player.set_nearby_npc(vendor, false)

	var potion := ItemDb.get_item(&"health_potion")
	Inventory.add(potion, 1)

	var screen := GiftScreen.open([yellow, vendor], player)
	await get_tree().process_frame
	_check("two candidates show a selector button each", screen._npc_buttons.size() == 2)
	_check("defaults to gifting the first (closest) candidate", screen._current_npc == yellow)

	screen._select_npc(vendor)
	_check("picking a different NPC switches the current target", screen._current_npc == vendor)
	_check("the header title updates to match", screen._title_label.text.contains("Vendor"))

	var passerby_points_before := Favor.get_points("Passerby")
	screen._on_gift_pressed(potion, &"")
	await get_tree().process_frame
	_check("gifting after switching credits the NEWLY selected NPC", is_equal_approx(Favor.get_points("Vendor"), GiftScreen.GIFT_FAVOR))
	_check("...not the one that was originally closest", is_equal_approx(Favor.get_points("Passerby"), passerby_points_before))

	screen.close_gift_screen()
	await get_tree().process_frame
	vendor.favor_id = ""


## The SAME item from two different origins (Inventory.TAG_*) is not worth
## the same Favor -- and shows as two separate rows, since Inventory itself
## never merges them (see its move()'s own doc comment).
func _test_tag_multipliers(yellow: NPC, player: Node2D) -> void:
	Inventory.clear()
	Favor.set_state({})
	var potion := ItemDb.get_item(&"health_potion")
	Inventory.add(potion, 1)  # untagged -- "bought"
	Inventory.add(potion, 1, Inventory.TAG_CRAFTED)
	Inventory.add(potion, 1, Inventory.TAG_MOB_DROP)

	var screen := GiftScreen.open([yellow], player)
	await get_tree().process_frame
	var plain_row := _find_row(screen, potion, &"")
	var crafted_row := _find_row(screen, potion, Inventory.TAG_CRAFTED)
	var mob_drop_row := _find_row(screen, potion, Inventory.TAG_MOB_DROP)
	_check("the same item from 3 different origins shows as 3 separate rows", plain_row != null and crafted_row != null and mob_drop_row != null)

	var plain_favor := GiftScreen.GIFT_FAVOR * float(GiftScreen.TAG_MULTIPLIERS[&""])
	var crafted_favor := GiftScreen.GIFT_FAVOR * float(GiftScreen.TAG_MULTIPLIERS[Inventory.TAG_CRAFTED])
	var mob_drop_favor := GiftScreen.GIFT_FAVOR * float(GiftScreen.TAG_MULTIPLIERS[Inventory.TAG_MOB_DROP])
	_check("crafted/looted/mob-drop origins are worth MORE favor than a plain bought one",
		crafted_favor > plain_favor and mob_drop_favor > plain_favor and mob_drop_favor != crafted_favor)
	_check("each row's own Favor label matches its origin's multiplier",
		_row_favor_label(plain_row) == "+%.0f" % plain_favor and
		_row_favor_label(crafted_row) == "+%.0f" % crafted_favor and
		_row_favor_label(mob_drop_row) == "+%.0f" % mob_drop_favor)

	screen._on_gift_pressed(potion, Inventory.TAG_MOB_DROP)
	await get_tree().process_frame
	_check("gifting the mob-drop stack grants ITS multiplied amount", is_equal_approx(Favor.get_points("Passerby"), mob_drop_favor * float(NpcProfiles.REACTION_MULTIPLIERS[NpcProfiles.reaction("Passerby", potion.id)])))
	_check("...and only removes that specific stack, not the other two origins",
		Inventory.count_of(potion) == 2 and Inventory.get_tag(_find_slot_with(potion, &"")) == &"" and Inventory.get_tag(_find_slot_with(potion, Inventory.TAG_CRAFTED)) == Inventory.TAG_CRAFTED)

	screen.close_gift_screen()
	await get_tree().process_frame
	Inventory.clear()
	Favor.set_state({})


func _row_favor_label(row: GiftStockRow) -> String:
	return (row.get_child(0) as HBoxContainer).get_child(2).text


func _find_slot_with(item: Item, tag: StringName) -> int:
	for i in Inventory.SLOT_COUNT:
		if Inventory.get_item(i) == item and Inventory.get_tag(i) == tag:
			return i
	return -1


func _find_row(screen: GiftScreen, item: Item, tag: StringName = &"") -> GiftStockRow:
	for child in screen._list_container.get_children():
		if child is GiftStockRow and child.tooltip_text == item.tooltip() and (child as GiftStockRow).tag == tag:
			return child
	return null


func _check(name: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failures += 1
