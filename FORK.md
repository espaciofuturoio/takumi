# espaciofuturo fork of takumi

This is `espaciofuturoio/takumi`, our own build of [kane50613/takumi](https://github.com/kane50613/takumi).
We carry features we need now (CSS 3D transforms first) and follow upstream every day. We do not
wait on the maintainer: upstreaming a patch is optional and comes later. Nothing is posted on
`kane50613/takumi` from here. The model is the same as our Electric Agents fork
(`espaciofuturoio/electric`): upstream code plus a short, named list of patches, released as
tarballs that install by URL.

## Branches and tags

| Ref                              | What it is                                                | Who moves it                    |
| -------------------------------- | --------------------------------------------------------- | ------------------------------- |
| `master`                         | Exact mirror of upstream `master`. Never commit here.     | EF Sync (fast-forward only)     |
| `espaciofuturo` (default branch) | `master` + our patches, rebased. Our workflows live here. | EF Sync (rebase), people via PR |
| `v<upstream version>-ef.<n>`     | A tested release of `espaciofuturo`, e.g. `v2.14.0-ef.1`  | EF Release                      |

`<upstream version>` is `takumi-js/package.json`'s version on the commit released. Upstream
`master` runs ahead of its npm release, so `2.14.0-ef.1` means "upstream master after 2.14.0 plus
our patches", not "npm 2.14.0 plus our patches". `<n>` counts up per upstream version.

Upstream's own workflows (`ci.yml`, `mirror.yml`, `tegami-pr.yml`) are disabled on this fork in the
Actions settings; they would try to publish to npm and mirror to Codeberg.

## Patches

`git log --oneline master..espaciofuturo` is the source of truth. Today, on upstream `master`
`8a55f0b6` (2026-11-14, `takumi-js` 2.20.0):

1. **3D transforms** (`takumi-core`, `takumi-raster`).
   - `perspective()`, `rotateX/Y/Z()`, `rotate3d()`, `translateZ()` and `matrix3d()` in `transform`.
   - The `perspective` and `perspective-origin` properties (applied to the children, as CSS does)
     and `backface-visibility: hidden`.
   - How: the local transform composes as a 4x4 and flattens to the `z = 0` plane. When the
     result is affine (e.g. `rotateX` without perspective) upstream's 2D path paints it. When it
     is projective, the box gets a **projection stage** in upstream's effect tree
     (`EffectKind::Projection`), its outermost effect: the box and its descendants paint flat into
     that layer, bounded to the flat box plus the projected box, and closing the layer resamples
     it bilinearly through the device homography. The box's clip-path, masks, filters and
     opacity apply to the flat paint (they nest inside the stage); its ancestors' clips apply after
     the projection.
   - Keyframe animations use the same path. `rotateX/Y/Z`, `translateZ`, `perspective()` and
     same-axis `rotate3d` interpolate; `matrix3d` interpolates discretely.
   - Fixtures: `style_transform_perspective`, `style_perspective_cube`, `style_transform_3d_card`,
     `style_transform_3d_effects` (clip-path, opacity and filter inside the stage, an ancestor's
     rounded overflow clip after it), `animation_keyframe_rotate_y`. Headless Chrome on the same
     HTML differs on 0.084 %, 0.022 %, 0.005 % and 0 % of pixels (12 % fuzz), and on at most
     0.029 % of any `rotate_y` frame; the residue is text antialiasing.
   - Bench `cargo bench -p takumi --bench transform_3d` (M2 Max, 1080x1920, one 600x400 card):
     tilted card 2.48 ms (2.44 ms before the re-home); a flat `rotate(4deg)` card takes 4.24 ms.
2. **Fork infrastructure**: this file, `scripts/ef-*`, `.github/workflows/ef-*.yml`.

### Patch surface (keep it small)

Upstream lands ~27 commits a day and EF Sync rebases on every one of them, so every line we change
in an upstream file is a future conflict. Our code lives in files we own; upstream files only get
hooks: a `mod` line, an enum variant, a match arm, a struct field, or one call into our module.

| Our file                                                                                                            | What it holds                                                                                    |
| ------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| `takumi-core/src/style/properties/transform_3d.rs`                                                                  | `Transform3d` (parse, serialize, interpolate), `Matrix3d`, `Homography`, the 4x4 local transform |
| `takumi-core/src/style/properties/perspective.rs`                                                                   | `BackfaceVisibility`, the children's perspective                                                 |
| `takumi-core/src/projection_effect.rs`                                                                              | `ProjectionStage`: when a box needs it, its effect node and bounds                               |
| `takumi-raster/src/projection.rs`                                                                                   | the bilinear resample through the homography                                                     |
| `takumi/benches/transform_3d.rs`, `takumi/tests/fixtures/ef_3d_animation.rs`, `takumi/tests/ef_3d_svg_divergent.rs` | bench and tests                                                                                  |

The hooks: `Transform::ThreeD` (one variant and one arm per upstream match), the `ef_3d_data`
style group, `EffectKind::Projection`, `ChildBase::perspective` and three calls in `scene.rs`, one
call in `close_effect`, one early-out each in the SVG and PDF emitters (they paint 3D flat), one
line in `creates_stacking_context` and in `local_transform`. `scripts/ef-patch-surface.sh` prints
the lines the patches change in upstream-owned files; EF Sync logs it on every run. It went from
740 lines (the first patch, on `0d0fd7e2bb`) to 82 lines (on `d8481815`), 24 of them in `scene.rs`;
85 lines (27 in `scene.rs`) on `8a55f0b6`.

### Rebase notes

- **2026-11-15, upstream `8a55f0b6` (#2548, "paint a positioned or stacking inline element as a
  layer")**: EF Sync stopped on 2026-11-14 and 11-15 in `takumi-core/src/scene.rs`. Upstream's
  `build_layers` now also visits a `display: inline` element that paints as its own layer
  (`visit.inline_layer`); such a visit takes `Affine::IDENTITY` as its local transform ("a
  transform applies to no box that is not atomic"), skips `record_placement`, and builds its
  properties from `StitchedFragment::unbroken(layout)`. Our two hooks collided with those lines.
  Resolved: an inline layer gets `(Affine::IDENTITY, None)` (no projection, no backface cull), every
  other box still goes through `ProjectionStage::local_transform`; `ProjectionStage::enter` stays
  right before `NodeProperties::build`, after upstream's `fragment`, so it is a no-op for inline
  layers. Inline layers' inner boxes carry their block's `ChildBase`, so its `perspective` reaches
  them as before. All tests and the 3D goldens pass unchanged.
- Same day: EF Release's "Goldens unchanged" step now also formats
  `takumi-cli/tests/fixtures-generated`, as upstream's `ci.yml` does. Upstream's `takumi paint`
  test (cf362dac, 2026-11-12) rewrites `paint-nodes.json` unformatted, which made the gate report
  changed goldens (the "release failed" issues of 2026-11-12 and 11-13).

- **2026-12-05, upstream `312d6496`**: EF Sync had been blocked since 2026-11-19 on
  `takumi-core/src/style/properties/transform.rs` (upstream kept specified angles and moved to a
  `Transform` with its own geometry types). Resolved by keeping upstream's file and re-adding our
  one `Transform::ThreeD` variant and its arms. Upstream also dropped `tiny-skia`: the projection
  stage now resamples on `takumi-raster`'s own `Pixmap` (`takumi-raster/src/projection.rs`, two
  lines). Upstream's new rasteriser (Skia-style analytic AA) moved the antialiasing of our 8 3D
  goldens; against the previous ones they differ by 28, 62, 225 and 29 pixels of ~756 000
  (0 at 12 % fuzz), so they were regenerated, not edited. Tests: 3 100 passed, 0 failed, 1 ignored on hel2.

### Projection layers reach past the viewport

A projected element is painted flat into a layer, then resampled through its homography. The layer
used to be cut to the viewport, so a box larger than the viewport and drawn smaller lost its edges,
and a box outside the viewport that its transform brings in was not painted. `projection_placement`
(`takumi-raster/src/projection.rs`) now sizes the layer as the viewport plus the flat region that
projects into it, clamped to the element's bounds and to the pixmap budget (over the budget: the old
region). Affine transforms do not go through it. Tests: `takumi/tests/ef_3d_beyond_viewport.rs`.

### 3D limits (by design, not bugs)

- No `transform-style: preserve-3d`. Each element is flattened into its parent, as with
  `transform-style: flat`. A cube is built from sibling faces: give the parent `perspective`, give
  each face `rotateY(<angle>) translateZ(<half size>)` and `backface-visibility: hidden`. With
  hidden back faces the visible faces of a convex solid never overlap, so no depth sorting is
  needed (`style_perspective_cube` matches Chrome). A face may also carry its own
  `perspective()` as the first function instead of the parent property.
- Angles interpolate along the shorter arc (upstream `Angle` normalises to [0, 360)). A keyframe
  step must turn less than 180 degrees; split a longer spin into more keyframes.
- `mix-blend-mode` and `backdrop-filter` on a projectively transformed element itself blend inside
  its flat layer, so they see no backdrop (its descendants blend as usual). Upstream keeps them in
  the same effect stage as the mask and clip-path, which must sit inside the projection.
- SVG and PDF output paint 3D-transformed elements flat. Raster (PNG/WebP/JPEG/video frames) is
  exact. `measure()` reports the flat box.
- Text is rasterised flat, then resampled, so it is slightly softer than Chrome's at steep angles.

## Release

`EF Release` (`.github/workflows/ef-release.yml`, on demand or called by EF Sync):

1. Runs `cargo test --locked` and fails if the run changes any committed golden.
2. Builds `@takumi-rs/core` for `aarch64-apple-darwin`, `x86_64-unknown-linux-gnu` (napi-cross,
   glibc 2.31) and `x86_64-unknown-linux-musl` (zigbuild, tested in Alpine), plus
   `@takumi-rs/helpers`, `@takumi-rs/wasm` and `takumi-js`, with upstream's toolchain pins.
3. `scripts/ef-pack.ts` packs four tarballs with the `-ef.<n>` version. Their dependencies on each
   other point to the sibling tarballs' URLs. `@takumi-rs/core` carries all three `.node` binaries
   and no per-platform `optionalDependencies`; the napi loader finds `core.<target>.node` next to
   `dist` first.
4. Publishes the GitHub Release `v<version>` (prerelease) and installs it on darwin-arm64,
   linux-x64-gnu and Alpine (musl) with `scripts/ef-smoke/smoke.ts`, which fails unless the native
   core projects a 3D transform. A failed smoke renames the release "BROKEN".

Why tarballs on GitHub Releases and not GitHub Packages: the fork is public, so the release URLs
need no token in bun, Docker or CI. GitHub Packages' npm registry needs a token for every install,
even of a public package, which would add a secret to every Dockerfile and workflow that installs
the consumer's workspace. Names stay upstream's (`takumi-js`, `@takumi-rs/*`), so imports do not
change.

Consume (bun):

```json
"takumi-js": "https://github.com/espaciofuturoio/takumi/releases/download/v2.18.2-ef.1/takumi-js-2.18.2-ef.1.tgz"
```

### WASM fallback

`@takumi-rs/wasm` is built from the same commit and shares `takumi-raster`, so it renders 3D too.
`takumi-js` falls back to it only when you pass a WASM `module`/renderer; it does not switch by
itself when the native addon fails to load. It is a workable no-native fallback for a platform we
do not build (linux-arm64, Windows), not a production path for video: it is single-threaded and
slower than the addon.

## Sync

`EF Sync` (`.github/workflows/ef-sync.yml`) runs daily at 09:17 UTC and on demand:

1. `scripts/ef-sync.sh --push` fetches upstream `master`, fast-forwards our `master` to it and
   rebases `espaciofuturo` onto it (`--force-with-lease`). Nothing to do when upstream did not move.
   It logs the patch surface first (`scripts/ef-patch-surface.sh`).
2. It then calls EF Release on the rebased commit: tests, builds, publishes `-ef.<n+1>`.
3. On a rebase conflict it reports on this fork (label `ef-sync`) listing the conflicting files;
   on a test/build failure it reports with the run link. **One issue per failure streak**
   (`scripts/ef-issue.sh`, proof: `bash scripts/ef-issue-test.sh`): the report comments on the
   open `ef-sync` issue and opens one only when none is open; the first green run, with the tip
   released, closes it. `espaciofuturo` may sit rebased but unreleased; consumers only ever pin a
   release tag.

By hand (also the fix for a conflict):

```bash
git fetch upstream master && git checkout espaciofuturo
bash scripts/ef-sync.sh            # dry run: rebases locally, pushes nothing
# on conflict: git rebase upstream/master, resolve, cargo test --locked, then
git push origin upstream/master:master && git push --force-with-lease origin espaciofuturo
gh workflow run ef-release.yml -R espaciofuturoio/takumi -f ref=espaciofuturo
```

### Where EF Sync runs

EF Sync runs on **Hetzner** (owner, 2026-12-08), not on GitHub-hosted runners: its three jobs ask for `runs-on: [self-hosted, takumi-ef-sync]`.
This fork is public, so there is **no persistent runner** (a listener with a label a fork PR can name in its own edited workflow would run
that PR's code on our host). A tool in dev-playbook (`scripts/ci-box/oneshot-runner.py`, run from cron on the fleet host every 2 minutes)
mints one JIT runner per job that is **already queued**, and only when its run is a `schedule` or `workflow_dispatch` of this file on this
repository's own branch; the runner serves that one job, deregisters itself and its directory is deleted. A `pull_request` job that names
the label stays queued. **Required, not advisory:** **Settings → Actions → General → Fork pull request workflows → Require approval for all external contributors**
must stay on. A JIT runner is not bound to the job the tool checked: GitHub hands it to any queued job with a matching label, so this setting
is what keeps a fork PR job out of the queue. As a backstop, before every mint the tool lists all queued jobs that carry the label; if one
belongs to a run that is not our own schedule or dispatch it mints nothing, alerts and cancels that run. The hel1 cron is not installed until
the owner confirms this setting.
`EF Release`'s build matrix stays on GitHub-hosted runners.

To prove the runner without touching branches, tags or releases, dispatch with `dry_run: true` (rebases and reports, pushes nothing, cuts no release).

### Sync token

Pushing upstream commits that edit `.github/workflows/` needs a token with the `workflow` scope,
which `GITHUB_TOKEN` can never have (upstream edited its workflows on ~20 of 95 days, Jul-Sep 2026).
EF Sync uses the repository secret `EF_SYNC_TOKEN` when it exists (a fine-grained PAT on this
repository with Contents, Workflows and Issues: read/write), else `GITHUB_TOKEN`. Without the
secret those days end in an issue and a one-command manual sync.

## Consumers

- `espaciofuturoio/neo-real-estate`: `apps/creative-renderer` pins a release tarball (see its
  `official-docs/reference/supersessions.md`, key `neo.deps.takumi-upstream-npm`). Bump the URL to
  take a new release; nothing else changes.
