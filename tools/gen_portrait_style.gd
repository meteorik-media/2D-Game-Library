extends SceneTree
## Rebuilds the Dialogic style that uses the portrait textbox:
##   <godot> --headless -s res://tools/gen_portrait_style.gd

const PARTS := "res://addons/dialogic/Modules/DefaultLayoutParts/"
const OUT := "res://dialogic/portrait_style.tres"


func _initialize() -> void:
	var style: DialogicStyle = load("res://addons/dialogic/Resources/dialogic_style.gd").new("Portrait")
	style.add_layer(PARTS + "Layer_Input/full_advance_input_layer.tscn", {}, "10")
	style.add_layer("res://scenes/portrait/portrait_textbox.tscn", {}, "11")
	style.add_layer(PARTS + "Layer_VN_Choices/vn_choice_layer.tscn", {}, "12")
	print("saved: ", ResourceSaver.save(style, OUT))
	quit()
