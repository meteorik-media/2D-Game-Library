class_name Card
extends Resource
## Definition of one playable card-battler unit -- mirrors Item/ItemDb's own
## shape (scenes/inventory/item.gd), but scoped to ArcadeCardBattler only.
## Its stats plug straight into Battler.setup() (hp/attack/defense) -- see
## ArcadeCardBattlerBoard._spawn_unit(). Author new ones as .tres files in
## scenes/screens/cards/ and register them in CardDb.

@export var id: StringName = &""
@export var display_name := ""
@export var cost := 1
## &"melee" (front-line, deals attack to whatever it hits), &"ranged" (deals
## attack the same way -- always the enemy lane's frontmost unit, same as
## melee, see ArcadeCardBattlerBoard's class doc -- just a different stat
## shape/animation and AI placement preference), or &"healer" (`attack` is
## repurposed as heal power -- see ArcadeCardBattlerBoard._apply_heal()).
@export var unit_type: StringName = &"melee"
@export var attack := 1
@export var defense := 0
@export var hp := 1
## Placeholder look until real card art exists -- tints the unit's
## CharacterSprite, same convention as Item.color.
@export var color := Color.WHITE
