class_name T
## Every number that shapes the game, copied from the iOS version's defaults (Tuning.swift + LiveTuning.swift).
## Units are pixels of the original art: one screen is 640 tall. Y points UP in all game logic.

# World
const VIEW_HEIGHT := 640.0
const SKY_SCREENS := 2.5
const WORLD_HEIGHT := SKY_SCREENS * VIEW_HEIGHT
# The path occupies the bottom 44 pixels of the artwork. Set the gameplay
# floor near its centre so the running sprite's feet sit on the path.
const GROUND_Y := 23.0
const CEILING_MARGIN := 30.0

# Player
const GRAVITY := -2000.0
const THRUST := 4400.0
const MAX_RISE := 760.0
const MAX_FALL := -1200.0
const PLAYER_RADIUS := 26.0
const PLAYER_SCREEN_X := 0.28

# Run speed and difficulty
const START_SPEED := 355.0
const MAX_SPEED := 760.0
const FULL_DIFFICULTY_METRES := 2400.0
const MOVING_MINES := 1.0
const BIRD_RATE := 1.0
const HELMET_SPIN := 70.0  # degrees per second

# Quetzal rush
const QUETZAL_EVERY_METRES := 450.0
const RUSH_DURATION := 5.0
const RUSH_SPEED := 1.55
const QUETZAL_POINTS := 50

# Eclipse
const ECLIPSE_CHANCE := 0.35
const ECLIPSE_FROM_DAY := 2
const ECLIPSE_SECONDS := 15.0

# Weather
const WEATHER_ON := true
const STORM_EVERY := 75.0
const STORM_LENGTH := 25.0
const RAIN_AMOUNT := 1.0
const LIGHTNING_EVERY := 6.0

# Aliens
const ALIEN_RATE := 1.0
static var walker_from_metres := 300.0
static var flyer_from_metres := 600.0
const LASER_SPEED := 520.0
const LASER_CHARGE := 0.6
const LASER_BURST := 2
const FLYER_HOVER := 4.0
const WALKER_POINTS := 30
const FLYER_POINTS := 25
const WALKER_SCALE := 0.68
const WALKER_FOOT_DEPTH := 149.0
const PIXELS_PER_METRE := 64.0

# Rapid fire
const SHOT_SPEED_FACTOR := 2.0
const SHOT_LIFE_MIN := 0.6
const SHOT_LIFE_MAX := 1.3
const COMBO_WINDOW := 1.5
const HITS_PER_COMBO_STEP := 3
const MAX_SHOTS := 60

# Ball (bouncy-ball mode)
const BALL_SIZE := 1.15
const BALL_RADIUS := 13.0 * BALL_SIZE
const THROW_SPEED := 1700.0
const BALL_GRAVITY := 600.0
const BOUNCE := 1.0
const WALL_BOUNCE := 1.0
const HIT_BOUNCE := 1.0
const MAX_BALL_SPEED := 2800.0
const RETURN_AFTER := 0.9
const HOMING := 2.5
const RETURN_SPEED := 1600.0
const MAX_AIR_TIME := 2.0
const CATCH_RADIUS := 64.0
const BALL_RECHARGE := 1.0
const CATCH_DELAY := 0.15
const MIN_FLOOR_BOUNCE := 300.0
const MAX_MULTIPLIER := 5

# Scoring
const MAIZE_POINTS := 1
const CATCH_POINTS := 2
const MINE_POINTS := 10
const BIRD_POINTS := 15
const HOOP_POINTS := 25

# Underworld (Xibalba)
const UNDERWORLD_BASE := -840.0
const CAVE_FLOOR_HEIGHT := 23.0
const CAVE_CEILING_DEPTH := 100.0
const SOUL_SECONDS := 26.0
const SOUL_SECONDS_PER_TRIP := 4.0
const SOUL_SECONDS_MIN := 8.0
const SOUL_PER_WISP := 0.12
const RINGS_TO_RISE := 3
const MAX_RINGS_TO_RISE := 8
const RING_POINTS := 30
const WISP_POINTS := 2
const STALACTITE_POINTS := 10
const SERPENT_POINTS := 25
const SKULL_POINTS := 20  # the demon bats (they took over from the floating skulls)
const STALACTITE_TRIGGER_DISTANCE := 280.0
const INVULNERABLE_TIME := 2.0

# Serpent
const SERPENT_SPEED := 120.0
const SERPENT_WAVE := 120.0
const SERPENT_WAVE_SPEED := 2.4
const SERPENT_LENGTH := 13
const SERPENT_SPACING := 24.0

# Camera
const CAMERA_FOLLOW := 6.0

# Background and day cycle
const TIME_OF_DAY_DURATION := 20.0
const DAY_BONUS := 250
## The Galaga-style bonus stage after each completed day. Switch off to ship without it.
const BONUS_STAGE_ON := true
const PERFECT_BONUS_PER_MAIZE := 3
const CROSSFADE_DURATION := 2.5

# Spawning
const FIRST_SPAWN_DISTANCE := 900.0
const MIN_GAP := 260.0
const MAX_GAP := 560.0
const BIRD_WARNING_TIME := 1.3


## The two worlds: 0 = above, 1 = underworld.
const ABOVE := 0
const UNDERWORLD := 1

static func floor_of(realm: int) -> float:
	return GROUND_Y if realm == ABOVE else UNDERWORLD_BASE + CAVE_FLOOR_HEIGHT

static func ceiling_of(realm: int) -> float:
	return WORLD_HEIGHT - CEILING_MARGIN if realm == ABOVE else UNDERWORLD_BASE + VIEW_HEIGHT - CAVE_CEILING_DEPTH

static func camera_min(realm: int) -> float:
	return VIEW_HEIGHT / 2.0 if realm == ABOVE else UNDERWORLD_BASE + VIEW_HEIGHT / 2.0

static func camera_max(realm: int) -> float:
	return WORLD_HEIGHT - VIEW_HEIGHT / 2.0 if realm == ABOVE else UNDERWORLD_BASE + VIEW_HEIGHT / 2.0

static func hyp(dx: float, dy: float) -> float:
	return sqrt(dx * dx + dy * dy)

## Converts a game point (y up) to a Godot position (y down).
static func v(x: float, y: float) -> Vector2:
	return Vector2(x, -y)

## SpriteKit zPosition → Godot z_index.
static func z(value: float) -> int:
	return int(round(value * 10.0))
