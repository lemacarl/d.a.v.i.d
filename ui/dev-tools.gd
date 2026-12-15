class_name DevTools
extends RefCounted
## Testing aids that exist only in debug builds (editor runs and `--export-debug` APKs), never in
## a release export. While enabled, every chapter that has data is open on the chapter select and
## a "Jump to a stage" button there opens the stage picker. The test runner turns it off so the
## tests see the game exactly as players do.

static var enabled: bool = OS.is_debug_build()
