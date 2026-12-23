@abstract
extends RefCounted
## One instance per worker. The page order and indices are independent of
## presentation mode. A damaged page returns null and still occupies its slot.

var pages := PackedStringArray()

## Empty string on success, otherwise a message suitable for the library.
@abstract func open(path: String) -> String

@abstract func read(index: int) -> Image

@abstract func close() -> void
