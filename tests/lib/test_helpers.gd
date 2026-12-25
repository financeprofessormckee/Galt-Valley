class_name TestHelpers
extends RefCounted

const FLOAT_TOL: float = 1e-4

var _cases: Array = []
var _suite_name: String = ""


func begin(suite_name: String) -> void:
	_suite_name = suite_name
	_cases.clear()


func end() -> Dictionary:
	var passed: int = 0
	var failed: int = 0
	for c in _cases:
		if bool(c["passed"]):
			passed += 1
		else:
			failed += 1
	return {"suite": _suite_name, "cases": _cases, "passed_count": passed, "failed_count": failed}


func _record(label: String, passed: bool, message: String = "") -> void:
	_cases.append({"name": label, "passed": passed, "message": message})
	if passed:
		print("  PASS  [", _suite_name, "] ", label)
	else:
		print("  FAIL  [", _suite_name, "] ", label, "  ", message)


func assert_eq(label: String, expected, actual) -> void:
	if typeof(expected) == TYPE_FLOAT and typeof(actual) == TYPE_FLOAT:
		if absf(float(expected) - float(actual)) < FLOAT_TOL:
			_record(label, true)
			return
	if expected == actual:
		_record(label, true)
	else:
		_record(label, false, "expected=%s actual=%s" % [str(expected), str(actual)])


func assert_close(label: String, expected: float, actual: float, tol: float = FLOAT_TOL) -> void:
	if absf(expected - actual) <= tol:
		_record(label, true)
	else:
		_record(label, false, "expected=%f actual=%f tol=%f" % [expected, actual, tol])


func assert_true(label: String, cond: bool) -> void:
	if cond:
		_record(label, true)
	else:
		_record(label, false, "expected true")


func assert_false(label: String, cond: bool) -> void:
	if not cond:
		_record(label, true)
	else:
		_record(label, false, "expected false")


func assert_in_range(label: String, x: float, lo: float, hi: float) -> void:
	if x >= lo and x <= hi:
		_record(label, true)
	else:
		_record(label, false, "x=%f not in [%f, %f]" % [x, lo, hi])


func assert_has(label: String, d: Dictionary, key: String) -> void:
	if d.has(key):
		_record(label, true)
	else:
		_record(label, false, "missing key: %s" % key)


func assert_gt(label: String, a: float, b: float) -> void:
	if a > b:
		_record(label, true)
	else:
		_record(label, false, "expected %f > %f" % [a, b])


func assert_lt(label: String, a: float, b: float) -> void:
	if a < b:
		_record(label, true)
	else:
		_record(label, false, "expected %f < %f" % [a, b])


static func write_junit(suites: Array, path: String) -> void:
	var abs_path: String = ProjectSettings.globalize_path(path)
	var dir_path: String = abs_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("test_helpers: could not write JUnit XML to " + path)
		return
	f.store_line('<?xml version="1.0" encoding="UTF-8"?>')
	var total_p: int = 0
	var total_f: int = 0
	for s in suites:
		total_p += int(s["passed_count"])
		total_f += int(s["failed_count"])
	f.store_line('<testsuites tests="%d" failures="%d">' % [total_p + total_f, total_f])
	for s in suites:
		var n: int = int(s["passed_count"]) + int(s["failed_count"])
		f.store_line('  <testsuite name="%s" tests="%d" failures="%d">' % [_xml_esc(String(s["suite"])), n, int(s["failed_count"])])
		for c in s["cases"]:
			var esc_name: String = _xml_esc(String(c["name"]))
			if bool(c["passed"]):
				f.store_line('    <testcase name="%s"/>' % esc_name)
			else:
				var esc_msg: String = _xml_esc(String(c["message"]))
				f.store_line('    <testcase name="%s"><failure message="%s"/></testcase>' % [esc_name, esc_msg])
		f.store_line('  </testsuite>')
	f.store_line('</testsuites>')
	f.close()


static func _xml_esc(s: String) -> String:
	return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;").replace("'", "&apos;")
