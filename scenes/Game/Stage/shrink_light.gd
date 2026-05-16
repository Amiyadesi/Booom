extends PointLight2D

@export var shrink_time:float
@export var shrink_small_value:float
@export var shrink_big_value:float

func _ready() -> void:
	var tween:= create_tween()
	tween.set_loops()
	tween.tween_property(self,"energy",0,shrink_time*.2).set_ease(Tween.EASE_IN)
	tween.tween_property(self,"energy",shrink_small_value,shrink_time*.15).set_ease(Tween.EASE_OUT).set_delay(1)
	tween.tween_property(self,"energy",0,shrink_time*.2).set_ease(Tween.EASE_IN)
	tween.tween_property(self,"energy",shrink_big_value,shrink_time*.25).set_ease(Tween.EASE_IN).set_delay(1)
	tween.tween_property(self,"energy",shrink_small_value,shrink_time*.1).set_ease(Tween.EASE_OUT)
	tween.tween_property(self,"energy",shrink_big_value,shrink_time*.1).set_ease(Tween.EASE_IN)
