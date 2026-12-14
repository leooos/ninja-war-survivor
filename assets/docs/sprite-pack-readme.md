# Naruto roguelite — Godot 4.3 sprite pack (HTML5 / AnimatedSprite2D)

## Style
- Clean pixel art based on `naruto-visual/estilo/sora_pixel.png`, with a 1px dark outline (#120e1a) around every character so it stays readable on the ground at phone size.
- Top-down 3/4 view (from above, slightly in front). The main facing is DOWN (+Y), and only front frames are included; flip/mirror in code for other directions.
- No text, symbols or watermarks. Headband plates are blank on purpose.
- PNG RGBA with real transparency. Characters use hard alpha (0/255). FX use partial alpha for glows and translucency.
- One palette is shared by the whole pack: 256 colours, 192 for sprites/FX and 64 for tiles (`palette.hex`).
- Import in Godot with **Filter = Nearest** (Project Settings > Rendering > Textures > Default Texture Filter = Nearest) and Mipmaps off.

## Frame sizes
| Group | Canvas | Notes |
|---|---|---|
| player, summon clone | 64×64 | feet on y≈61, centred on the head/torso |
| fodder | 48×48 | feet on y≈46 |
| elite | 64×64 | feet on y≈61 |
| boss_generic, boss_mist, boss_mask, boss_rooted, boss_madara, boss_madara_divina | 96×96 | feet on y≈92 |
| pickups/chakra | 32×32 | centred |
| fx | 64×64 (hit_spark, slash_arc, heal_pulse, summon_poof), 96×96 (aura_ring, barrier_wall, telegraph_*) | |
| tiles | 128×128, seamless | opaque |

Suggested pivot: `AnimatedSprite2D.offset` so the feet line sits at the node origin, e.g. `offset = Vector2(0, -29)` for 64×64 and `Vector2(0, -44)` for 96×96. Set `centered = true`.

## Order, frames and sheets
- Separate frames: `assets/sprites/<group>/<anim>_NN.png`, where NN = 00, 01, … is the playback order.
- Sheets: `assets/sheets/<anim>.png`. Each is a grid of **4 columns × N rows**, read row-major (left to right, then top to bottom), and unused cells are transparent. In Godot, use `SpriteFrames > Add frames from Sprite Sheet` with H=4 and V=rows.
- `manifest.json` lists every animation with `frames`, `frame_count`, `frame_size`, `fps`, `loop`, `sheet` and `sheet_grid`. It also lists `static` (barrier_wall, telegraph_*) and `tiles`.

## FPS (in the manifest)
- idle 8 (loop), walk 10 (loop)
- dash 14, cast 14, attack 14, hurt 12, special 12, death 10 (no loop)
- FX: 12. You can raise hit_spark/slash_arc to 16–20 if you want them snappier.

## Animations per character
- player: idle 4, walk 4, dash 3, cast 4, hurt 2 (frame 00 = white flash)
- clone (summon): idle 4, walk 4 (Sora with a translucent blue tint, alpha ≈ 200)
- fodder: idle 4, walk 4, attack 3, death 3
- elite: idle 4, walk 4, attack 4, death 3
- boss_generic / boss_mist / boss_mask / boss_rooted / boss_madara / boss_madara_divina: idle 4, walk 4, attack 4, special 4, death 4
- chakra: 4 (pulse plus a rotating highlight)
- fx: hit_spark 4, slash_arc 4, aura_ring 4 (ground ellipse), heal_pulse 4, summon_poof 4, barrier_wall 1, telegraph_circle 1, telegraph_cone 1, telegraph_line 1
- Telegraphs: `telegraph_circle` is centred. `telegraph_cone` (60°) has its origin at the left edge, centre (x=2, y=48), and points **+X**. `telegraph_line` points **+X** from the left edge. Rotate with `rotation = direction.angle()` and scale to the hitbox size. Wired in `attack_telegraph.gd` as PNG overlays (procedural polys keep fair hit shapes).
- slash_arc: wired on AutoCast `line_slash` + enemy melee/arc/fan/cone/line resolve (`PlaceholderLook.spawn_slash_fx`).

## Character mapping (provisional, can be swapped)
| Slot | Character | Reference |
|---|---|---|
| player | Sora | estilo/sora_pixel.png, sora/sora_shunshin.png |
| clone | Sora shadow clone (blue tint) | derived from the player |
| fodder | White Zetsu | fase1/zetsu_branco_conceito.png |
| elite | Mist Spearman (reanimated) | fase2/nevoa_lanceiro_*.png |
| boss_generic | Dream Guardian | fase3/guardiao_do_sonho_conceito.png |
| boss_mist | Zabuza | fase2/zabuza_conceito.png |
| boss_mask | Obito (gunbai A) | fase3/obito_final.png |
| boss_rooted | Giant Zetsu | fase1/zetsu_gigante_conceito.png |
| boss_madara | Madara (ninja / armadura) | concept `madara_ninja_final` + golpe sheets → 96×96 SpriteFrames |
| boss_madara_divina | Madara Six-Paths | concept `madara_fase2_divino_v2` (+ attack/special reuse) |
| chakra | blue orb | procedural |

## Gaps (documented)

- **Player Especial costume / `special` anim:** pack has only idle/walk/dash/cast/hurt. Runtime uses **cast + `aura_ring`** (green Sábio / orange Kurama) + `heal_pulse` on Kurama ticks. Concept portraits `sora_modo_sabio` / `sora_modo_kyuubi` are front-facing references, not top-down SpriteFrames.
- **Madara vs pack camera:** concept→96×96 frames are adapted portraits (not authored top-down like mist/mask). They read as Madara (gunbai/scythe or Six-Paths orbs), not Giant Zetsu.

## Tiles
`ground_campo` (grass), `ground_mist` (wet stone with fog patches), `ground_ember` (charred ground with glowing cracks), `ground_wood` (planks). All are 128×128 and tileable on both axes.

## Previews
`previews/*_x4.png` are contact sheets at ×4, one row per animation, on a green background. `previews/in_context_campo_x4.png` shows the characters at 1:1 on the grass tile (scaled ×4). `previews/tiles_2x2_x2.png` shows each tile repeated 2×2.
