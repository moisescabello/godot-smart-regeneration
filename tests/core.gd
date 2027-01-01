extends RefCounted

# Shared behavioral cases. The merge callback accepts base, current and proposed.
static func cases() -> Array:
	return [
		[100, 142, 120, 142],
		[100, 100, 120, 120],
		[{"height": 100, "depth": 20}, {"height": 142, "depth": 20},
			{"height": 120, "depth": 38}, {"height": 142, "depth": 38}],
		[Vector3.ONE, Vector3(1, 142, 1), Vector3(2, 120, 38), Vector3(2, 142, 38)],
		[[{"id":"a"}, {"id":"b"}], [{"id":"b"}, {"id":"a"}],
			[{"id":"a"}, {"id":"b"}, {"id":"c"}], [{"id":"b"}, {"id":"c"}, {"id":"a"}]],
		[{"k":true}, {}, {"k":false}, {}],
		[1.0, 1.0000001, 5.0, 5.0],
	]
