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
| `scenes/` | Boot → Menu → Run (LevelUp / RunEnd later) |
| `scripts/autoload/` | The three Autoloads above |
| `scripts/systems/` | AutoCast, WaveDirector, Swarm, Damage (+ Run controller) |
| `scripts/entities/` | Player, Enemy, Projectile, Pickup, Boss stubs |
| `scripts/ui/` | Boot/Menu/HUD/level-up/virtual controls stubs |
| `data/` | Versioned JSON (runtime source of truth) |
| `assets/` | Art / audio (empty placeholder) |
| `.github/workflows/ci.yml` | JSON validation + web-export placeholder |

## Data

Canonical runtime configs (git `data/` is source of truth after sync from Context examples):

- `data/jutsus_config.json` — jutsu pool, evolutions, dash, special (`version: 0.1-sugestao`)
- `data/enemies_config.json` — enemy/boss catalog (`version: 0.1-esboco`, from Context example)
- `data/phases_config.json` — ordered phases (`version: 0.1-esboco`, from Context example)

MVP playable pool: entries with `mvp_playable: true` (avoid ⚠️ content).

## Open in Godot

1. Install [Godot 4.3+](https://godotengine.org/download).
2. Import this folder as a project.
3. Main scene: `scenes/boot.tscn` → `ConfigLoader` + `Game` → Menu → Start Run (systems stubs on Run).

## CI

PRs validate that `data/*.json` exist and parse with a `version` field. Godot web export is a CI placeholder until the web spike lands.
