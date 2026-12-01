class_name Pickup
extends Node2D

## An upgrade lying in a room. Touch it and it is yours for good: the flag is
## kept in GameState, so the room builds without it from then on.

const HALF := 4.0
## Sparkles drift up off the diamond so it stands out from the room. Each lives
## SPARKLE_LIFE seconds, staggered, on whole pixels and a stepped frame rate.
const SPARKLES := 6
const SPARKLE_LIFE := 1.4
const SPARKLE_FPS := 8.0
const SPARKLE_COLOR := Color(1.0, 0.95, 0.6)

var def: EntityDef
var _age := 0.0
var _lift := 0.0
## Off for the shape capture (`tools/pixel_check.sh --shapes`), which reads the sprite alone.
var sparkles := true
var _sparkle_frame := -1


func _init(entity: EntityDef = null) -> void:
	def = entity
	# The bob is drawn in _process, so interpolation would have nothing to smooth.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func flag_for(entity: EntityDef) -> String:
	return "pickup:" + entity.id


## The area that collects it, in world pixels.
func rect() -> Rect2:
	return Rect2(global_position - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0)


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
	var frame := int(_age * SPARKLE_FPS)
	if frame != _sparkle_frame:
		_sparkle_frame = frame
		queue_redraw()


## A diamond that bobs a pixel or two, with a hollow middle so it reads as a
## thing to take and not as a block.
func _draw() -> void:
	var c := Vector2(0.0, _lift)
	# Sparkles first, so the sprite and its hollow cover any that drift inside it.
	# They rise from the un-bobbed centre, so the bob does not make them jitter.
	if sparkles:
		draw_sparkles(self, Vector2.ZERO, _age)
	PixelArt.draw(self, "token", c)
	draw_rect(Rect2(c + Vector2(-1, -1), Vector2(2, 2)), Color.BLACK)


## Shared by every collectible: sparkles drifting up from the un-bobbed centre `c`.
static func draw_sparkles(canvas: CanvasItem, c: Vector2, age: float, color := SPARKLE_COLOR) -> void:
	for i in SPARKLES:
		var phase := age / SPARKLE_LIFE + float(i) / SPARKLES
		var t := fposmod(phase, 1.0)
		# Each cycle of each sparkle picks its own spot, from a fixed hash.
		var h := (int(floorf(phase)) * 7 + i * 13) % 11
		var p := c + Vector2(roundf(float(h - 5) * 1.2), roundf(4.0 - t * 10.0))
		canvas.draw_rect(Rect2(p, Vector2(1, 1)), color)
