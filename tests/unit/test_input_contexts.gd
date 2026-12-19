extends TestCase
## InputContexts: radial deadzone + response curve, and the context stack.

func test_stick_shaping() -> bool:
	var ic = tree.root.get_node("InputContexts")
	assert_eq(ic.shape_stick(Vector2(0.15, 0.0)), Vector2.ZERO, "inside deadzone -> zero")
	assert_near(ic.shape_stick(Vector2(1, 0)).length(), 1.0, 0.001, "full deflection -> 1")
	assert_near(ic.shape_stick(Vector2(0.7071, 0.7071)).length(), 1.0, 0.001, "diagonal is not faster")
	var half: Vector2 = ic.shape_stick(Vector2(0, 0.6))
	assert_near(half.length(), pow(0.5, 1.5), 0.001, "curve: 0.6 raw -> 0.354")
	assert_true(half.y > 0.0 and absf(half.x) < 0.0001, "direction kept")
	return true

func test_context_stack() -> bool:
	var ic = tree.root.get_node("InputContexts")
	assert_eq(ic.current(), ic.Context.ON_FOOT, "starts on foot")
	ic.switch_to(ic.Context.VEHICLE)
	assert_eq(ic.current(), ic.Context.VEHICLE, "switch to vehicle")
	ic.push(ic.Context.MENU)
	assert_eq(ic.current(), ic.Context.MENU, "menu pushed on top")
	ic.pop()
	assert_eq(ic.current(), ic.Context.VEHICLE, "pop returns to vehicle")
	ic.pop()
	assert_eq(ic.current(), ic.Context.VEHICLE, "bottom context is never popped")
	ic.switch_to(ic.Context.ON_FOOT)
	return true
