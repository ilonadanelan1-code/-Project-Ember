# Leyline balance experiments

These long-running 180-turn campaign experiments are deliberately outside the normal smoke-test directory. The regular runner only discovers `tests/*_smoke_test.gd` at the top level.

- `campaign_balance_after_0_15_*`: coefficient 0.15, original and held-out eight-seed cohorts.
- `campaign_balance_after_0_20_*`: coefficient 0.20, both cohorts.
- `campaign_balance_after_0_25_*`: coefficient 0.25, both cohorts.
- `campaign_balance_validation_seed_smoke_test.gd`: v0.41 baseline for the eight held-out seeds.
- `campaign_balance_v042_diagnostic_smoke_test.gd`: selected working coefficient 0.20 over all 16 seeds, with arcane-source and shortest-land-route diagnostics.

Run the selected 16-seed diagnostic from the project root:

```bash
bash tools/qa/run_leyline_diagnostic.sh
```

Run every coefficient experiment manually:

```bash
for test in tests/experiments/campaign_balance_after_*_smoke_test.gd; do
  godot --headless --path . --script "res://$test"
done
```
