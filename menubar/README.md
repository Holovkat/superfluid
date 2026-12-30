<p align="center">
  <img src="Resources/SuperfluidWave.svg" width="96" alt="Superfluid Wave">
</p>

<h1 align="center">Superfluid Menu Bar &amp; Studio</h1>

<p align="center">
  <b>Native macOS menu bar controller, real-time telemetry monitor, and tactile model studio for <a href="https://github.com/basecompute/superfluid">Superfluid</a> on Apple Silicon.</b>
</p>

---

`SuperfluidMenuBar` is a zero-dependency Swift 6 / SwiftUI + AppKit companion app (`LSUIElement`) that sits quietly in the macOS menu bar—modeled after Ollama's non-destructive daemon lifecycle and styled in a custom **Tactile Soft-Extruded Industrial UI** with instant **Light / Dark / Auto** theme switching.

It lives entirely inside `menubar/` without modifying any upstream `basecompute/superfluid` source files, so your fork stays conflict-free with upstream releases.

## Features

- **Non-Destructive Process Adoption (Ollama-style Lifecycle)**
  - Detects and adopts an already-running `superfluid serve` (standalone or fleet head), `superfluid node join`, or `superfluid-noded` instance on startup by inspecting `ps` flags alongside `/health` (including `503 no_nodes` on an idle fleet head), `/props`, `/slots`, `/v1/fleet/nodes`, and `/metrics`.
  - **Quit Menu Bar** exits only the menu bar UI and leaves Superfluid running; **Stop (Drain)** (`superfluid stop --drain --pid`), **Restart**, **Force Stop**, and **Stop & Quit** control the daemon explicitly.
- **Distributed Fleet Mode (Link F, Noise Encryption & Bonjour LAN Discovery)**
  - Switch this Mac between **Standalone**, **Fleet Head** (`--fleet-listen`, zero local model weights), and **Join Fleet** (`superfluid node join`, either following the head's primary model or serving a fixed model).
  - Manages the owner-only (`0600`) shared secret at `~/.superfluid/fleet/token` and computes its exact 16-hex-character SHA-256 network ID for LAN `_superfluid-fleet._tcp.local.` Bonjour discovery—copying or pasting join keys without exposing secrets on the CLI command line.
  - Polls `/v1/fleet/nodes` and `superfluid_fleet_node_*` Prometheus series to drive aggregate `Σ tok/s`, lane utilization, and KV pool occupancy across Overview, Fleet, and historical SQLite charts, with placement policy controls (`load-aware`, `least-loaded`, `round-robin`), `--fleet-pool-high` cliff tuning, and one-click node eviction (`DELETE /v1/fleet/nodes/{name}`).
  - Represents every machine role with an abstract soft-UI totem (solid core for **Standalone**, hollow ring for weightless **Fleet Head**, parallel-lane cell for **Joined / Dialed Nodes**) linked by slender, constant-width refractive glass optical conduits with calm bluish-white light pulses and subtle bend pearlescence.
- **Tactile Soft-Extruded UI & Fluid Sliding Motion (`Light` · `Dark` · `Auto`)**
  - **Porcelain Light** (`#E3E8EC` surfaces, `#DCE0E9` true inner-shadow wells) and **Anodized Basalt Dark** (`#1F2228` surfaces, `#15171B` inner-shadow wells) paired with high-contrast obsidian controls, cool optical-ice link highlights, and signal coral-vermilion accents.
  - Continuous spring-driven spatial transitions (`@Namespace` + `.matchedGeometryEffect`) across segmented pills, the left Studio icon rail, metric tiles, and vertical selection sleds—plus derived soft-UI rockers, steppers, and recessed fields with zero standard macOS checkboxes, steppers, or rounded-border text fields.
  - Retina macOS template menu bar icon and `AppIcon.icns` rendered directly from the 42-tile official Superfluid vector wave (`Resources/SuperfluidWave.svg`).
- **Real-Time Memory Pressure, KV Cliff & Throughput Telemetry**
  - Samples macOS unified memory every 2 seconds in-process via Mach `host_statistics64` and `kern.memorystatus_vm_pressure_level` (`Normal` / `Warn` / `Critical`), alongside `superfluid-workerd` RSS and `superfluid_os_pressure_events_total`.
  - Tracks KV pool occupancy against the configurable `--pressure-high` (**`85%` prefix-eviction cliff**) so single-agent coding sessions (e.g. Factory Droid, Claude Code, Codex, Pi) can compact before hitting cold re-prefills.
  - Persists 48 hours of rolling samples and a 12-hour bucketed warm-prefix / cold-prefill / decode token pulse in WAL-mode SQLite (`telemetry.sqlite3`).
- **Multi-Modality Role Slots, Residency Policy & Metal Memory Headroom**
  - Organizes local and remote models around **6 Role Slots** inside the unified **Models** tab: **Inference**, **Decisions**, **Vision**, and **STT** (Superfluid Native in Phase 1), plus **TTS** and **Image** (Phase 2 sidecar/adapter contract).
  - Governs local models with per-slot **`Pinned | On-Demand`** residency: pinned slots emit repeatable `--model` flags (with per-slot `--runtime <model>=<rt>` overrides), while on-demand slots and `--model-dir` folders use `--idle-timeout <sec>` alongside live `/v1/models/load` and `/v1/models/unload` controls.
  - Displays a live **Metal Memory Headroom** strip (tracking Apple Silicon unified GPU budget against resident pinned footprints) and read-only **Fleet** node placement badges whenever Fleet Head is active.
- **Unified Model Library (`Local Folders | Hub Catalog | Remote APIs`)**
  - Browse downloaded BaseRT / Hugging Face Hub catalogs (with memory-fit indicators and GGUF quant selectors) and watched local directories (`.base`, `.gguf`, symlink-resolved HF MLX snapshots) with explicit **`Assign to Role…`** chips instead of blind single-model switching.
  - Manage remote decision API profiles directly in `.secure/typesafe.json` (`0600` permissions, preserving unknown fields) alongside per-model/profile input & output per-1M token rate cards in `rates.json`.
  - Honors `BASERT_MODELS_DIR` (automatically targeting `/Volumes/Extreme SSD/3 Resources/LLLM/basecompute` when mounted, falling back to `~/Library/Caches/baseRT/models`).
- **Absorbed JEV Decision Gateway (`:8096`), Native `superfluid:<model>` Provider & Replay Cache**
  - Bundles the zero-dependency Python JEV Decision Gateway (`Resources/jev/`) directly inside `Superfluid Menu Bar.app`, mounting `~/Library/Application Support/JEV Menu Bar/` live (settings, `.secure/typesafe.json`, `rates.json`, and `analytics/requests.sqlite3`) with zero migration risk.
  - Adds a first-class **`superfluid:<model>`** local decision provider using Superfluid's OpenAI-compatible `response_format` (`json_schema`) + `logprobs` (`top_logprobs: 20`) for calibrated probabilities and confidence across `choice`, `score`, and `noul` questions.
  - Includes a content-addressed SHA-256 SQLite **Replay Cache** (`14d` default TTL, `10k` max rows, `X-JEV-No-Cache` bypass, live clear/TTL controls, and avoided cost/latency analytics in **Charts → Decisions & Cache**), optional automatic local-to-remote API fallback (`X-JEV-Fallback`), and a **single-owner `:8096` guard** that detects an external JEV gateway without colliding and offers one-click **Take Over Gateway**.
- **Inline Parameter Tuning & Runtimes Manager**
  - One-click presets (**Coding Agent** `1 lane · spec off`, **Balanced** `4 lanes`, **Cluster** `8 lanes`) plus direct controls for `--max-batch`, `--max-context` (`auto` or pinned), `--speculate`, `--kv-bits` (displaying effective `/props` KV precision when overridden to `f16` on hybrid GDN/SSM architectures), `--park`, `--pressure-high`, and `--http` host/port.
  - Displays an amber **Pending changes — Restart to apply** indicator whenever draft parameters differ from the active server.
  - Built-in **Runtimes Manager** for installing or updating `basert`, `llamacpp`, and `mlx` with live streaming output.

---

## Surfaces

### 1. Menu Bar Popover (`MenuBarPopoverView`)
Compact floating tactile card (`404pt`) anchored to the macOS menu bar wave icon:
- Sliding recessed `Monitor / Role / Params` segmented pill, circular **Theme** & **Open Studio** knobs.
- Oversized tabular hero metric (local `tok/s` or aggregate fleet `Σ tok/s`) paired with an interactive **Machine Role Totem**, inline **Inference** model pill, and outlined lifecycle status tag.
- Compact **Decisions** role pill displaying a distinct Local Superfluid vs. Remote API glyph, active target, and live replay-cache hit `%` badge, backed by a sliding **`Inference | Decisions`** quick-switch popover and quick link to `Models`.
- Recessed 6-tile telemetry strip (`RAM`, `RSS`, `KV`, `WARM`, `TTFT`, `PRESS`) with a smoothly gliding active tile and coral status dots.
- Calm compact **Fleet Link Card** (shown in Fleet Head / Join Fleet modes) with a `52pt` refractive glass micro-conduit and sliding mini-node focus strip, alongside the unified-memory sparkline, KV cliff gauge, and 12-hour Token Pulse strip.
- Dedicated **Role** view with a vertical sliding role sled (`Standalone` · `Fleet Head` · `Join Fleet`), join-key copy capsule, and one-click LAN head join pills.
- Bottom recessed OpenAI `/v1` endpoint capsule (click to copy) paired with circular Start / Drain-Stop and Restart transport knobs.

### 2. Superfluid Studio (`StudioWindowView`)
Full desktop management window (`~1080×720`) with a sliding-orb left vertical tactile icon rail, expanded HF search/pull header bar, and **five** tabs:
1. **Overview** — 3-column Bento dashboard (`Engine` with live role totem, compact **Active Roles Strip** jumping directly to any expanded slot in `Models`, live **Gateway `:8096`** health/takeover badge, compact **Metal Memory Headroom** bar, and `Pressure & Control` featuring an interactive **Circular Coral Arc Dial** toggling between KV Pool vs Cliff and Unified RAM %, automatically fleet-aware when acting as a Head).
2. **Models** — Unified model & role workspace with a top sliding **`Role Slots | Library`** switcher:
   - **Role Slots**: Live **Metal Memory Headroom** strip, global `Idle Timeout` tactile stepper, and 6 role cards (`Inference`, `Decisions`, `Vision`, `STT`, `TTS`, `Image`) with `Pinned | On-Demand` residency, Fleet node placement badges, live `Load` / `Unload` controls, and an expandable **Decisions** configuration bay (`Superfluid Local | Remote API | Legacy` mode switcher, `:8096` takeover banner, remote fallback toggle, Replay Cache toggle/TTL/Clear, and live red/blue contract **Probe**).
   - **Library**: Sliding **`Local Folders | Hub Catalog | Remote APIs`** workspace with `Assign to Role` chips, watched folder / `--model-dir` management, BaseRT & Hugging Face Hub search/pull, and `.secure/typesafe.json` + `rates.json` profile & rate-card editors.
3. **Fleet** — Role switcher (`Standalone` · `Fleet Head` · `Join Fleet`), `_superfluid-fleet._tcp` token & network-ID capsule, live **Link F** glass-conduit topology stage with interactive node totems, placement policy glider, `--fleet-pool-high` cliff control, vertical sliding node/LAN-head selection sleds, and one-click node eviction.
4. **Charts** — Top sliding **`Inference | Decisions & Cache`** toggle:
   - **Inference**: Swift `Charts` across `Live 5m`, `1h`, and `12h` for Unified Memory vs Metal pin budget, KV Pool vs Eviction Cliff, Throughput (`prefill`/`decode tok/s` & `TTFT`), and Warm Cached vs Cold Prefill vs Decoded token volume.
   - **Decisions & Cache**: Replay cache hit ratio ring & capacity, avoided USD spend, avoided latency, outcome breakdown (`cache_hit`, `complete`, `failed`), median live vs. cached latency, and recent decision outcomes.
5. **Parameters** — Complete tactile soft-UI flag editor (sliding presets, rockers, steppers, recessed fields) with live multi-model shell command preview and streaming `basert` / `llamacpp` / `mlx` runtime installer.

### 3. Reusable Tactile Design System (`designs/`)
- `designs/design.json` — Schema-validated design tokens (`Porcelain Light` & `Anodized Basalt Dark`), measured pixel evidence, component rules, and contrast metrics.
- `designs/tactile-soft-ui.css` — Drop-in CSS custom properties (`:root`, `[data-theme="dark"]`, `[data-theme="system"]`) and component primitives.
- `designs/showcase.html` — Self-contained interactive HTML/CSS reference showcase reproducing the floating popover card, 3-column Studio dashboard, circular coral arc dial, and copyable token grid.
- `designs/fleet-mocks.html` — Interactive 4-exhibit Fleet workbench demonstrating the half-height pearlescent glass conduits, machine totems, calm menu bar popover, and sliding selection sleds.

---

## Requirements

- macOS 14.0+ on Apple Silicon (`arm64`)
- Swift 6.0+ (`xcode-select --install` or Xcode)
- [`superfluid`](https://github.com/basecompute/superfluid) CLI installed (`~/.local/bin/superfluid`, `~/.superfluid/versions/current/bin/superfluid`, or `/opt/homebrew/bin/superfluid`)

## Build, Test & Install

From the repository root (or inside `menubar/`):

```bash
# 1. Run the bundled JEV Decision Gateway & Superfluid provider unit tests
python3 -m unittest menubar/Tests/jev_provider_tests.py

# 2. Run the Swift core & CLI unit test suite
swift test --package-path menubar

# 3. (Optional) Regenerate AppIcon.icns from Resources/SuperfluidWave.svg
swift menubar/scripts/generate_icon.swift

# 4. Build release binary, bundle /Applications/Superfluid Menu Bar.app (incl. Resources/jev/), codesign, and launch
menubar/scripts/install_menubar.sh
```

`install_menubar.sh` safely replaces and restarts only `Superfluid Menu Bar.app`—it never terminates an active `superfluid serve` process.

---

## Files & Runtime Paths

### Project Layout
```text
menubar/
├── Package.swift
├── Resources/
│   ├── AppIcon.icns                 # Generated macOS app icon (16px–1024px)
│   ├── Info.plist                   # LSUIElement menu bar bundle metadata
│   ├── SuperfluidWave.svg           # Standalone 42-tile vector wave mark
│   └── jev/                         # Bundled zero-dependency JEV Decision Gateway (:8096)
│       ├── jev_gateway.py           # Loopback HTTP gateway, replay cache & /api/cache/* endpoints
│       ├── jev_gateway_core.py      # Routing, superfluid:<model> & fallback orchestration
│       ├── superfluid_decisions_provider.py # Native json_schema + logprobs decision provider
│       ├── openai_decisions_provider.py
│       ├── jev_analytics.py         # SQLite replay cache & analytics store
│       └── jev_images.py
├── Sources/
│   ├── SuperfluidMenuBarCore/       # Testable core library
│   │   ├── JevStore.swift           # Live JEV App Support reader/writer & :8096 gateway client
│   │   ├── LocalModelScanner.swift  # .base, .gguf & symlinked HF MLX scanner
│   │   ├── RoleSlotModels.swift     # ModelRole, RoleAssignment, Cache/Analytics & MetalHeadroom
│   │   ├── SuperfluidCLI.swift      # GUI-safe runner, FleetTokenManager & multi-model CLI builder
│   │   ├── SuperfluidClient.swift   # HTTP/Fleet/Models client, Bonjour mDNS & SettingsStore
│   │   ├── SuperfluidModels.swift   # Configs, role slots, fleet schemas & appearance modes
│   │   ├── SuperfluidParsers.swift  # Prometheus (incl. fleet), catalog, runtime & ps parsers
│   │   ├── SystemMemorySampler.swift# Mach host_statistics64 & sysctl pressure sampler
│   │   └── TelemetryStore.swift     # WAL-mode SQLite3 time-series & 12h pulse store
│   └── SuperfluidMenuBar/           # SwiftUI + AppKit executable
│       ├── main.swift               # MenuBarExtra entrypoint & template wave icon
│       ├── FleetOpticalViews.swift  # Machine totems & pearlescent glass Link F conduits
│       ├── MenuBarPopoverView.swift # Floating tactile popover (Inference + Decisions pills)
│       ├── ModelsAndDecisionsViews.swift # Unified Models (Role Slots / Library) & Decisions Charts
│       ├── ServiceController.swift  # Adoption, fleet/JEV polling, :8096 guard & role actions
│       ├── StudioWindowView.swift   # 5-tab Superfluid Studio desktop window
│       ├── SuperfluidWaveIcon.swift # Vector wave SwiftUI Shape & NSImage renderer
│       └── TactileTheme.swift       # Porcelain / Basalt primitives, sleds & rockers
├── Tests/
│   ├── jev_provider_tests.py        # Hermetic Python tests for provider, cache & fallback
│   └── SuperfluidMenuBarTests/      # Swift unit tests for role slots, JevStore, CLI, fleet & SQLite
├── designs/
│   ├── design.json                  # Extracted tactile soft-UI token specification
│   ├── tactile-soft-ui.css          # Reusable web CSS variables & component classes
│   ├── showcase.html                # Interactive Light/Dark/System component showcase
│   └── fleet-mocks.html             # Interactive 4-exhibit Fleet & glass conduit workbench
└── scripts/
    ├── generate_icon.swift          # Vector SVG -> AppIcon.icns generator
    ├── install_menubar.sh           # Release builder, bundler, codesigner & launcher
    └── sync_upstream.sh             # Rebases menubar/ onto upstream basecompute/superfluid
```

### Local State on macOS
| Path | Purpose |
| --- | --- |
| `/Applications/Superfluid Menu Bar.app` | Installed menu bar application bundle |
| `~/Library/Application Support/Superfluid Menu Bar/settings.json` | Saved server parameters, appearance mode, and watched folders |
| `~/Library/Application Support/Superfluid Menu Bar/telemetry.sqlite3` | Rolling 48h telemetry samples and 12h token pulse buckets |
| `~/Library/Logs/Superfluid Menu Bar/superfluid-serve.log` | Captured stdout/stderr log for servers started from the menu bar |
| `~/Library/Logs/Superfluid Menu Bar/jev-gateway.log` | Captured stdout/stderr log for the bundled JEV Decision Gateway (`:8096`) |
| `~/Library/Application Support/JEV Menu Bar/` | Live shared JEV store (`settings.json`, `.secure/typesafe.json`, `rates.json`, `analytics/requests.sqlite3`) |
| `~/Library/LaunchAgents/com.tonyholovka.superfluid.menubar.plist` | Created when **Start at login** is enabled |
| `~/.superfluid/fleet/token` | Shared `0600` fleet token for encrypted Link F & LAN mDNS network isolation |
| `$BASERT_MODELS_DIR` (or `~/Library/Caches/baseRT/models`) | BaseRT `.base` model cache directory |

---

## Syncing with Upstream `basecompute/superfluid`

Because all custom files live under `menubar/` and `upstream` has push disabled (`DISABLED`), pulling new upstream Superfluid releases stays clean:

```bash
menubar/scripts/sync_upstream.sh
git push origin main --force-with-lease
```
