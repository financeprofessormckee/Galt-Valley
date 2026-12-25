extends SceneTree

const TestHelpersScript = preload("res://tests/lib/test_helpers.gd")
const ChapterSuiteScript = preload("res://tests/unit/chapter_suite.gd")


func _initialize() -> void:
	print("=== ChapterModel harness (Ch0 + Ch1) ===")
	var suite = ChapterSuiteScript.new()
	var helpers = TestHelpersScript.new()
	var r: Dictionary = suite.run(helpers)
	print("=== Result: %d passed, %d failed ===" % [int(r["passed_count"]), int(r["failed_count"])])
	quit(0 if int(r["failed_count"]) == 0 else 1)
