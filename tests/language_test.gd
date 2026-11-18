extends Node
## Switches the language ES -> EN -> ES with menus already built/open and
## fails if any visible label/button text is still the untranslated source
## string afterwards (the "toggle isn't real-time" bug class).
##   <godot> --headless res://tests/language_test.tscn

var _failures := 0


func _ready() -> void:
	OptionsStore.set_language("es")

	var chrome: Node = load("res://scenes/world_chrome/world_chrome.tscn").instantiate()
	add_child(chrome)
	var options: Node = load("res://scenes/screens/options_screen.tscn").instantiate()
	add_child(options)
	var main_menu: Node = load("res://scenes/main_menu/main_menu.tscn").instantiate()
	add_child(main_menu)
	await get_tree().process_frame

	OptionsStore.set_language("en")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("chrome (EN)", chrome, "en")
	_check("options screen (EN)", options, "en")
	_check("main menu (EN)", main_menu, "en")

	OptionsStore.set_language("es")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("chrome (ES)", chrome, "es")
	_check("options screen (ES)", options, "es")
	_check("main menu (ES)", main_menu, "es")

	print("\n" + ("OK" if _failures == 0 else "FAILED (%d)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## In EN, no text may still be a Spanish source key of Loc.EN; in ES, no text
## may be an English translation value.
func _check(label: String, root: Node, lang: String) -> void:
	var bad: Array[String] = []
	for node in _all_nodes(root):
		if node.is_queued_for_deletion():
			continue
		var text := ""
		if node is Label or node is Button:
			text = node.text
		if text == "":
			continue
		if lang == "en" and Loc.EN.has(text) and Loc.EN[text] != text:
			bad.append(text)
		elif lang == "es" and Loc.EN.values().has(text) and not Loc.EN.has(text):
			bad.append(text)
	if bad.is_empty():
		print("PASS  %s: all text in the right language" % label)
	else:
		print("FAIL  %s: stale text %s" % [label, bad])
		_failures += 1


func _all_nodes(n: Node) -> Array[Node]:
	var out: Array[Node] = [n]
	for c in n.get_children():
		out.append_array(_all_nodes(c))
	return out
