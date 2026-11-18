class_name Troop
extends Resource
## Definition of one deployable ArcadeClash unit (or spell) -- mirrors
## Card/CardDb's own shape (scenes/screens/card.gd), but covers 4 different
## `kind`s that all still plug into the same Battler-ready stat shape (see
## ArcadeClashUnit/ArcadeClashBoard):
##   &"troop"     -- deployed anywhere in your own HALF of the board, on
##                   terrain its `domain` can actually stand on (see
##                   ArcadeClashBoard.is_valid_deploy_cell()), then paths on
##                   its own toward the enemy tower.
##   &"building"  -- deployed the same way (own half, domain-matched
##                   terrain), but never moves (its own `speed` is
##                   ignored); self-destructs after `lifespan` seconds
##                   regardless of HP (0 = doesn't apply -- only buildings
##                   use this). An `attack` of 0 makes it a pure
##                   aggro-stealing shield instead of a turret.
##   &"artillery" -- a one-shot spell, never placed on the board as a unit:
##                   casting it (ArcadeClashBoard.cast_artillery()) deals
##                   `attack` damage to every troop/building (either side,
##                   never a tower) within `radius` cells of wherever you
##                   click -- can be cast anywhere on the board, no deploy-
##                   cell restriction at all. `domain`/`hp`/`defense`/
##                   `speed`/`attack_cooldown`/`lifespan` don't apply.
##   &"tower"     -- never appears in a deploy palette; ArcadeClashBoard
##                   spawns exactly one per side at match start (see
##                   TOWER_TROOP_ID) and the "Mover Torre" action
##                   repositions it, restricted to just that side's own
##                   safe zone (ArcadeClashBoard.is_valid_tower_cell()) --
##                   destroying the opponent's is the win condition.
## Author new ones as .tres files in scenes/screens/troops/ and register
## them in TroopDb.

@export var id: StringName = &""
@export var display_name := ""
@export var cost := 1
@export var kind: StringName = &"troop"
## Which terrain a TROOP can path across (irrelevant for a building/tower,
## which never move under their own power) -- &"land" (never enters water),
## &"water" (never leaves it -- a naval specialist, not a jack-of-all-trades),
## &"amphibious" (crosses both freely), or &"flying" (ignores terrain AND
## buildings entirely, a straight line to wherever it's going).
@export var domain: StringName = &"land"
@export var hp := 1
@export var attack := 1
@export var defense := 0
## Board-rows per second it walks while nothing's blocking it. Ignored for
## a building/tower.
@export var speed := 1.0
## How close (in rows) it needs to be to an enemy thing before it stops
## closing the distance and starts fighting instead -- a melee troop's own
## "reach", or a turret building's real firing range.
@export var attack_range := 0.8
## Seconds between hits once something's in range.
@export var attack_cooldown := 1.0
## Buildings only: seconds until it self-destructs on its own, regardless
## of how much HP it has left. 0 means "doesn't apply" (troops/towers).
@export var lifespan := 0.0
## Artillery only: the blast radius (in cells) around the clicked cell that
## takes `attack` damage on cast. 0 means "doesn't apply" (everything else).
@export var radius := 0.0
## Placeholder look until real troop art exists -- tints the unit's
## CharacterSprite, same convention as Item.color/Card.color.
@export var color := Color.WHITE
