# Project Ember — latest build handoff

This file is the canonical handoff pointer for the latest user-supplied build. Check this file before relying on older GitHub Releases or earlier chat context.

## Latest build

- Archive filename: `Project-Ember-v0.41-rc1-Godot.zip`
- Version: `v0.41-rc1`
- File size: `36,091,354 bytes`
- SHA-256: `e354c21ab2bc736ef43d6394ad26b97ac888b76614c9bdc5ac8899e83abefddf`
- Archive integrity: ZIP test passed; 1,724 entries; `project.godot` is at the archive root.
- Engine: Godot 4.7.2-stable
- Renderer: GL Compatibility
- Target: Android landscape
- Save format: `SAVE_VERSION = 1`

## Source and verification recorded inside the archive

- Source branch at build time: `qa/campaign-balance-simulation`
- Source commit: `f68201d64811dd7906d30477bd19a6a444692832`
- Documentation follow-up: `af4866a8c7197656a591c35aab48b9c597afc1cf`
- CI run: [46218234765](https://github.com/ilonadanelan1-code/-Project-Ember/actions/runs/46218234765)
- CI results recorded in `BUILD_INFO.txt`: static QA 302/302, campaign balance 235/235, leyline placement 97/97, smoke tests 50/50, visual asset validation 145/145.
- User reported the build working in Godot.

## Repository status

The candidate's implementation has since been merged into `main` through PRs #14, #17, #19 and #21. At the time this handoff was written, the main branch head was `8ad0b37aad3560a2cf37fa7e1458f2110c6f0136`.

The archive's embedded `BUILD_INFO.txt` describes it as an unmerged test candidate because that text reflects its build-time status. Do not treat that historical status as the current PR merge state.

## Important publication limitation

This handoff file is committed to the repository so a future chat can discover the exact build identity and verify a re-upload by SHA-256. The 36 MB ZIP itself has **not** been uploaded as a GitHub Release asset: the available GitHub connection can commit text files but does not expose binary release-asset upload or release-creation actions. Do not claim that the archive is downloadable from GitHub until an actual release asset with this exact filename and SHA-256 appears.

The previous public release `v0.39.2` is older and is not this build.
