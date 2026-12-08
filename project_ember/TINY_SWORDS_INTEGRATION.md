# Tiny Swords combat sprites

The animated pixel-art unit renderer is **required in every playable release**. It is not an optional graphics mode.

The public source repository does not track the runtime atlas or manifest because the supplied Tiny Swords artwork must not be redistributed as a standalone asset pack. The playable game ZIP integrates the generated atlas inside the complete Project Ember project.

## Restore the local runtime atlas

1. Use the owner-provided Tiny Swords (Free Pack) ZIP.
2. Run from the project folder:

   python3 tools/assets/build_tiny_swords_atlas.py "/path/to/Tiny Swords (Free Pack).zip"

3. The builder writes assets/combat/tiny_swords/combat_units_atlas.png and assets/combat/tiny_swords/atlas_manifest.json.
4. Open the project in Godot 4.7.2 and let the editor import the PNG.
5. Before sharing or installing a playable archive, run bash tools/assets/package_playable_release.sh.

The packager refuses to build a playable ZIP if either file is absent, the atlas dimensions are wrong, or the active unit runtime reintroduces the procedural 3D fallback.

## Runtime behavior

Infantry, archers and spearmen use the blue/red Tiny Swords SpriteFrames. Player and enemy commanders prefer the dedicated six-state 96x96 strips in `assets/combat/commanders/` (idle, run, strike, super_attack, guard and magic_cast) when available. If those optional strips are not supplied, commanders use the same-faction Tiny Swords warrior frames, enlarged slightly, and map abilities to the available guard/attack animations. Mounted cavalry keeps its separate blue/red pixel animation sheets in `assets/combat/cavalry/`. The battlefield floor keeps the established pixel-isometric ground atlas.

All unit sprites use nearest-neighbour filtering, full-camera billboarding, unshaded rendering and ordinary alpha blending. The full-camera billboard and non-discard alpha path are required for Android Compatibility rendering. A source-only checkout without the licensed atlas logs a clear warning and does not replace pixel-art soldiers with low-poly models. Such a checkout is not a playable release. The commander fallback does not affect infantry, archers, spearmen or cavalry.

## Attribution and redistribution

Tiny Swords (Free Pack) — Artist: Pixel Frog.
Source: https://pixelfrog-assets.itch.io/tiny-swords

The supplied free pack permits use and modification in games; attribution is appreciated. The original source ZIP and extracted source sheets are not included in the public source repository or redistributed separately. The generated atlas is bundled only as part of the complete Project Ember playable game archive.

## Existing animation behavior

- Twelve animation strips per faction, including Lancer_Right_Defence.
- Melee contact and bow-release timing coordinated by the combat controller.
- Unit sprites flip to face their selected enemy; recovery uses guard/defence loops.
- Cavalry keeps separate blue/red mounted pixel sprites for idle, run, attack and charge.


## Commander sprite integration (v0.44-rc1 test build)

The commander sprite strips are optional owner-provided art. Their files are intentionally ignored by the public source repository and are included only in complete playable game archives. `scripts/commander_sprite_library.gd` builds six `SpriteFrames` animations for each team when the strips are present. `scripts/battle_unit.gd` prefers the blue or red set for `UnitRole.COMMANDER`; if those strips are absent it renders that commander with its same-faction Tiny Swords warrior frames. Hero abilities map `hero_rally` and `hero_heal` to `magic_cast` when dedicated strips exist, otherwise to `guard`; `hero_breakthrough` and `hero_fear` use `super_attack` when dedicated strips exist, otherwise `attack_b`. If the required Tiny Swords atlas itself is absent, the whole source-only project stays mesh-free and is not considered playable.
