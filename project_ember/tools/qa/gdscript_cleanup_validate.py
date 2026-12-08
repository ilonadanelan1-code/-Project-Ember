#!/usr/bin/env python3
"""Static source checks for the v0.52.15 GDScript cleanup candidate."""
from __future__ import annotations

import hashlib
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[2]
BASE = ROOT.parent / "base"
checks = 0
failures: list[str] = []


def check(condition: bool, message: str) -> None:
    global checks
    checks += 1
    print(("PASS" if condition else "FAIL") + "  " + message)
    if not condition:
        failures.append(message)


def function_signatures(source: str) -> list[tuple[str, tuple[tuple[str, str], ...], str]]:
    lines = source.splitlines()
    result: list[tuple[str, tuple[tuple[str, str], ...], str]] = []
    index = 0
    while index < len(lines):
        match = re.match(r"^\s*(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(", lines[index])
        if not match:
            index += 1
            continue
        name = match.group(1)
        header = lines[index]
        start = header.index("(")
        depth = 0
        quote = ""
        escaped = False
        close_offset: tuple[int, int] | None = None
        row = index
        col = start
        while row < len(lines):
            current_line = lines[row]
            while col < len(current_line):
                char = current_line[col]
                if quote:
                    if escaped:
                        escaped = False
                    elif char == "\\":
                        escaped = True
                    elif char == quote:
                        quote = ""
                elif char in ("'", '"'):
                    quote = char
                elif char == "(":
                    depth += 1
                elif char == ")":
                    depth -= 1
                    if depth == 0:
                        close_offset = (row, col)
                        break
                col += 1
            if close_offset is not None:
                break
            row += 1
            col = 0
        if close_offset is None:
            index += 1
            continue
        close_row, close_col = close_offset
        if close_row == index:
            raw_args = lines[index][start + 1:close_col]
        else:
            argument_lines = [lines[index][start + 1:]] + lines[index + 1:close_row] + [lines[close_row][:close_col]]
            raw_args = "\n".join(argument_lines)
        suffix = lines[close_row][close_col + 1:].strip()
        return_match = re.match(r"(?:->\s*([^:]+))?:", suffix)
        return_type = return_match.group(1).strip() if return_match and return_match.group(1) else ""

        args: list[str] = []
        current = ""
        paren_depth = bracket_depth = brace_depth = 0
        quote = ""
        escaped = False
        for char in raw_args:
            if quote:
                current += char
                if escaped:
                    escaped = False
                elif char == "\\":
                    escaped = True
                elif char == quote:
                    quote = ""
                continue
            if char in ("'", '"'):
                quote = char
                current += char
            elif char == "(":
                paren_depth += 1
                current += char
            elif char == ")":
                paren_depth -= 1
                current += char
            elif char == "[":
                bracket_depth += 1
                current += char
            elif char == "]":
                bracket_depth -= 1
                current += char
            elif char == "{":
                brace_depth += 1
                current += char
            elif char == "}":
                brace_depth -= 1
                current += char
            elif char == "," and paren_depth == 0 and bracket_depth == 0 and brace_depth == 0:
                if current.strip():
                    args.append(current.strip())
                current = ""
            else:
                current += char
        if current.strip():
            args.append(current.strip())

        normalized: list[tuple[str, str]] = []
        for arg in args:
            arg = " ".join(arg.split())
            typed = re.match(r"[A-Za-z_]\w*\s*:\s*(.+)$", arg)
            if typed:
                value = typed.group(1)
                if "=" in value:
                    type_name, default = value.split("=", 1)
                    normalized.append((type_name.strip(), default.strip()))
                else:
                    normalized.append((value.strip(), ""))
            else:
                default = arg.split("=", 1)[1].strip() if "=" in arg else ""
                normalized.append(("<inferred>", default))
        result.append((name, tuple(normalized), return_type))
        index = close_row + 1
    return result


# Required project files and save compatibility.
live_world = (ROOT / "scripts/live_world.gd").read_text(encoding="utf-8")
campaign = (ROOT / "scripts/campaign_state.gd").read_text(encoding="utf-8")
strategy = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
simulator = (ROOT / "scripts/live_world_simulator.gd").read_text(encoding="utf-8")
router = (ROOT / "scripts/touch_gesture_router.gd").read_text(encoding="utf-8")
toast = (ROOT / "scripts/toast_manager.gd").read_text(encoding="utf-8")
check('const SAVE_VERSION := LiveWorldSimulatorScript.SAVE_VERSION' in live_world and 'const SAVE_VERSION := 1' in (ROOT / 'scripts/live_world_simulator.gd').read_text(encoding='utf-8'), "Live World SAVE_VERSION remains 1")
check('const SAVE_VERSION := 1' in campaign, "Campaign SAVE_VERSION remains 1")

# Warning fixes and compatibility parameters.
check(not re.search(r"\bvar\s+seed\b|\bseed\s*:\s*int\b", "\n".join(p.read_text(encoding="utf-8") for p in ROOT.rglob("*.gd"))),
      "no local or parameter named seed shadows the global seed() function")
check("var scale :=" not in strategy and "var scale :=" not in (ROOT / "scripts/combat_test.gd").read_text(encoding="utf-8"),
      "Node2D/Node3D scale property is not shadowed by local drawing/camera variables")
check("var visible :=" not in toast, "CanvasItem visible property is not shadowed in ToastManager")
check(not re.search(r"^\s+var city_cell\b", campaign, re.MULTILINE),
      "CampaignState city_cell member is not shadowed by a local variable")
for file_name, markers in {
    # Preserve public parameter names and explicitly suppress the intentional
    # unused-parameter warning with the supported GDScript annotation.
    "scripts/campaign_state.gd": ["@warning_ignore(\"unused_parameter\")\nfunc prepare_new_campaign("],
    "scripts/hex_map_batch_renderer.gd": ["@warning_ignore(\"unused_parameter\")\nstatic func surface_variant_for_cell("],
    "scripts/kingdom_ai.gd": ["@warning_ignore(\"unused_parameter\")\nstatic func _should_recall_siege_for_rear_threat("],
    "scripts/live_world.gd": [],
    "scripts/live_world_hero_progression_catalog.gd": [],
    "scripts/strategy_map.gd": ["@warning_ignore(\"unused_parameter\")\nfunc _draw_neutral_location_marker("],
    "scripts/ui_theme.gd": ["static func _panel_style(background: Color, _scale: float)"],
}.items():
    text = (ROOT / file_name).read_text(encoding="utf-8")
    for marker in markers:
        check(marker in text, f"unused compatibility parameter is explicitly handled: {file_name} ({marker})")
all_gdscript = "\n".join(path.read_text(encoding="utf-8") for path in ROOT.rglob("*.gd"))
check(not re.search(r"^\s*_\s*=", all_gdscript, re.MULTILINE),
      "no invalid standalone underscore assignment remains in GDScript")

# Static typing in the hottest paths.
check("func _process(delta: float) -> void:" in live_world and "var interval: float =" in live_world,
      "LiveWorld _process has typed signature and interval")
check("func _draw() -> void:" in strategy and "var draw_started_usec: int =" in strategy
      and "var campaign_defense_marker_budget: Dictionary =" in strategy,
      "StrategyMap _draw has typed signature and hot-path locals")
check("func _process(_delta: float) -> void:" in strategy and "var needs_process: bool =" in strategy,
      "StrategyMap _process has typed state flags")
check("static func advance_turn(campaign: Node, observer_kingdom: Dictionary) -> Dictionary:" in simulator
      and "var combined: Array[Dictionary] =" in simulator
      and "var previous_sieges: Dictionary =" in simulator,
      "Live World simulation entry point and fixed-shape locals are typed")
check("static func process_turns(" in (ROOT / "scripts/kingdom_ai.gd").read_text(encoding="utf-8")
      and "kingdoms: Array[Dictionary]" in (ROOT / "scripts/kingdom_ai.gd").read_text(encoding="utf-8")
      and "var ai_income_multiplier: float =" in (ROOT / "scripts/kingdom_ai.gd").read_text(encoding="utf-8"),
      "Kingdom AI hot loop has typed inputs and numeric multipliers")
check("func _input(event: InputEvent) -> void:" in router and "func _process(_delta: float) -> void:" in router
      and "var elapsed: int =" in router,
      "Touch input and gesture timing use explicit event and elapsed types")

# Typed signal API, duplicate guards and direct typed notification calls.
check("var _toast_manager: ToastManager" in live_world
      and "_toast_manager.notify_event(notification)" in live_world
      and "_toast_manager.configure_notifications(_notification_settings)" in live_world
      and "_toast_manager.show_toast(message" in live_world,
      "ToastManager uses a concrete type and direct typed method calls")
check("gesture_router.tap.is_connected(tap_callback)" in live_world
      and "gesture_router.long_press.is_connected(long_press_callback)" in live_world
      and "gesture_router.long_press.connect(long_press_callback)" in live_world,
      "Live World signal connections use Signal.connect with duplicate guards")
check("_toast_manager.notification_activated.is_connected(notification_callback)" in live_world
      and "_toast_manager.notification_settings_changed.is_connected(settings_callback)" in live_world,
      "ToastManager outward signals are guarded against duplicate connections")
strategy_map_source = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
check(all(token in strategy_map_source for token in [
    "_gesture_router.double_tap.is_connected(double_tap_callback)",
    "_gesture_router.drag.is_connected(drag_callback)",
    "_gesture_router.pinch.is_connected(pinch_callback)",
    "_gesture_router.two_finger_pan.is_connected(pan_callback)",
]), "all map gesture signal connections are guarded against duplicates")
safe_area = (ROOT / "scripts/safe_area_container.gd").read_text(encoding="utf-8")
ui_metrics = (ROOT / "scripts/ui_metrics.gd").read_text(encoding="utf-8")
check("as UiMetricsService" in safe_area and "return metrics.dp(value)" in safe_area
      and "var settings_changed: Signal = Signal(settings, &\"settings_changed\")" in ui_metrics,
      "safe-area and UI metrics access known services/signals through explicit types")
check(not re.search(r"\.connect\(\s*['\"]", "\n".join(p.read_text(encoding="utf-8") for p in (ROOT / "scripts").glob("*.gd"))),
      "no deprecated string-based signal connection calls remain in scripts")

# Await continuations must re-check the parent node before touching state.
await_files = ["scripts/live_world.gd", "scripts/strategy_map.gd", "scripts/hex_terrain_tilemap_renderer.gd"]
await_total = 0
await_guarded = 0
for rel in await_files:
    lines = (ROOT / rel).read_text(encoding="utf-8").splitlines()
    for index, line in enumerate(lines):
        if "await " not in line:
            continue
        await_total += 1
        # Awaited calls can span several lines. Find the end of the call before
        # checking the immediate continuation, otherwise a guard directly after
        # the closing parenthesis is incorrectly missed.
        await_pos = line.find("await ") + len("await ")
        continuation_end = index
        open_pos = line.find("(", await_pos)
        if open_pos >= 0:
            depth = 1
            quote = ""
            escaped = False
            for row in range(index, len(lines)):
                start_col = open_pos + 1 if row == index else 0
                for col in range(start_col, len(lines[row])):
                    char = lines[row][col]
                    if quote:
                        if escaped:
                            escaped = False
                        elif char == "\\":
                            escaped = True
                        elif char == quote:
                            quote = ""
                        continue
                    if char in ("\"", "'"):
                        quote = char
                    elif char == "(":
                        depth += 1
                    elif char == ")":
                        depth -= 1
                        if depth == 0:
                            continuation_end = row
                            break
                if depth == 0:
                    break
        following = "\n".join(lines[continuation_end + 1:continuation_end + 5])
        if "is_instance_valid(self)" in following or "_is_terrain_apply_valid(" in following:
            await_guarded += 1
check(await_total > 0 and await_total == await_guarded,
      f"all {await_total} await continuations revalidate self before resuming node work")

# No accidental use of obsolete APIs.
all_scripts = "\n".join(p.read_text(encoding="utf-8") for p in (ROOT / "scripts").glob("*.gd"))
check("yield(" not in all_scripts and "OS.get_ticks" not in all_scripts and not re.search(r"\bPool(?:Vector|Int|Real)Array\b", all_scripts),
      "no yield, OS.get_ticks or pre-Godot-4 Pool*Array APIs remain")

# GDScript indentation: tabs in all files except the explicitly four-space cached layer.
indent_failures: list[str] = []
for path in ROOT.rglob("*.gd"):
    rel = path.relative_to(ROOT).as_posix()
    in_multiline_string = False
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        quote_count = line.count('"""')
        if in_multiline_string:
            if quote_count % 2:
                in_multiline_string = False
            continue
        if line.strip() and not line.startswith("#"):
            prefix = line[:len(line) - len(line.lstrip(" \t"))]
            if rel == "scripts/live_world_cached_map_layer.gd":
                if "\t" in prefix or (prefix and len(prefix) % 4 != 0):
                    indent_failures.append(f"{rel}:{number}")
            elif " " in prefix:
                indent_failures.append(f"{rel}:{number}")
        if quote_count % 2:
            in_multiline_string = True
check(not indent_failures, "GDScript indentation is tabs except the required four-space cached map layer")

# Preserve every existing signature. New private helpers are allowed; new public
# methods are rejected here because this project exposes a stable script API.
if BASE.is_dir():
    changed_gd = [p for p in ROOT.rglob("*.gd") if (BASE / p.relative_to(ROOT)).exists()]
    signature_changes: list[str] = []
    added_public_functions: list[str] = []
    for current in changed_gd:
        original = BASE / current.relative_to(ROOT)
        old = function_signatures(original.read_text(encoding="utf-8"))
        new = function_signatures(current.read_text(encoding="utf-8"))
        remaining_new = list(new)
        for signature in old:
            if signature in remaining_new:
                remaining_new.remove(signature)
            else:
                signature_changes.append(current.relative_to(ROOT).as_posix())
                break
        for signature in remaining_new:
            if not signature[0].startswith("_"):
                added_public_functions.append(current.relative_to(ROOT).as_posix() + ":" + signature[0])
    check(
        not signature_changes and not added_public_functions,
        "all existing GDScript signatures are preserved; new helper functions are private",
    )

# Cached renderer file must remain byte-identical to the source baseline.
cached = ROOT / "scripts/live_world_cached_map_layer.gd"
base_cached = BASE / "scripts/live_world_cached_map_layer.gd"
if base_cached.exists():
    check(hashlib.sha256(cached.read_bytes()).digest() == hashlib.sha256(base_cached.read_bytes()).digest(),
          "live_world_cached_map_layer.gd remains byte-identical to baseline")

print(f"\nGDScript cleanup validation: {checks - len(failures)}/{checks} checks passed")
if failures:
    print("Failures:")
    for failure in failures:
        print(" - " + failure)
sys.exit(1 if failures else 0)
