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
| `export_presets.cfg` | Checked-in **Web** + **Android** presets (`build/web/index.html`, `build/android/…-debug.apk`) |
| `scenes/` | Boot → Menu → Run |
| `scripts/autoload/` | The three Autoloads above |
| `scripts/systems/` | AutoCast, WaveDirector, Swarm, Damage, EnemyAttacks, Special, Run controller |
| `scripts/entities/` | Player, Enemy, Projectile, Pickup, Boss |
| `scripts/ui/` | Boot/Menu/HUD/LevelUp/VirtualControls (stick + A/B) |
| `scripts/tools/` | Headless smoke + web/Android export / smoke scripts |
| `data/` | Versioned JSON (runtime source of truth) |
| `assets/` | Reserved for future art/audio packs (SFX currently procedural in `AudioBus`) |
| `.github/workflows/ci.yml` | JSON validation + Godot web + Android debug APK smoke + artifacts |

## Web gameplay spike (what works)

Playable **Run** scene (procedural placeholder silhouettes / SFX — not a final art pack):

| Feature | Status |
|---|---|
| Player move (WASD / arrows / virtual stick on touch) | Working |
| Dash **Shunshin** (Space / Shift / virtual **A**) with brief i-frames from `data/jutsus_config.json` → `dash` | Working |
| **WaveDirector** from `phases_config` + `enemies_config` (mvp_playable only; no ⚠️ OC) | Working |
| Phase / wave progression (Campo → Ruínas → Raízes → Madara) + elite/boss spawn rules | Working |
| Enemy swarm (pooled fodder/elite/boss roles, spatial hash, ~100–200 alive) | Working |
| Enemy attacks **R/C + telegraph** from `enemies_config` (melee / circle / cone / arc / line + boss exotics) | Working |
| Boss **phases / extras** (`zabuza`, `obito_mascarado`, `madara`; Madara ninja→divina at 50% HP) | Working |
| Boss patterns: **teleport**, **fan**, **pull**, **meteor**, **arena_half**, **trap**, **arena_shrink** (+ skip-safe **clone_shadow**; Limbo stays `mvp_playable:false`) | Working |
| Auto-jutsus types: **projétil** + **aura** + **área** + **linha** + **barreira** + **cura** + **orbital** + **invocação** from `jutsus_config.json` | Working |
| Start loadout: Kunai (`projétil`) + Chidori Nagashi (`aura pulsante`) + Goukakyuu (`área frontal`) | Working |
| Also runtime-ready (canon unlocks): Kage Shuriken (`projétil`), Housenka (`projétil múltiplo`), Suiryuudan (`projétil grande`), Shinkuuha (`linha`), Doryūheki (`barreira`), Byakugō (`cura`), Rasengan (`orbital`), Kage Bunshin (`invocação`) | Working |
| Phase fodder pools: Campo/Ruínas + Raízes/Madara reuse canon fodder (no ⚠️ OC) | Working |
| Chakra XP pickups + **level-up choice UI** (pause; 3 offers; **evolutions** when `requires` met, then upgrade/unlock from MVP pool) | Working |
| **Especial** bar (charges from chakra) + transform stub (canon `modo_sabio` / `modo_kurama`; **E/F** or virtual **B**) | Working |
| **Virtual touch controls** (stick + A Dash + B Especial; show on touchscreen / mobile / narrow viewport) | Working |
| **Placeholder visuals** — outlined silhouettes + sash/crest/crown accents; layered arena; telegraph hatch + hazard inner rings for readability | Working |
| **Placeholder SFX** — procedural dash / hit variants / cast / summon / death / pickup / level-up / especial + soft ambient via Run `AudioBus` (not Autoload) | Working |
| Defeat / Madara victory → return to menu | Working |
| Final art/audio pack / full transform kits / Limbo Hengoku (⚠️) / Android store polish | Later |

Controls in-run: **WASD/Arrows** or **virtual stick** move · **Space/Shift** or **A** dash · **E/F** or **B** especial · **1/2/3** level-up choice · **Esc** menu.

Touch overlay show/hide: visible when `DisplayServer.is_touchscreen_available()`, `OS.has_feature("mobile")`, or viewport width ≤ 900; hidden (non-blocking) on wide desktop mouse. Level-up overlay stays above and keeps 1/2/3 + clicks.

## Play in the browser (Leonardo)

**Live (GitHub Pages):** [https://leooos.github.io/ninja-war-survivor/](https://leooos.github.io/ninja-war-survivor/)

Every green push to `main` (and manual **workflow_dispatch**) exports HTML5 and deploys that folder via Actions → Pages. `build/` / `*.pck` stay gitignored — only the CI Pages artifact is published. Web preset uses **no threads** (`variant/thread_support=false`), so COOP/COEP headers are not required.

If the URL 404s, enable Pages once: **Settings → Pages → Build and deployment → Source: GitHub Actions**.

### A) From a PR / CI artifact (no local Godot)

1. Open the PR (or the latest green Actions run on `main`).
2. Download the **`ninja-war-survivor-web`** artifact (zip of `build/web`).
3. Unzip, then serve it over HTTP (browsers block `file://` WASM):

```bash
cd path/to/unzipped-web
python3 -m http.server 8080
```

4. Open [http://127.0.0.1:8080](http://127.0.0.1:8080) → Boot → Menu → **Start Run**.

### B) Local export (same path as CI)

Needs network once to fetch Godot **4.3** + export templates (or a local `godot` on `PATH`):

```bash
# From repo root — downloads into .tools/ + ~/.local/share/godot/export_templates/ if needed
INSTALL_GODOT=1 ./scripts/tools/export_web.sh
./scripts/tools/smoke_web_export.sh build/web
python3 -m http.server 8080 --directory build/web
```

Then open [http://127.0.0.1:8080](http://127.0.0.1:8080).

If Godot is already installed:

```bash
GODOT_BIN=/path/to/Godot_v4.3-stable_linux.x86_64 ./scripts/tools/export_web.sh
```

### C) Godot editor (desktop)

1. Install [Godot **4.3+**](https://godotengine.org/download) (standard build).
2. Import this folder (`project.godot`).
3. Press **F5** → **Start Run**.

Headless gameplay smoke (optional):

```bash
godot --headless --path . --import
godot --headless --path . -s res://scripts/tools/spike_smoke.gd
```

## Web export details

| Piece | Notes |
|---|---|
| Preset | `export_presets.cfg` → preset name **`Web`**, output `build/web/index.html` |
| Script | `scripts/tools/export_web.sh` (`INSTALL_GODOT=1` for CI/local bootstrap) |
| Smoke | `scripts/tools/smoke_web_export.sh` checks `index.html` + `.wasm` / `.js` / `.pck`; `SMOKE_HTTP=1` also GETs the page |
| CI | Job **Export web (HTML5)** downloads Godot 4.3 + templates, exports, smokes, uploads artifact `ninja-war-survivor-web` |
| Host | Job **Deploy GitHub Pages** (main / workflow_dispatch only) → [leooos.github.io/ninja-war-survivor](https://leooos.github.io/ninja-war-survivor/) |
| Threads | `variant/thread_support=false` — works on plain static hosting without COOP/COEP |
| Renderer | `gl_compatibility` + VRAM compression flags for desktop/mobile browsers |

`build/` and `.tools/` are gitignored; the playable pack is the CI artifact / Pages deploy output (or your local `build/web`).

Godot is **not** required to be preinstalled: `INSTALL_GODOT=1` fetches the official 4.3 linux binary and export templates.

## Android smoke export (debug APK)

Spike B / end-of-quarter smoke — **not** Play Store polish. CI exports a signed **debug APK** (official Godot 4.3 Android templates, non-Gradle, **arm64-v8a** only). Device install is optional and **not** required in CI.

### Local (same path as CI)

Needs network once for Godot + Android cmdline-tools, plus **OpenJDK 17**:

```bash
# From repo root — Godot → .tools/; templates → ~/.local/share/godot/export_templates/
# Android SDK → .tools/android-sdk/ (platform-tools, build-tools;34.0.0, platforms;android-34)
INSTALL_GODOT=1 INSTALL_ANDROID_SDK=1 ./scripts/tools/export_android.sh
./scripts/tools/smoke_android_export.sh build/android/ninja-war-survivor-debug.apk
```

Artifact path: **`build/android/ninja-war-survivor-debug.apk`**.

If SDK / Godot are already installed:

```bash
JAVA_HOME=/path/to/jdk-17 ANDROID_SDK_ROOT=/path/to/android-sdk \
  GODOT_BIN=/path/to/Godot_v4.3-stable_linux.x86_64 ./scripts/tools/export_android.sh
```

Optional on a phone/emulator (not CI): `adb install -r build/android/ninja-war-survivor-debug.apk`.

### Android export details

| Piece | Notes |
|---|---|
| Preset | `export_presets.cfg` → **`Android`**, output `build/android/ninja-war-survivor-debug.apk` |
| Script | `scripts/tools/export_android.sh` (`INSTALL_GODOT=1` + `INSTALL_ANDROID_SDK=1`) |
| Smoke | `scripts/tools/smoke_android_export.sh` — non-empty ZIP/APK + `AndroidManifest.xml` + `classes.dex` + `libgodot` |
| CI | Job **Export Android (debug APK smoke)** — Temurin 17 + Godot 4.3 templates + minimal SDK (no NDK/CMake; no device) |
| Artifact | Actions upload **`ninja-war-survivor-android-debug`** |
| Out of scope | AAB / Play signing / store listing / Gradle build |

## Data

Canonical runtime configs (git `data/` is source of truth):

- `data/jutsus_config.json` — jutsu pool, evolutions, dash, special, progression (`version: 0.2-balance`)
- `data/enemies_config.json` — enemy/boss catalog (`version: 0.2-balance`)
- `data/phases_config.json` — ordered phases (`version: 0.2-balance`)

MVP playable pool: enemies/phases with `mvp_playable: true` (avoid ⚠️ content). AutoCast runs `projétil` + `aura` / `aura pulsante` + `área*` + `linha`; default start prefers canon ids.

## CI

| Job | What it does |
|---|---|
| Validate data JSON | Requires versioned `data/*.json` + gameplay / Web+Android export script paths |
| Export web (HTML5) | Installs Godot 4.3 if needed → export → smoke `index.html` → upload **`ninja-war-survivor-web`** artifact |
| Export Android (debug APK smoke) | OpenJDK 17 + Godot 4.3 templates + minimal Android SDK → debug APK → ZIP/APK smoke → upload **`ninja-war-survivor-android-debug`** |
| Deploy GitHub Pages | On `main` push / `workflow_dispatch` only: download web artifact → `upload-pages-artifact` → `deploy-pages` |
