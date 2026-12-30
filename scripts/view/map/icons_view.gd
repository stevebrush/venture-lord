extends CanvasLayer
## The pictures over the building that is chosen or being placed, drawn on the screen: one for each thing that makes it a good place to
## work, green for what is near and gray for what isn't. See rating_look.gd.

const JobRating := preload("res://scripts/sim/job_rating.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")

const OVER := 16.0  ## Points above what it hangs over.

var row := Sprite2D.new()


func _init() -> void:
	row.scale = Vector2.ONE / 2.0
	row.hide()
	add_child(row)


func show_icons(camera: Camera3D, over: Vector3, has: Array[JobRating.Part], of: Array[JobRating.Part]) -> void:
	row.visible = not of.is_empty()
	if row.visible:
		row.texture = RatingLook.icons(has, of, RatingLook.BIG)
		row.position = camera.unproject_position(over) - Vector2(0, OVER)
