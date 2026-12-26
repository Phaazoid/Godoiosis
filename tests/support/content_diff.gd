# Two values compared by CONTENT, for a suite whose copies never share an object: a capture copies its
# items, a run save copies the lot. Walks arrays, dictionaries and a resource's own script fields.
# PRELOADED, like squad_fixtures:
#   const DIFF := preload("res://tests/support/content_diff.gd")
extends Object

# "" when the two hold the same content, else the path to the first difference.
static func between(a: Variant, b: Variant, at: String) -> String:
	if typeof(a) != typeof(b):
		return "%s: %s became %s" % [at, a, b]
	if a is Array:
		if a.size() != b.size():
			return "%s: %d entries became %d" % [at, a.size(), b.size()]
		for i in a.size():
			var inner := between(a[i], b[i], "%s[%d]" % [at, i])
			if inner != "":
				return inner
		return ""
	if a is Dictionary:
		if a.size() != b.size():
			return "%s: %s became %s" % [at, a, b]
		for key: Variant in a:
			if not b.has(key):
				return "%s lost %s" % [at, key]
			var inner := between(a[key], b[key], "%s{%s}" % [at, key])
			if inner != "":
				return inner
		return ""
	if a is Resource and b is Resource and a != b:
		if a.get_script() != b.get_script():
			return "%s changed class" % at
		for property: Dictionary in a.get_property_list():
			if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var name: String = property["name"]
				var inner := between(a.get(name), b.get(name), "%s.%s" % [at, name])
				if inner != "":
					return inner
		return ""
	return "" if a == b else "%s: %s became %s" % [at, a, b]
