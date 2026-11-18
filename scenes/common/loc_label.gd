extends Label
## A Label whose text is authored in Spanish in the .tscn: binds it through Loc
## so it follows the language (and re-translates live on a language change).


func _ready() -> void:
	Loc.bind(self, text)
