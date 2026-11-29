extends SceneTree

const Layout = preload("res://scripts/hero_ability_layout.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, label: String) -> void:
    if ok:
        print("PASS: " + label)
    else:
        failures += 1
        push_error("TEST FAILED: " + label)

func _check_size(size: Vector2, label: String) -> void:
    var layout: Dictionary = Layout.calculate(size, 1.0)
    var dock: Rect2 = layout.dock_rect
    var resource: Rect2 = layout.resource_rect
    var quick: Rect2 = layout.quick_dock_rect
    var buttons: Array = layout.button_rects
    _check(buttons.size() == 4, label + " has four ability buttons")
    _check(dock.position.x >= 0.0 and dock.position.y >= 0.0 and dock.end.x <= size.x and dock.end.y <= size.y, label + " ability dock remains on screen")
    _check(quick.position.x >= 0.0 and quick.position.y >= 0.0 and quick.end.x <= size.x and quick.end.y <= size.y, label + " lower four-button panel remains on screen")
    _check(not dock.intersects(quick), label + " ability panel does not overlap lower controls")
    _check(dock.encloses(resource) and not resource.intersects(quick), label + " resource meter avoids lower controls")
    for i in range(buttons.size()):
        var button: Rect2 = buttons[i]
        _check(button.size.x >= 48.0 and button.size.y >= 48.0, label + " ability button is at least 48 dp")
        _check(button.position.x >= 0.0 and button.position.y >= 0.0 and button.end.x <= size.x and button.end.y <= size.y, label + " ability button remains on screen")
        _check(not button.intersects(quick) and dock.encloses(button), label + " ability button avoids lower controls and remains inside dock")
        for j in range(i):
            _check(not button.intersects(buttons[j]), label + " ability buttons do not overlap one another")
    if size.x >= size.y:
        _check(int(layout.columns) == 1 and dock.position.x >= size.x * 0.88, label + " uses right-edge vertical column")
    else:
        _check(int(layout.columns) == 2 and dock.end.y < quick.position.y, label + " uses a 2×2 grid above the lower dock")

func _run() -> void:
    _check_size(Vector2(1280.0, 720.0), "16:9")
    _check_size(Vector2(1600.0, 720.0), "20:9")
    _check_size(Vector2(360.0, 800.0), "9:20")
    if failures > 0:
        print("hero ability layout failed: %d" % failures)
    else:
        print("All hero ability layout tests passed.")
    quit(1 if failures > 0 else 0)
