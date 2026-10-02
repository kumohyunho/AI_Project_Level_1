extends RefCounted

const FEATURES: Array[String] = ["fog", "stress", "stage"]
const LABELS: Dictionary = {"fog": "시야 제한", "stress": "스트레스", "stage": "연속 스테이지"}

static func normalize(mode: String) -> String:
	var selected: PackedStringArray = []
	var tokens: PackedStringArray = mode.split("+")
	for feature in FEATURES:
		if feature in tokens:
			selected.append(feature)
	return "normal" if selected.is_empty() else "+".join(selected)

static func has_feature(mode: String, feature: String) -> bool:
	return feature in normalize(mode).split("+")

static func display_name(mode: String) -> String:
	var labels: PackedStringArray = []
	for feature in FEATURES:
		if has_feature(mode, feature):
			labels.append(LABELS[feature])
	return "일반 모드" if labels.is_empty() else " + ".join(labels)
