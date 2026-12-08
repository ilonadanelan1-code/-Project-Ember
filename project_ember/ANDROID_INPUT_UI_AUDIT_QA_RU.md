# QA — Project Ember v0.52.17

## Статические проверки

| Проверка | Результат |
|---|---:|
| Android input/lifecycle contracts | 57/57 |
| GDScript cleanup contracts | 32/32 |
| Simulation audit contracts | 19/19 |
| Live World notifications | 40/40 |
| Visual assets | 145/145 |
| Main project static QA | 491/492 |
| Siege static QA | 60/61 |
| Python QA scripts compileall | PASS |
| SAVE_VERSION campaign / Live World | 1 / 1 |
| `live_world_cached_map_layer.gd` byte-identical to base | PASS |
| Tab indentation in all modified GDScript files | PASS |
| Four-space indentation in cached map layer | PASS |

Оставшиеся два общих сбоя совпадают с v0.52.16 baseline: Stage 1a smoke contract (garrison/upkeep/player city capture) и existing deterministic final-assault-with-wall-modifier contract. Этот аудит не меняет их код.

## Не выполнено в этой среде

- Godot 4.7.2 parser / editor import / scene instantiation.
- Godot 4.8 parser/import.
- TouchGestureRouter smoke test внутри движка.
- Android API-level/system Back/notification shade/call interruption.
- Physical dp size and notch/safe-inset validation.
- 180° sensor landscape rotation and different landscape aspect ratios.

Причина: в среде нет исполняемого Godot и физического Android-устройства. Статические проверки не подменяют runtime acceptance.
