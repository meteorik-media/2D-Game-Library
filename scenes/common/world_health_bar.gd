class_name WorldHealthBar
extends Node2D
## Thin health bar drawn above an actor, only visible while it's damaged.
## Position it as a child of the actor (e.g. y = -44 above a 64px sprite).

const SIZE := Vector2(40, 5)
const BACK_COLOR := Color(0, 0, 0, 0.6)
const FILL_COLOR := Color(0.85, 0.2, 0.2)

var _fraction := 1.0


func bind(health: Health) -> void:
	health.changed.connect(_on_changed)
	visible = false


func _on_changed(hp: int, max_hp: int) -> void:
	_fraction = float(hp) / float(max_hp) if max_hp > 0 else 0.0
	visible = hp > 0 and hp < max_hp
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-SIZE.x / 2.0, 0, SIZE.x, SIZE.y), BACK_COLOR)
	draw_rect(Rect2(-SIZE.x / 2.0, 0, SIZE.x * _fraction, SIZE.y), FILL_COLOR)
