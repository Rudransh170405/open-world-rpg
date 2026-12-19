class_name TestCase
extends RefCounted
## Base class for test files. Every method named `test_*` runs once.
## A test method may `await`; use `tree` for frames and adding nodes.

var tree: SceneTree
var failures: Array[String] = []
var checks := 0

func assert_true(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)

func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s: expected %s, got %s" % [label, expected, actual])

func assert_near(actual: float, expected: float, tolerance: float, label: String) -> void:
	checks += 1
	if absf(actual - expected) > tolerance:
		failures.append("%s: expected %.3f ± %.3f, got %.3f" % [label, expected, tolerance, actual])
