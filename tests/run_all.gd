extends SceneTree

const TestHelpersScript = preload("res://tests/lib/test_helpers.gd")
const SUITES: Array = [
	"res://tests/unit/fishery_suite.gd",
	"res://tests/unit/forest_suite.gd",
	"res://tests/unit/mine_suite.gd",
	"res://tests/unit/trust_suite.gd",
	"res://tests/unit/satisfaction_suite.gd",
	"res://tests/unit/savings_suite.gd",
	"res://tests/unit/debt_suite.gd",
	"res://tests/unit/political_weight_suite.gd",
	"res://tests/unit/composition_suite.gd",
	"res://tests/unit/chapter_suite.gd",
	"res://tests/unit/hotel_suite.gd",
	"res://tests/unit/random_events_suite.gd",
	"res://tests/unit/market_suite.gd",
	"res://tests/unit/saveload_suite.gd",
	"res://tests/unit/asset_catalog_suite.gd",
	"res://tests/unit/background_state_resolver_suite.gd",
	"res://tests/unit/dialogue_suite.gd",
	"res://tests/unit/music_suite.gd",
	"res://tests/integration/season_loop_suite.gd",
	"res://tests/integration/main_loop_suite.gd",
]
const JUNIT_PATH: String = "res://tests/results/junit.xml"


func _initialize() -> void:
	print("=== Galt Valley test runner ===")
	# Root only becomes ready after _initialize; wait one frame so main_loop_suite's
	# instantiated main.tscn gets _ready() and @onready paths on add_child.
	await process_frame
	var results: Array = []
	var total_pass: int = 0
	var total_fail: int = 0
	for path in SUITES:
		var script = load(path)
		if script == null:
			push_error("run_all: could not load " + path)
			total_fail += 1
			continue
		var suite = script.new()
		var helpers = TestHelpersScript.new()
		var r: Dictionary = suite.run(helpers)
		results.append(r)
		total_pass += int(r["passed_count"])
		total_fail += int(r["failed_count"])
		print("[%s] %d passed, %d failed" % [String(r["suite"]), int(r["passed_count"]), int(r["failed_count"])])
	TestHelpersScript.write_junit(results, JUNIT_PATH)
	print("")
	print("=== TOTAL: %d passed, %d failed ===" % [total_pass, total_fail])
	print("JUnit XML: %s" % ProjectSettings.globalize_path(JUNIT_PATH))
	quit(0 if total_fail == 0 else 1)
