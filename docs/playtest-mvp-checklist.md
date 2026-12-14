# Checklist de playtest — MVP Ninja War Survivor

Para **Leonardo Kagohara**. Uma run completa (boot → fim). Marque os `□` conforme for.

**Build:** GitHub Pages live — https://leooos.github.io/ninja-war-survivor/  
(Alt: último **CI** verde em `main` → artifact `ninja-war-survivor-web`)

## Artefatos (sem Godot local)

1. Preferido: abra [Pages](https://leooos.github.io/ninja-war-survivor/) (push verde em `main` republica).
2. Ou baixe do Actions run:
   - `ninja-war-survivor-web` (zip do `build/web`)
   - `ninja-war-survivor-android-debug` (APK debug, opcional)
3. Web local — descompacte e sirva por HTTP (WASM não roda em `file://`):

```bash
cd caminho/para/pasta-web
python3 -m http.server 8080
```

Abra [http://127.0.0.1:8080](http://127.0.0.1:8080).

4. Android (opcional): `adb install -r ninja-war-survivor-debug.apk`

## Controles

| Ação | Teclado | Touch (overlay) |
|---|---|---|
| Mover | WASD / setas | Stick (canto inf. esquerdo) |
| Dash (Shunshin) | Space / Shift | **A** |
| Especial | E / F | **B** |
| Level-up | 1 / 2 / 3 ou clique | Clique nas 3 ofertas |
| Menu | Esc | — |

Overlay touch: aparece em touchscreen, feature `mobile`, ou viewport ≤ 900px; some no desktop largo com mouse.

## Run completa (marque)

- [ ] Boot carrega sem erro / tela preta permanente
- [ ] Menu → **Start Run** entra na arena
- [ ] Sprites animados (player idle/walk, fodder/elite, bosses) — não shapes geométricos
- [ ] Movimento + dash + jutsus auto (Kunai / Chidori / Goukakyuu) funcionam
- [ ] Waves / fases avançam (Campo → Ruínas → Raízes → Madara)
- [ ] Level-up pausa, mostra 3 ofertas; escolha (1/2/3 ou clique) aplica e retoma
- [ ] Bosses / telegraphs / patterns (incl. trap / arena_shrink) sem crash
- [ ] Telegraphs mostram PNG pack (círculo/cone/linha) + outline; hit still fair
- [ ] Especial (barra + E/F ou B) ativa quando carregado
- [ ] Especial: cast pose + **aura_ring** verde (Sábio) ou laranja (Kurama); Kurama pulsa FX visível
- [ ] Madara lê como Madara (armadura/gunbai ou Six-Paths), **não** Giant Zetsu; ≤50% HP troca visual divina
- [ ] Derrota **ou** vitória (Madara) → volta ao menu

## Especial — o que esperar (animated build)

| Expectativa | Realidade atual |
|---|---|
| Toast HUD + SFX | Sim |
| Aura no chão | Pack `aura_ring` (AnimatedSprite2D), não só polígono |
| Pose de cast ao ativar | Sim (`notify_cast`) |
| Costume / frames `special` do player | **Ausente** no pack — conceitos `sora_modo_sabio` / `sora_modo_kyuubi` são retratos, não SpriteFrames top-down |
| Kurama AOE | Dano + `heal_pulse` FX no tick |

## Madara — o que esperar

- Fase **ninja**: frames `boss_madara_*` (conceito Madara armadura + gunbai/scythe).
- Fase **divina** (≤50% HP): `boss_madara_divina_*` (Six-Paths / orbs).
- `boss_rooted` (Giant Zetsu) permanece no pack para outros usos; Madara **não** o mapeia mais.

## Notas rápidas (bugs / sensação)

_Data: ________  Dispositivo/browser: _________

-
-
