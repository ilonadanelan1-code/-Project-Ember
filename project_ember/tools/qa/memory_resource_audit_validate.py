#!/usr/bin/env python3
"""Static regression checks for Project Ember v0.52.16 memory/resource audit."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
PERF = (ROOT / "scripts/perf_overlay.gd").read_text(encoding="utf-8")
REPORT = (ROOT / "scripts/performance_report.gd").read_text(encoding="utf-8")
STRATEGY = (ROOT / "scripts/strategy_map.gd").read_text(encoding="utf-8")
CACHED_LAYER = (ROOT / "scripts/live_world_cached_map_layer.gd").read_text(encoding="utf-8")
LIVE_WORLD = (ROOT / "scripts/live_world.gd").read_text(encoding="utf-8")
WORLD_EVENTS = (ROOT / "scripts/world_event_director.gd").read_text(encoding="utf-8")
TERRAIN = (ROOT / "scripts/hex_terrain_tilemap_renderer.gd").read_text(encoding="utf-8")

checks: list[tuple[str, bool]] = []

def check(name: str, condition: bool) -> None:
    checks.append((name, bool(condition)))

check("checkpoint schedule is fixed at 1, 5 and 10 minutes", "const MEMORY_CHECKPOINT_MINUTES: Array[int] = [1, 5, 10]" in PERF)
check("checkpoint time window is explicit and bounded", "const MEMORY_CHECKPOINT_WINDOW_MSEC := 5000" in PERF)
check("memory sampling uses monotonic wall-clock interval, including time-scale pause", "const SAMPLE_INTERVAL_MSEC := 500" in PERF and "Time.get_ticks_msec()" in PERF and "_elapsed += delta" not in PERF)
check("checkpoint storage is typed and bounded by schedule index", "var _memory_checkpoint_samples: Array[Dictionary] = []" in PERF and "while _memory_checkpoint_index < MEMORY_CHECKPOINT_MINUTES.size()" in PERF)
check("checkpoint stores RAM/GPU/texture/buffer counters", all(f'checkpoint["{key}"]' in PERF for key in ("ram_static_bytes", "video_memory_bytes", "texture_memory_bytes", "buffer_memory_bytes")))
check("checkpoint stores object/resource/node/orphan counts", all(f'checkpoint["{key}"]' in PERF for key in ("object_count", "resource_count", "node_count", "orphan_node_count")))
check("late checkpoints are marked missed, not mislabelled", '"captured": captured_on_time' in PERF and "первый опрос" in PERF)
check("orphan-node baseline is collected and reported", "_orphan_node_count_start = _orphan_node_count_current" in PERF and '"orphan_node_count_start": _orphan_node_count_start' in PERF)
check("overlay displays live resource and node trends", "_format_count_trend(_resource_count_current" in PERF and "_format_count_trend(_node_count_current" in PERF and "_format_count_trend(_orphan_node_count_current" in PERF)
check("performance report serializes all 1/5/10 minute snapshots", "Memory checkpoints (1 / 5 / 10 minutes):" in REPORT and 'checkpoint.get("target_minutes"' in REPORT)
check("performance report includes checkpoint memory and object counts", all(key in REPORT for key in ("ram_static_bytes", "video_memory_bytes", "resource_count", "node_count", "orphan_node_count")))
check("unused city atlas preload is removed", "CITY_MARKER_ATLAS" not in STRATEGY)
check("no runtime source references CITY_MARKER_ATLAS", not any("CITY_MARKER_ATLAS" in p.read_text(encoding="utf-8", errors="ignore") for p in (ROOT / "scripts").glob("*.gd")))
check("Live World cached layer reuses ImageTexture.update", "texture.update(image)" in CACHED_LAYER and "ImageTexture.create_from_image(image)" in CACHED_LAYER)
check("Live World cached layer retains four-space indentation", not re.search(r"^\t", CACHED_LAYER, re.MULTILINE) and re.search(r"^    if ", CACHED_LAYER, re.MULTILINE) is not None)
check("Live World event and battle queues remain bounded", "const MAX_EVENT_LINES := 42" in LIVE_WORLD and "const MAX_PENDING_BATTLE_REPORTS := 24" in LIVE_WORLD)
check("world-event history remains bounded", "const HISTORY_LIMIT := 3" in WORLD_EVENTS and "while recent_ids.size() > HISTORY_LIMIT" in WORLD_EVENTS)
check("terrain LOD cache has explicit clear/erase paths", "_terrain_lod_window_cache.clear()" in TERRAIN and "_terrain_lod_window_cache.erase(requested_lod_step)" in TERRAIN)
check("campaign and Live World SAVE_VERSION stay at 1", "SAVE_VERSION = 1" in (ROOT / "VERSION.txt").read_text(encoding="utf-8"))

passed = sum(ok for _, ok in checks)
for name, ok in checks:
    print(f"{'PASS' if ok else 'FAIL'}: {name}")
print(f"RESULT: {passed}/{len(checks)}")
sys.exit(0 if passed == len(checks) else 1)
