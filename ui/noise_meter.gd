class_name NoiseMeter
extends Control
## The flooded room's noise meter (owner, 21 Dec 2026: "noise meter as well as
## ... a limited time, but not exactly a timer"): a short row of bars low on
## the left, how near his noise is to waking a mannequin, the last of them the
## colour of a wound (there it wakes); under it a thin line of the cold,
## creeping across as he stands in the water (shivering is heard). Only while
## the hunt is on (Events.noise_meter_changed), fading in and out; it never
## reads a gameplay node.

const BARS := 12
const BAR_WIDTH := 5.0
const GAP := 3.0
const HEIGHT := 22.0
const QUIET := Color(0.78, 0.76, 0.72)
const WAKES := Color(0.62, 0.12, 0.1)
const COLD := Color(0.55, 0.68, 0.8)

var level: float = 0.0
var cold: float = 0.0
var shown: bool = false
var _alpha: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(BARS * (BAR_WIDTH + GAP), HEIGHT + 8.0)
	Events.noise_meter_changed.connect(func(new_level: float, new_cold: float, show: bool) -> void:
		level = clampf(new_level, 0.0, 1.0)
		cold = clampf(new_cold, 0.0, 1.0)
		shown = show)


func _process(delta: float) -> void:
	_alpha = move_toward(_alpha, 1.0 if shown else 0.0, delta * 2.5)
	queue_redraw()


func _draw() -> void:
	if _alpha <= 0.001:
		return
	var lit := int(ceil(level * BARS - 0.001))
	for i in BARS:
		var h := HEIGHT * (0.35 + 0.65 * float(i + 1) / BARS)
		var colour := WAKES if i >= BARS - 2 else QUIET
		colour.a = (0.85 if i < lit else 0.16) * _alpha
		draw_rect(Rect2(i * (BAR_WIDTH + GAP), HEIGHT - h, BAR_WIDTH, h), colour)
	var line := COLD
	line.a = 0.7 * _alpha
	draw_rect(Rect2(0.0, HEIGHT + 4.0, BARS * (BAR_WIDTH + GAP) * cold, 2.0), line)
