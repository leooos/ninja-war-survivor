# ninja-war-survivor

Godot **4** + **GDScript** survivor-like (Vampire Survivors–style loop).

- **Platform priority:** web-first (HTML5/WASM); Android smoke in the same prototype quarter.
- **Naming:** technical repo/project name is `ninja-war-survivor`; product/store title TBD.
- **MVP scope:** combat loop only (menu → run → level-up → end). No narrative vignettes between runs.
- **Code layout:** **Scenes + Systems** (entities stay thin; combat systems live on the Run scene).

## Architecture (living doc)

Decisions and MVP checklist live in the Agent Store Context (not this git repo):

`docs/arquitetura-definicoes.md`  
(Project store path: Agent Store → Context → `docs/arquitetura-definicoes.md`)

Related: `docs/schemas-enemies-phases.md` and `docs/examples/*.example.json` (synced into `data/`).

Stack, platform order, jutsu subset (`projétil` + `aura` + `área`), data ownership, Scenes+Systems (§4.8), and canon policy are recorded there.

## Repo layout

| Path | Role |
|---|---|
| `project.godot` | Godot 4 project + Autoloads `Game`, `RunState`, `ConfigLoader` only |
| `scenes/` | Boot → Menu → Run |
| `scripts/autoload/` | The three Autoloads above |
| `scripts/systems/` | AutoCast, WaveDirector, Swarm, Damage, Run controller |
| `scripts/entities/` | Player, Enemy, Projectile, Pickup, Boss |
| `scripts/ui/` | Boot/Menu/HUD (+ stubs for level-up / virtual controls) |
| `data/` | Versioned JSON (runtime source of truth) |
| `assets/` | Art / audio (empty placeholder) |
| `.github/workflows/ci.yml` | JSON validation (+ web-export note) |

## Web gameplay spike (what works)

Playable **Run** scene (placeholder shapes, no art pack yet):

| Feature | Status |
|---|---|
| Player move (WASD / arrows) | Working |
| Dash **Shunshin** (Space / Shift) with brief i-frames from `data/jutsus_config.json` → `dash` | Working |
| Enemy swarm (pooled Zetsu fodder, spatial hash targeting, ~100–200 alive) | Working |
| Auto-jutsus from data: **Chuva de Kunai** + **Kage Shuriken** (`projétil`) | Working |
| Chakra XP pickups + level-up stub (auto-bumps first jutsu; no choice UI yet) | Working |
| Defeat → return to menu | Working |
| Full jutsu type interpreter / special / bosses | Out of spike scope |

Controls in-run: **WASD/Arrows** move · **Space/Shift** dash · **Esc** menu.

## Open in Godot (local)

1. Install [Godot **4.3+**](https://godotengine.org/download) (standard build is enough).
2. Import this folder as a project (`project.godot`).
3. Press **F5** (main scene `scenes/boot.tscn`) → **Start Run**.

Headless sanity (optional, no window):

```bash
godot --headless --path . --import
godot --headless --path . --quit-after 3
godot --headless --path . -s res://scripts/tools/spike_smoke.gd
```

## Web export (local; not wired in CI yet)

CI agents in this repo do **not** currently ship a Godot editor binary, so HTML5 export is documented for local machines:

1. Open the project in Godot 4.3+.
2. **Editor → Manage Export Templates…** → download templates matching your Godot version.
3. **Project → Export… → Add… → Web**.
4. Export to e.g. `build/web/` and serve the folder (`python -m http.server` or any static host).
5. Smoke: Boot → Menu → Start Run → move, dash, see auto-kunai / orbiting shuriken, survive a swarm.

## Data

Canonical runtime configs (git `data/` is source of truth):

- `data/jutsus_config.json` — jutsu pool, evolutions, dash, special (`version: 0.1-sugestao`)
- `data/enemies_config.json` — enemy/boss catalog (`version: 0.1-esboco`)
- `data/phases_config.json` — ordered phases (`version: 0.1-esboco`)

MVP playable pool: entries with `mvp_playable: true` (avoid ⚠️ content). Spike starts with the two `projétil` jutsus above.

## CI

PRs validate that `data/*.json` exist and parse with a `version` field. Godot web export remains a documented local step until a CI image with Godot export templates is added.
