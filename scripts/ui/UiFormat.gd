class_name UiFormat
extends RefCounted

static func fmt_delta(v: float) -> String:
	return ("+" if v > 0.0 else "") + str(snapped(v, 0.1))

static func fmt_share_dollars(share: float, surplus: float, known: bool) -> String:
	if not known:
		return "$—"
	return "$%.2f" % (share * surplus)

static func pct(v) -> String:
	return str(snapped(float(v) * 100.0, 0.1)) + "%"

static func pct_signed(v) -> String:
	var f: float = float(v) * 100.0
	return ("+" if f >= 0.0 else "") + str(snapped(f, 0.1)) + "%"

static func fmt_breakdown(b: Dictionary) -> String:
	if b.is_empty():
		return ""
	var rows: Array = [
		"Committee Decision Breakdown:",
		"  Base intensity:               " + pct(b.get("base", 0.0)),
		"  + Extraction bias:            " + pct_signed(b.get("extraction_bias", 0.0)),
		"  − Resource stress restraint:  " + pct_signed(-float(b.get("stress_restraint", 0.0))),
		"  + Income pressure response:   " + pct_signed(b.get("income_response", 0.0)),
		"  + Worker pressure response:   " + pct_signed(b.get("worker_response", 0.0)),
		"  − Trust restraint:            " + pct_signed(-float(b.get("trust_restraint", 0.0))),
		"  Final (clamped):              " + pct(b.get("final", 0.0)),
	]
	return "\n".join(rows)
