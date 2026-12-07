# What contains this repo

- AVG story art (characters, backgrounds, CGs/images, items, effects)
- Building skill icon
- Character art
- Character avatars
- Character chibis (base/RIIC and battle) as Spine assets
- Character portraits
- Character skills icons
- Dynamic art (dynamic illustrations and dynamic avatars)
- Enemies icon
- Items icon (including IS items)
- some extra assets

## AVG story assets

The story reader consumes PNGs from:

| Public folder | Source bundle paths |
| --- | --- |
| `assets/avg/characters` | `avg/characters` |
| `assets/avg/backgrounds` | `avg/backgrounds`, `avg/bg` |
| `assets/avg/images` | `avg/images`, `avg/imgs` |
| `assets/avg/items` | `avg/items` |
| `assets/avg/effects` | `avg/effects` (texture effects, grouped as exported) |

`avg/bg` and `avg/imgs` are the legacy grouped bundles for common backgrounds
and CGs. They feed the same folders as the newer `avg/backgrounds` and
`avg/images` bundles. For example, `bg_med` lives in `avg/bg` and `ac1_0` in
`avg/imgs`.

`avg/ui` does not exist in the current hot update list, so that folder is not
created.

### AVG name normalization

Arknights AVG scripts address sprites with IDs such as `char_220_grani#5` or
`avg_377_gdglow_1#1$1`. When moving AVG files, the pipeline replaces `#` with
`_`; `$` and every other character are preserved.

| AVG ID | Published file |
| --- | --- |
| `char_220_grani#5` | `char_220_grani_5.png` |
| `avg_npc_009` | `avg_npc_009.png` |
| `bg_med` | `bg_med.png` |
| `ac1_0` | `ac1_0.png` |
| `avg_377_gdglow_1#1$1` | `avg_377_gdglow_1_1$1.png` |

## Dynamic art and chibis

- `assets/dyn/dynchars` contains dynamic illustrations as Spine `.skel`,
  `.atlas` and `.png` files. They come from `arts/dynchars`.
- `assets/dyn/dynavatars` contains dynamic avatar spines and sequences from
  `arts/dynavatars`.
- `assets/chibis/base` contains the base/RIIC chibi spines (`build_char_*`)
  from `dyn/building/vault/characters`.
- `assets/chibis/battle` contains the battle/stage chibi spines
  (`char_*`) from `dyn/battle/prefabs/skins/character`.

The chibi Spine files are `TextAsset`s and `Texture2D`s stored inside
`chararts` and `skinpack` bundles, not in `charpack`. `charpack` only contains
combat `MonoBehaviour` configuration and is not extracted here.

Chibi and dynamic art filenames preserve their original `#` and `$`
characters (for example `char_220_grani_epoque#6.atlas`), matching the existing
dynamic art convention. Clients must URL-encode `#` as `%23`.

## Regenerate

```sh
dart pub get
dart run sagapi_assets
```

Use `--force` to ignore the saved `hot_update_list.json` and redownload every
selected bundle.

Use `--dry-run` to download and extract normally but skip the assets commit and
push. It prints how many files would be added, modified or deleted. The manual
GitHub Action exposes the same mode with the `dry_run` input.

When new extraction rules are added for bundles that were already processed
before, use `--force-prefix` so those bundles are downloaded again even when
their hash did not change:

```sh
dart run sagapi_assets \
  --force-prefix=avg/ \
  --force-prefix=chararts/ \
  --force-prefix=skinpack/ \
  --force-prefix=arts/dynchars/ \
  --force-prefix=arts/dynavatars
```

For a large one-time import, split the work by prefix. The full chibi import
can skip the expensive character-art sprite pass with `--chibi-only`:

```sh
# 1. AVG story art
dart run sagapi_assets \
  --only-prefix=avg/ \
  --force-prefix=avg/

# 2. Chibi spines only (chararts + skinpack), plus dynamic art
dart run sagapi_assets \
  --only-prefix=chararts/ \
  --only-prefix=skinpack/ \
  --only-prefix=arts/dynchars/ \
  --only-prefix=arts/dynavatars \
  --force-prefix=chararts/ \
  --force-prefix=skinpack/ \
  --force-prefix=arts/dynchars/ \
  --force-prefix=arts/dynavatars \
  --chibi-only
```

`--only-prefix` limits a run to the selected bundles. `--chibi-only` skips the
character-art `sprite` pass and only exports the chibi Spine data from
`chararts`/`skinpack`.

The GitHub Action runs on pushes to `master` and every 12 hours. A manual
`workflow_dispatch` accepts an `args` input with the same flags; leaving it
empty runs incrementally. Add `--force` explicitly if you really want a full
download. Split large initial imports into several manual runs to stay below
the job timeout:

```sh
gh workflow run workflow.yml --ref master \
  -f args="--only-prefix=avg/ --force-prefix=avg/"
```

## TO-DO

- [x] Get or implement AVG story art (characters, backgrounds, images, items, effects)
- [x] Get full dynamic art (dynamic illustrations and dynamic avatars)
- [x] Get character chibi assets (base and battle Spine)
- [ ] Animated key visuals (`avg/animatedkv`) and timeline assets

### Script based on [ArknightsAssets2 by ArknightsAssets](https://github.com/ArknightsAssets/ArknightsAssets2/tree/master)

#### Dumped using [ArknightsStudio](https://github.com/aelurum/AssetStudio/tree/ArknightsStudio)
