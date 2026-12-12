extends "res://scripts/entities/dream_player.gd"
## The dock director supplies screen coordinates already. The live stage underneath
## this SubViewport has an entirely different view from the cutscene.

func character_screen_direction(map_direction: Vector2, _from_fist_guard := false) -> Vector2:
	return map_direction.normalized()
