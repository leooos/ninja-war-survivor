# ninja-war-survivor

Godot **4** + **GDScript** survivor-like (Vampire Survivors–style loop).

- **Platform priority:** web-first (HTML5/WASM); Android smoke in the same prototype quarter.
- **Naming:** technical repo/project name is `ninja-war-survivor`; product/store title TBD.
- **MVP scope:** combat loop only (menu → run → level-up → end). No narrative vignettes between runs.

## Architecture (living doc)

Decisions and MVP checklist live in the Agent Store Context (not this git repo):

`docs/arquitetura-definicoes.md`  
(Project store path: Agent Store → Context → `docs/arquitetura-definicoes.md`)

Stack, platform order, jutsu subset (`projétil` + `aura` + `área`), data ownership, and canon policy are recorded there.

## Repo layout

| Path | Role |
|---|---|
| `project.godot` | Godot 4 project |
| `scenes/` | Boot → Menu → Run stubs |
| `scripts/` | Matching GDScript stubs |
| `data/` | Versioned JSON (runtime source of truth) |
| `assets/` | Art / audio (empty placeholder) |
| `.github/workflows/ci.yml` | JSON validation + web-export placeholder |

## Data

Canonical runtime configs (start here, not Agent Store `uploads/`):

- `data/jutsus_config.json` — jutsu pool, evolutions, dash, special (`version: 0.1-sugestao`)
- `data/enemies_config.json` — minimal enemy/boss schema stub
- `data/phases_config.json` — ordered phase list stub

## Open in Godot

1. Install [Godot 4.3+](https://godotengine.org/download).
2. Import this folder as a project.
3. Main scene: `scenes/boot.tscn` (loads configs → Menu → Start Run stub).

## CI

PRs validate that `data/*.json` exist and parse with a `version` field. Godot web export is a CI placeholder until the web spike lands.
