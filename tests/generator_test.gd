extends TestSuite

const UNIT := preload("res://props/generator/generator_set.tscn")


func _ready() -> void:
	var gen := UNIT.instantiate() as GeneratorSet
	add_child(gen)
	await gen._on_switch(null)
	check(not gen.running and gen._switch.enabled and is_zero_approx(gen.get_node("Starter").rotation.z),
		"dry crank returns the starter to stop and permits a retry")
	gen._on_valve(null)
	await gen._on_switch(null)
	await get_tree().create_timer(1.1).timeout
	check(gen.running and gen._lamp.visible and gen.get_node("FuelWheel").rotation.x > 2.0,
		"open fuel wheel lets the generator start and power its lamp")
	check(gen.get_node("Volts").rotation.z < -2.0 and gen.get_node("Frequency").rotation.z < -1.8,
		"both meter needles rise when running")
	gen.queue_free()
	await frames(2)
	var restored := UNIT.instantiate() as GeneratorSet
	add_child(restored)
	check(restored.running and restored.fuel_open and restored._lamp.visible
		and not restored._switch.enabled and not restored._valve.enabled
		and restored.get_node("Starter").rotation.z < -1.0 and restored.get_node("FuelWheel").rotation.x > 2.0,
		"reloading with generator power restores both controls in their running positions")
	await get_tree().create_timer(1.1).timeout
	check(restored.get_node("Volts").rotation.z < -2.0 and restored.get_node("Frequency").rotation.z < -1.8,
		"meters settle at operating readings after reload")
	restored.queue_free()
	await frames(6)
	finish()
