class_name SwingSim
extends RefCounted

## The ceiling swing of Tongue Climb, as pure functions on a `MovementSim.State`
## and a `Swing`: a tap of the climb-up key while moving sticks the tongue to the
## ceiling and swings Freddy along it on the tongue instead of pulling him up.
## Holding the key reels him in to the ordinary hang (`reeling`). Nothing here reads
## the scene, an autoload or the input: `Player` and `TongueLash` feed it numbers.
##
## It is in its own file, not in `MovementSim`, on purpose: the solver does not
## model the swing (content may use what the solver does not model), and a change to
## `movement_sim.gd` would make every room's committed solver cache stale. It still
## uses `MovementSim`'s own shift, push and spike tests and `cfg.gravity`, so no
## movement formula is copied.
##
## The swing is a pendulum on a rope as long as the tongue, with a speed floor so a
## tap always swings out to the release angle and flies (see `floor_speed`).

## What a tick of swinging came to.
enum Result { GOING, LAUNCHED, JUMPED, BLOCKED, CRUSHED, ARRIVED }

## The shortest the rope gets, in pixels from the tip to the body's centre.
const MIN_ROPE := 12.0
## How far below the tip (px) the body's centre is put to start the ordinary hang,
## as `MovementSim.start_climb` then settles it exactly: the body's half height
## and `CLIMB_GAP` below the face.
const HANG_DEPTH := 9.0


## One swing. The numbers are set by `Player.begin_swing` from the abilities.
class Swing extends RefCounted:
	## Where the tongue is stuck, in world pixels.
	var anchor := Vector2.ZERO
	## The rope: the farthest the body's centre may be from the anchor.
	var length := 0.0
	## 1 for forward being right, -1 left: the way the swing started.
	var dir := 1.0
	## The least speed (px/s) along the arc a swing starts at.
	var boost := 260.0
	## Radians from straight down at which he lets go and flies.
	var release := deg_to_rad(50.0)
	## The least speed (px/s) he is let go at, whatever the rope.
	var launch := 170.0
	## Px/s^2 the arrows add along the way he is moving.
	var pump := 300.0
	## Being pulled in to the ordinary hang from here.
	var reeling := false
	## The key that made the swing is still down inside the tap time, so a tap or a
	## hold is not yet decided: reaching the release angle waits there (`waiting`)
	## until it is, and then launches (let go) or is reeled in (held).
	var undecided := false
	var waiting := false
	## The speed he is let go at when the wait ends.
	var launch_velocity := Vector2.ZERO
	## What the hang after a reel-in is started with (`MovementSim.start_climb`).
	var hold := 0.0
	var zip_speed := 400.0
	var relock := false


## Whether a tap swings: he is moving sideways, or an arrow is held.
static func moving(velocity_x: float, input_x: float, min_speed: float) -> bool:
	return absf(velocity_x) >= min_speed or absf(input_x) > 0.01


## The least speed along the arc at `theta` (radians from straight down)
## that still gets him to the release angle going `sw.launch`, under `gravity`.
## Any slower and the pendulum would stall short of it, so the swing is held to this.
static func floor_speed(sw: Swing, theta: float, gravity: float) -> float:
	var climb := maxf(0.0, cos(theta) - cos(sw.release))
	return sqrt(sw.launch * sw.launch + 2.0 * gravity * sw.length * climb)


## Starts `sw` (its numbers and `anchor` set) for the body in `s`: the rope is as
## long as the tongue is now, and the swing's speed is what he was moving at
## (`boost` is the least, and the floor too), along the arc. The way is the arrow
## held, if any (it is the way he faces, which is locked on the swing), else the way
## he was moving. `gravity` is the config's, for the floor.
static func start(s: MovementSim.State, sw: Swing, input_x: float, gravity: float) -> void:
	var r := s.position - sw.anchor
	sw.length = maxf(r.length(), MIN_ROPE)
	var way := signf(input_x) if absf(input_x) > 0.01 else signf(s.velocity.x)
	sw.dir = way if way != 0.0 else 1.0
	var speed := maxf(absf(s.velocity.x), sw.boost)
	speed = maxf(speed, floor_speed(sw, atan2(r.x, r.y), gravity))
	var radial := r.normalized() if r.length() > 0.001 else Vector2(0.0, 1.0)
	var tangent := Vector2(radial.y, -radial.x) * sw.dir
	sw.reeling = false
	sw.waiting = false
	s.velocity = tangent * speed
	s.climb = MovementSim.CLIMB_HOLD
	s.climb_dir = Vector2(0.0, -1.0)
	s.climb_carry_x = 0.0
	s.climb_left = INF
	s.climb_hold = INF
	s.climb_abort = false
	s.grounded = false
	s.floor_rect = Rect2()
	s.riding = -1
	s.spare_jump = false
	s.release_jump = false
	s.release_jump_full = false


## Asks the swing to give way to the ordinary hang: he is pulled in under the anchor.
static func reel_in(sw: Swing) -> void:
	sw.reeling = true


## Lets go of the swing: he falls on with the speed he has, with a spare jump (a
## full ground jump to use at any point in the fall) and his air jumps, as after
## any drop from a ceiling.
static func let_go(s: MovementSim.State) -> void:
	s.climb = MovementSim.CLIMB_NONE
	s.climb_abort = false
	s.climb_carry_x = 0.0
	s.released = true
	s.coyote = 0.0
	s.buffer = 0.0
	s.spare_jump = true
	s.air_left = s.air_jumps
	s.launched = false
	s.cut = false


## One physics tick of a swinging body. Returns what it came to; on anything but
## GOING and ARRIVED the body has let go already (`let_go`) and keeps `s.velocity`.
## `rects` are the room's solids, `movers` its moving platforms at `tick`.
static func step(
	cfg: MovementConfig,
	s: MovementSim.State,
	sw: Swing,
	rects: Array,
	input_x: float,
	jump_pressed: bool,
	delta: float,
	movers: Movers = null,
	tick := 0
) -> int:
	s.crushed = false
	s.jumped = false
	s.air_jumped = false
	s.grounded = false
	s.floor_rect = Rect2()
	s.riding = -1
	s.released = false
	s.left_by_jump = false
	s.climb_swept = Rect2()
	var has_movers := movers != null and not movers.is_empty()
	if has_movers:
		var before := s.position
		MovementSim.move_with(s, rects, movers, tick)
		if s.crushed or s.position != before:
			# A platform pushed the body off the swing.
			let_go(s)
			return Result.CRUSHED if s.crushed else Result.BLOCKED
	# A press just before the tongue stuck still counts, as on the ordinary climb.
	if jump_pressed:
		s.buffer = cfg.jump_buffer
	else:
		s.buffer = maxf(0.0, s.buffer - delta)
	if s.buffer > 0.0:
		# A swing-jump: a full ground jump on the speed he has.
		let_go(s)
		s.spare_jump = false
		s.velocity.y = -cfg.jump_speed
		s.launched = true
		s.jumped = true
		s.left_by_jump = true
		return Result.JUMPED
	var solid: Array = rects
	if has_movers:
		solid = rects + movers.rects(tick + 1)
	var start := s.position
	var result: int
	if sw.reeling:
		result = _reel_tick(s, sw, solid, delta)
	elif sw.waiting:
		# At the release angle until a tap or a hold is decided. A jump press still
		# works (it is above), and keeps the sideways speed he will launch at.
		s.velocity = sw.launch_velocity
		result = Result.GOING if sw.undecided else Result.LAUNCHED
	else:
		result = _swing_tick(cfg, s, sw, solid, input_x, delta)
		if result == Result.LAUNCHED and sw.undecided:
			sw.waiting = true
			sw.launch_velocity = s.velocity
			result = Result.GOING
	s.climb_swept = Rect2(start - MovementSim.HALF, MovementSim.HALF * 2.0).merge(Rect2(s.position - MovementSim.HALF, MovementSim.HALF * 2.0))
	if has_movers and MovementSim._touches_hazard_body(s.position, movers, tick + 1):
		s.crushed = true
		let_go(s)
		return Result.CRUSHED
	if result != Result.GOING and result != Result.ARRIVED:
		let_go(s)
		if result == Result.LAUNCHED:
			# The swing off is itself the jump: only the air jumps are left, no spare one.
			s.spare_jump = false
	return result


## The pendulum: gravity, the arrows along the swing, a rope that is as long as it
## was, a body that is kept inside the rope, and the speed floor.
static func _swing_tick(cfg: MovementConfig, s: MovementSim.State, sw: Swing, solid: Array, input_x: float, delta: float) -> int:
	var v := s.velocity
	v.y += cfg.gravity * delta
	v.x += input_x * sw.pump * delta
	var r := s.position - sw.anchor
	if r.length() > 0.001:
		# Held to the floor along the way he is going: never slower, so never a stall.
		var along_arc := Vector2(r.y, -r.x).normalized() * sw.dir
		var least := floor_speed(sw, atan2(r.x, r.y), cfg.gravity)
		var now_speed := v.dot(along_arc)
		if now_speed < least:
			v += along_arc * (least - now_speed)
	var wanted := s.position + v * delta
	var out := wanted - sw.anchor
	if out.length() > sw.length:
		out = out.normalized() * sw.length
		wanted = sw.anchor + out
		var radial := out / sw.length
		var along := v.dot(radial)
		if along > 0.0:
			v -= radial * along
	s.velocity = v
	if not _move_to(s, wanted, solid):
		return Result.BLOCKED
	var now := s.position - sw.anchor
	var angle := atan2(now.x, now.y)
	if absf(angle) >= sw.release and now.x * s.velocity.x > 0.0:
		return Result.LAUNCHED
	return Result.GOING


## The reel-in: straight toward the place under the anchor where the hang starts,
## at the pull speed, so a swing and a hold are one movement.
static func _reel_tick(s: MovementSim.State, sw: Swing, solid: Array, delta: float) -> int:
	var target := sw.anchor + Vector2(0.0, HANG_DEPTH)
	var to := target - s.position
	var dist := to.length()
	var reach := minf(sw.zip_speed * delta, dist)
	s.velocity = Vector2.ZERO
	if dist <= 0.0001:
		return Result.ARRIVED
	var wanted := s.position + to / dist * reach
	if not _move_to(s, wanted, solid):
		return Result.BLOCKED
	if reach >= dist - 0.0001:
		return Result.ARRIVED
	return Result.GOING


## Moves the body to `wanted` in steps no longer than the tongue's, against the
## solids, so nothing is skipped. False if something stopped it short.
static func _move_to(s: MovementSim.State, wanted: Vector2, solid: Array) -> bool:
	var to := wanted - s.position
	var dist := to.length()
	if dist < 0.0001:
		return true
	var along := to / dist
	var done := 0.0
	while done < dist - 0.0001:
		var piece := minf(dist - done, MovementSim.CLIMB_STEP)
		var next := MovementSim._shift(s.position, along * piece, solid)
		var moved := (next - s.position).length()
		s.position = next
		done += piece
		if moved < piece - 0.001:
			# What stopped it takes the speed it was moving into.
			if absf(wanted.x - s.position.x) > 0.01:
				s.velocity.x = 0.0
			if absf(wanted.y - s.position.y) > 0.01:
				s.velocity.y = 0.0
			return false
	return true
