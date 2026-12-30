class_name HealthPip
extends Node2D

## A health pip lying in a room. Touch it and the frame gains a heart, filled:
## GameState.health goes up by Progression.HP_PER_HEART. A death costs half a
## heart, and with any health left puts the player back on the last safe floor
## instead of at their save room. Taking it is kept in the flags, so the room
## builds without it from then on, even once the heart is emptied.

var def: EntityDef
var _age := 0.0
var _lift := 0.0
## Off for the shape capture (`tools/pixel_check.sh --shapes`).
var sparkles := true
var _sparkle_frame := -1


func _init(entity: EntityDef = null) -> void:
	def = entity
	# The bob is drawn in _process, so interpolation would have nothing to smooth.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func flag_for(entity: EntityDef) -> String:
	return "health:" + entity.id


## The area that collects it, in world pixels.
func rect() -> Rect2:
	return Rect2(global_position - Vector2(Pickup.HALF, Pickup.HALF + Token.RAISE), Vector2(Pickup.HALF, Pickup.HALF) * 2.0)


func collect() -> void:
	var burst := Shatter.new()
	burst.position = position
	get_parent().add_child(burst)
	queue_free()


func _process(delta: float) -> void:
	_age += delta
	var lift := roundf(sin(_age * 3.0) * 1.5)
	if lift != _lift:
		_lift = lift
		queue_redraw()
	var frame := int(_age * Pickup.SPARKLE_FPS)
	if frame != _sparkle_frame:
		_sparkle_frame = frame
		queue_redraw()


## A red heart, 1.5 times the HUD's 8 x 6 one, bobbing, centred on the bob point, so it
## reads as the heart it becomes.
func _draw() -> void:
	if sparkles:
		Pickup.draw_sparkles(self, Vector2(0.0, -Token.RAISE), _age, Color(1.0, 0.75, 0.8))
	PixelArt.draw(self, "pip", Vector2(0.0, _lift - Token.RAISE), Palette.RED)
