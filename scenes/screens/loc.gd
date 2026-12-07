class_name Loc
## Lightweight ES->EN translator for STATIC UI chrome (menu/screen titles,
## button labels, instructions). The project's source strings are authored
## in Spanish (the current default/majority language across Main Menu,
## Options, Pausa/Inventario/Keybinds/Opciones, etc.) -- this looks up the
## English string when OptionsStore.language == "en", and is a no-op
## otherwise.
##
## NOT for Dialogic dialogue content -- that goes through Godot's own
## TranslationServer instead (see OptionsStore.set_language()), since
## Dialogic ships its own CSV/PO translation catalog workflow that plugs
## into real Translation resources rather than a hardcoded dictionary here.
##
## UiKit.label()/body_text()/button()/tab_button() already call this
## internally, so most screens get translated for free just by building
## their UI through those helpers. Call it directly only where a Control's
## text is set some other way (a raw Label/Button/CheckButton, or text read
## straight off a .tscn in _ready()).

static func t(text: String) -> String:
	if OptionsStore.language != "en":
		return text
	return String(EN.get(text, text))


## Sets `node.text` (a Label/Button/CheckButton) to the translation of
## `source` AND remembers the Spanish source on the node, so a language switch
## can re-translate it in place later -- see retranslate_tree(). Use this
## instead of `node.text = Loc.t(...)` for any control that can outlive a
## language change (anything on screen while Options is open).
static func bind(node: Control, source: String) -> void:
	node.set_meta(META_KEY, source)
	node.set("text", t(source))


## Re-applies the current language to every node under `root` that was set up
## through bind() (and so UiKit.label()/button()/tab_button()). Called by
## OptionsStore right after a language change, on the whole scene tree, so
## already-open screens update immediately without each needing its own
## language_changed listener.
static func retranslate_tree(root: Node) -> void:
	if root.has_meta(META_KEY):
		root.set("text", t(String(root.get_meta(META_KEY))))
	for child in root.get_children():
		retranslate_tree(child)


const META_KEY := &"loc_source"


const EN := {
	# ---- main_menu.gd (main_menu.tscn button text) ----
	"Jugar": "Play",
	"Opciones": "Options",
	"Salir": "Quit",

	# ---- screen_base.gd ----
	"Volver": "Back",

	# ---- portrait_maker.gd ----
	"Retrato": "Portrait",
	"Peinado": "Hairstyle",
	"Color de pelo": "Hair color",
	"Piel": "Skin",
	"Color de accesorio": "Accessory color",
	"Emoción": "Mood",

	# ---- options_screen.gd ----
	"OPCIONES": "OPTIONS",
	"Volumen": "Volume",
	"Pantalla completa": "Fullscreen",
	"Idioma": "Language",
	"Tema": "Theme",
	"Texturas": "Textures",
	"Escala de interfaz": "UI scale",
	"Zoom del mundo": "World zoom",

	# ---- choose_world_type_screen.gd ----
	"ELEGIR TIPO DE MUNDO": "CHOOSE WORLD TYPE",
	"Isométrico": "Isometric",
	"Cuadrado sin texturas, movimiento libre con flechas.":
		"Textureless square room, free movement with arrow keys.",
	"Mismo cuarto 10x10, con tiles placeholder isométricos.":
		"Same 10x10 room, with placeholder isometric tiles.",
	"Próximamente": "Coming Soon",
	"Elegir": "Choose",

	# ---- pause_menu.gd (tab labels + buttons) ----
	"Pausa": "Pause",
	"Minimapa": "Minimap",
	"Mostrar NPCs": "Show NPCs",
	"No hay mapa en esta zona": "No map for this area",
	"Clic en una sala para viajar": "Click a room to travel",
	"clic para viajar": "click to travel",
	"estás aquí": "you are here",
	"Sala principal": "Main room",
	"Sala del botín": "Loot room",
	"Arcade": "Arcade",
	"Habitación": "Bedroom",
	"Inventario": "Inventory",
	"Reanudar": "Resume",
	"Salir al menú": "Quit to menu",

	# ---- keybinds_panel.gd ----
	"Abrir Pausa": "Open Pause",
	"Abrir Inventario": "Open Inventory",
	"Mover Izquierda": "Move Left",
	"Mover Derecha": "Move Right",
	"Mover Arriba": "Move Up",
	"Mover Abajo": "Move Down",
	"Correr": "Sprint",
	"Barra rápida 1": "Hotbar 1",
	"Barra rápida 2": "Hotbar 2",
	"Barra rápida 3": "Hotbar 3",
	"Barra rápida 4": "Hotbar 4",
	"Barra rápida 5": "Hotbar 5",
	"Barra rápida 6": "Hotbar 6",
	"Barra rápida 7": "Hotbar 7",
	"Barra rápida 8": "Hotbar 8",
	"Barra rápida 9": "Hotbar 9",
	"Barra rápida 10": "Hotbar 10",
	"Barra rápida 11": "Hotbar 11",
	"Barra rápida 12": "Hotbar 12",
	"Atacar": "Attack",
	"Interactuar": "Interact",
	"Soltar item": "Drop item",
	"Avanzar Diálogo": "Advance Dialogue",
	"Abrir Devtools": "Open Devtools",
	"Mostrar grid": "Show grid",
	"Mostrar hitboxes": "Show hitboxes",
	"Mostrar controles del reloj": "Show clock controls",
	"Dar items de prueba": "Give test items",
	"Vaciar inventario": "Clear inventory",
	"Dar 100 de oro": "Give 100 gold",
	"Tienda": "Shop",
	"En construcción": "Under construction",
	"Cerrar": "Close",
	"Jugador": "Player",

	# ---- save_slots_screen.gd / pause menu / main menu ----
	"Guardar partida": "Save game",
	"Cargar partida": "Load game",
	"GUARDAR PARTIDA": "SAVE GAME",
	"CARGAR PARTIDA": "LOAD GAME",
	"Cargar": "Load",
	"Ranura": "Slot",
	"Vacío": "Empty",
	"Día": "Day",
	"Partida guardada.": "Game saved.",
	"No se pudo guardar.": "Couldn't save.",
	"No se pudo cargar.": "Couldn't load.",
	"¿Sobrescribir?": "Overwrite?",
	"Sí": "Yes",
	"Cancelar": "Cancel",
	"Borrar": "Delete",
	"¿Borrar?": "Delete?",
	"Partida borrada.": "Save deleted.",
	"Interactúa para sentarte": "Interact to sit",
	"Le encanta": "Loves it",
	"Le gusta": "Likes it",
	"Le da igual": "Doesn't mind",
	"No le gusta": "Dislikes it",
	"Lo odia": "Hates it",
	" ¡Cumpleaños!": " Birthday!",

	# ---- scenes/inventory/items/*.tres + item categories/tooltips ----
	"Poción de vida": "Health potion",
	"Sabe a fresa, dicen.": "Tastes of strawberry, they say.",
	"Manzana": "Apple",
	"Crujiente y roja.": "Crisp and red.",
	"Llave oxidada": "Rusty key",
	"Abre algo, algún día.": "Opens something, someday.",
	"Piedra": "Stone",
	"Una piedra. Muy piedra.": "A stone. Very stone.",
	"Espada de madera": "Wooden sword",
	"Mejor que nada. Golpea más fuerte.": "Better than nothing. Hits harder.",
	"Pico de madera": "Wooden pickaxe",
	"Rompe lo que hayas colocado.": "Breaks whatever you've placed.",
	"Bloque de madera": "Wood block",
	"Colócalo en la celda bajo el cursor.": "Place it on the cell under the cursor.",
	"Mesa de madera": "Wooden table",
	"Un mueble. Colócalo en la celda bajo el cursor.": "A piece of furniture. Place it on the cell under the cursor.",
	"Gorro de cuero": "Leather cap",
	"Protege la cabeza.": "Protects your head.",
	"Túnica de tela": "Cloth tunic",
	"Ligera y cómoda.": "Light and comfortable.",
	"Botas de cuero": "Leather boots",
	"Buen agarre.": "Good grip.",
	"Anillo de cobre": "Copper ring",
	"Un anillo sencillo.": "A plain ring.",
	"Amuleto de la suerte": "Lucky amulet",
	"No se sabe si funciona.": "Nobody knows if it works.",
	"Herramienta": "Tool",
	"Consumible": "Consumable",
	"Ropa": "Clothes",
	"Colocable": "Placeable",
	"Material": "Material",
	"Sin categoría": "Untagged",
	"Cabeza": "Head",
	"Torso": "Chest",
	"Piernas": "Legs",
	"Pies": "Feet",
	"Cuello": "Neck",
	"Anillo": "Ring",
	"Accesorio": "Accessory",
	"Daño": "Damage",
	"Rompe objetos colocados": "Breaks placed objects",
	"Cura": "Heals",
	"Se lleva en": "Worn on",
	"Defensa": "Defense",

	# ---- shop_screen.gd ----
	"Todo": "All",
	"Comprar": "Buy",
	"Vender": "Sell",
	"No tienes suficiente oro.": "Not enough gold.",
	"Inventario lleno.": "Inventory full.",
	"Compraste %s.": "Bought %s.",
	"Vendiste %s.": "Sold %s.",
	"No hay nada en esta categoría.": "Nothing in this category.",
	"No tienes nada para vender aquí.": "You have nothing to sell here.",
	# Added: previously untranslated strings
	"Llega al favor máximo con un personaje.": "Reach max Favor with a character.",
	"Equípate tu primera prenda.": "Equip your first piece of clothing.",
	"Compra algo en una tienda.": "Buy something in a shop.",
	"Puntería": "Marksman",
	"Combinación Perfecta": "Perfect Combo",
	"Maestro del Arcade": "Arcade Master",
	"Supera los 6 minijuegos.": "Beat all 6 minigames.",
	"Botín de enemigo": "Enemy loot",
	"¡Logro desbloqueado!": "Achievement unlocked!",
	"Click: todo el montón. Click derecho: de a uno. Arrastrando: derecho pone uno en cada celda, izquierdo reparte en partes iguales.": "Click: the whole stack. Right click: one at a time. Dragging: right puts one in each cell, left splits evenly.",
	"Interactúa para jugar": "Interact to play",
	"Interactúa para craftear": "Interact to craft",
	"Interactúa para dormir": "Interact to sleep",
	"Interactúa para ver logros": "Interact to view achievements",
	"Interactúa para ver el minimapa": "Interact to view the minimap",
	"Muévete para levantarte": "Move to stand up",
	"Dice que se mudó aquí \"solo de paso\", hace ya bastante tiempo.": "Says they moved here \"just passing through\", quite a while ago.",
	"En el fondo le encanta tener alguien con quien charlar por las mañanas.": "Deep down, they love having someone to chat with in the mornings.",
	"Viajero que va y viene entre la tienda y la sala principal.": "Traveler who comes and goes between the shop and the main room.",
	"Guarda un mapa viejo lleno de lugares que todavía no visita.": "Keeps an old map full of places they haven't visited yet.",
	"Herrería": "Smithy",
	"Elige una carta y toca una casilla vacía de tu lado (abajo). La fila de enfrente recibe los golpes del rival -- pon ahí a tus unidades resistentes, y a las de rango/curación más atrás.": "Pick a card and tap an empty cell on your side (bottom). The front row takes the opponent's hits -- put your tough units there and ranged/healing ones further back.",
	"Ganaste el volado: empiezas tú": "You won the coin flip: you go first",
	"Ese lado es del oponente": "That side is the opponent's",
	"Elige una carta de tu mano primero": "Pick a card from your hand first",
	"Ya hay una carta ahí": "There is already a card there",
	"No hay suficiente energía": "Not enough energy",
	"¡Ganaste el duelo!": "You won the duel!",
	"Tu vida llegó a 0": "Your life reached 0",
	"Vida: %d  /  Oponente: %d": "Life: %d  /  Opponent: %d",
	"Energía: %d": "Energy: %d",
	"Elige una tropa, edificio o carta de artillería. Tropas/edificios se sueltan en cualquier casilla vacía de tu lado del mapa (según el terreno que soporten); la artillería se lanza en cualquier casilla del tablero. \"Mover Torre\" solo reubica tu torre dentro de tu zona segura. \"Guardia\" hace que la próxima tropa que sueltes se quede en su casilla defendiendo en vez de avanzar. Destruye la torre rival antes de que la tuya caiga.": "Pick a troop, building or artillery card. Troops/buildings drop on any empty cell on your side of the map (depending on the terrain they support); artillery can be cast on any cell of the board. \"Move Tower\" only relocates your tower within your safe zone. \"Guard\" makes the next troop you drop stay on its cell defending instead of advancing. Destroy the enemy tower before yours falls.",
	"Esa casilla no es válida -- debe ser de tu zona segura y estar vacía": "That cell is not valid -- it must be in your safe zone and empty",
	"Elige una tropa, edificio o artillería primero": "Pick a troop, building or artillery first",
	"Esa casilla no es válida -- debe ser de tu lado del mapa y del terreno correcto": "That cell is not valid -- it must be on your side of the map and the right terrain",
	"¡Destruiste la torre rival!": "You destroyed the enemy tower!",
	"Ese movimiento no forma un combo": "That move doesn't make a combo",
	"¡Meta alcanzada!": "Goal reached!",
	"Sin movimientos -- no llegaste a la meta": "Out of moves -- you didn't reach the goal",
	"Cambia de carril (botones, flechas, o toca un carril) o salta (Espacio/W) para librar los obstáculos bajos. Un golpe termina la carrera -- los obstáculos altos no se pueden saltar.": "Switch lanes (buttons, arrows, or tap a lane) or jump (Space/W) to clear low obstacles. One hit ends the run -- tall obstacles can't be jumped.",
	"Ruta (solo sin disparadores en circuito)": "Route (only with no triggers on the loop)",
	"⟳ Horario": "⟳ Clockwise",
	"⟲ Antihorario": "⟲ Counterclockwise",
	"Casillas de espera": "Waiting cells",
	"Nivel 1 / 2": "Level 1 / 2",
	"Nivel 2 / 2 -- capa superior": "Level 2 / 2 -- top layer",
	"¡Derrota! No quedó ninguna casilla de espera libre para un disparador que regresaba.": "Defeat! No waiting cell was free for a returning trigger.",
	"¡Capa superior lista! Empieza la capa inferior.": "Top layer done! The bottom layer begins.",
	"Nivel 2 / 2 -- capa inferior": "Level 2 / 2 -- bottom layer",
	"¡Ambos niveles superados!": "Both levels cleared!",
	"Elige una torre y toca una celda fuera del camino para colocarla.": "Pick a tower and tap a cell off the path to place it.",
	"¡Todas las oleadas superadas!": "All waves cleared!",
	"Sin vidas -- se te escaparon demasiados enemigos": "Out of lives -- too many enemies got through",
	"Ahí no se puede construir": "You can't build there",
	"\nCumpleaños: día %d (cada %d días)": "\nBirthday: day %d (every %d days)",
	"\n¡Hoy es su cumpleaños! Un regalo vale el doble.": "\nIt's their birthday today! A gift is worth double.",
	"\nCumpleaños: ??? (Favor nivel %d)": "\nBirthday: ??? (Favor level %d)",
	"Vida: %d / %d": "Life: %d / %d",
	"Un regalo vale más según de dónde salió:": "A gift is worth more depending on where it came from:",
	"Aún no sabes qué le gusta. Regálale cosas para descubrirlo.": "You don't know what they like yet. Give them gifts to find out.",
	"Hay más por descubrir...": "There is more to discover...",
	"Sube tu Favor con %s a nivel %d para conocer su horario. (Nivel actual: %d)": "Raise your Favor with %s to level %d to learn their schedule. (Current level: %d)",
	"No tiene un horario fijo.": "They have no fixed schedule.",
	"Su día:\n": "Their day:\n",
	"Nivel de Favor %d / %d": "Favor level %d / %d",
	"Nivel de Favor %d / %d  ·  %.0f / %.0f": "Favor level %d / %d  ·  %.0f / %.0f",
	"No tienes nada para regalar.": "You have nothing to give.",
	"Arcade (en construcción)": "Arcade (under construction)",
	"Este minijuego todavía no existe -- por ahora solo la maquinita y esta pantalla.": "This minigame doesn't exist yet -- for now only the little machine and this screen.",
	"¡Ganaste! +%d oro": "You won! +%d gold",
	"Música": "Music",
	"¿Seguro que quieres dormir y pasar al día siguiente?": "Are you sure you want to sleep and skip to the next day?",
	"Restablecidos los valores predeterminados.": "Defaults restored.",
	"Coliseo — sobrevive las oleadas. Vuelve a la puerta sur para salir.": "Coliseum — survive the waves. Return to the south door to leave.",
	"WASD/Flechas para moverte — Esc para pausar, E para inventario": "WASD/Arrows to move — Esc to pause, E for inventory",
}
