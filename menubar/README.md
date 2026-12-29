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
  - Detects and adopts an already-running `superfluid serve` instance on startup by inspecting `ps` flags alongside `/health`, `/props`, `/slots`, and `/metrics`.
  - **Quit Menu Bar** exits only the menu bar UI and leaves `superfluid serve` running; **Stop (Drain)** (`superfluid stop --drain --pid`), **Restart**, **Force Stop**, and **Stop & Quit** control the server explicitly.
- **Tactile Soft-Extruded UI (`Light` · `Dark` · `Auto`)**
  - **Porcelain Light** (`#E3E8EC` surfaces, `#DCE0E9` true inner-shadow wells) and **Anodized Basalt Dark** (`#1F2228` surfaces, `#15171B` inner-shadow wells) paired with high-contrast obsidian controls and signal coral-vermilion accents.
  - Retina macOS template menu bar icon and `AppIcon.icns` rendered directly from the 42-tile official Superfluid vector wave (`Resources/SuperfluidWave.svg`).
- **Real-Time Memory Pressure, KV Cliff & Throughput Telemetry**
  - Samples macOS unified memory every 2 seconds in-process via Mach `host_statistics64` and `kern.memorystatus_vm_pressure_level` (`Normal` / `Warn` / `Critical`), alongside `superfluid-workerd` RSS and `superfluid_os_pressure_events_total`.
  - Tracks KV pool occupancy against the configurable `--pressure-high` (**`85%` prefix-eviction cliff**) so single-agent coding sessions (e.g. Factory Droid, Claude Code, Codex, Pi) can compact before hitting cold re-prefills.
  - Persists 48 hours of rolling samples and a 12-hour bucketed warm-prefix / cold-prefill / decode token pulse in WAL-mode SQLite (`telemetry.sqlite3`).
- **Model Switching, Hub Downloads & External Drive Support**
  - Switch between downloaded Hub models (`superfluid models --json`), browse/filter the 72-model BaseRT Hub catalog with Apple Silicon memory-fit badges, or pull any Hugging Face specifier (`org/model[:tag]`) with live `% / GB / MB/s / ETA` progress streaming.
  - Watch arbitrary local model directories via `NSOpenPanel` (`.base` bundles, `.gguf` weights, and symlink-resolved Hugging Face MLX snapshots, skipping exFAT `._*` AppleDouble sidecars), or serve an entire folder with `--model-dir`.
  - Honors `BASERT_MODELS_DIR` (automatically targeting `/Volumes/Extreme SSD/3 Resources/LLLM/basecompute` when mounted, falling back to `~/Library/Caches/baseRT/models`).
- **Inline Parameter Tuning & Runtimes Manager**
  - One-click presets (**Coding Agent** `1 lane · spec off`, **Balanced** `4 lanes`, **Cluster** `8 lanes`) plus direct controls for `--max-batch`, `--max-context` (`auto` or pinned), `--speculate`, `--kv-bits` (displaying effective `/props` KV precision when overridden to `f16` on hybrid GDN/SSM architectures), `--park`, `--pressure-high`, and `--http` host/port.
  - Displays an amber **Pending changes — Restart to apply** indicator whenever draft parameters differ from the active server.
  - Built-in **Runtimes Manager** for installing or updating `basert`, `llamacpp`, and `mlx` with live streaming output.

---

## Surfaces

### 1. Menu Bar Popover (`MenuBarPopoverView`)
Compact floating tactile card anchored to the macOS menu bar wave icon:
- Recessed `Monitor / Params` segmented pill, circular **Theme** & **Open Studio** knobs.
- Oversized tabular hero metric + inline **Model Switcher** and outlined lifecycle status tag.
- Recessed 6-tile telemetry strip (`RAM`, `RSS`, `KV`, `WARM`, `TTFT`, `PRESS`) with coral status dots and an elevated active tile.
- Recessed unified-memory sparkline, KV `85%` cliff gauge, and 12-hour Token Pulse strip.
- Bottom recessed OpenAI `/v1` endpoint capsule (click to copy) paired with circular Start / Drain-Stop and Restart transport knobs.

### 2. Superfluid Studio (`StudioWindowView`)
Full desktop management window (`~1080×720`) with a left vertical tactile icon rail, expanded HF search/pull header bar, and five tabs:
1. **Overview** — 3-column Bento dashboard (`Engine`, `Models & Config`, and `Pressure & Control` featuring an interactive **Circular Coral Arc Dial** toggling between KV Pool vs `85%` Cliff and Unified RAM %).
2. **Charts** — Swift `Charts` across `Live 5m`, `1h`, and `12h` for Unified Memory vs Metal pin budget, KV Pool vs Eviction Cliff, Throughput (`prefill`/`decode tok/s` & `TTFT`), and Warm Cached vs Cold Prefill vs Decoded token volume.
3. **Catalog** — Installed Hub models, searchable/filterable Hub catalog, Metal memory-fit indicators, and custom Hugging Face pull bar.
4. **Folders** — Watched folders list, `Add Folder…` / `Pick Model File…`, recursive `.base` / `.gguf` / MLX scanner, and `--model-dir` serving.
5. **Params & Runtimes** — Complete flag editor with live shell command preview and streaming `basert` / `llamacpp` / `mlx` runtime installer.

### 3. Reusable Tactile Design System (`designs/`)
- `designs/design.json` — Schema-validated design tokens (`Porcelain Light` & `Anodized Basalt Dark`), measured pixel evidence, component rules, and contrast metrics.
- `designs/tactile-soft-ui.css` — Drop-in CSS custom properties (`:root`, `[data-theme="dark"]`, `[data-theme="system"]`) and component primitives.
- `designs/showcase.html` — Self-contained interactive HTML/CSS reference showcase reproducing the floating popover card, 3-column Studio dashboard, circular coral arc dial, and copyable token grid.

---

## Requirements

- macOS 14.0+ on Apple Silicon (`arm64`)
- Swift 6.0+ (`xcode-select --install` or Xcode)
- [`superfluid`](https://github.com/basecompute/superfluid) CLI installed (`~/.local/bin/superfluid`, `~/.superfluid/versions/current/bin/superfluid`, or `/opt/homebrew/bin/superfluid`)

## Build, Test & Install

From the repository root (or inside `menubar/`):

```bash
# 1. Run the unit test suite
swift test --package-path menubar

# 2. (Optional) Regenerate AppIcon.icns from Resources/SuperfluidWave.svg
swift menubar/scripts/generate_icon.swift

# 3. Build release binary, bundle /Applications/Superfluid Menu Bar.app, codesign, and launch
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
│   └── SuperfluidWave.svg           # Standalone 42-tile vector wave mark
├── Sources/
│   ├── SuperfluidMenuBarCore/       # Testable core library
│   │   ├── LocalModelScanner.swift  # .base, .gguf & symlinked HF MLX scanner
│   │   ├── SuperfluidCLI.swift      # GUI-safe PATH/BASERT_MODELS_DIR runner & CLI builder
│   │   ├── SuperfluidClient.swift   # HTTP client, SettingsStore & LaunchAgent manager
│   │   ├── SuperfluidModels.swift   # Configs, presets, API schemas & appearance modes
│   │   ├── SuperfluidParsers.swift  # Prometheus, catalog, runtime, ps & pull parsers
│   │   ├── SystemMemorySampler.swift# Mach host_statistics64 & sysctl pressure sampler
│   │   └── TelemetryStore.swift     # WAL-mode SQLite3 time-series & 12h pulse store
│   └── SuperfluidMenuBar/           # SwiftUI + AppKit executable
│       ├── main.swift               # MenuBarExtra entrypoint & template wave icon
│       ├── MenuBarPopoverView.swift # Floating tactile popover card
│       ├── ServiceController.swift  # Adoption, lifecycle, polling & NSWindow management
│       ├── StudioWindowView.swift   # 5-tab Superfluid Studio desktop window
│       ├── SuperfluidWaveIcon.swift # Vector wave SwiftUI Shape & NSImage renderer
│       └── TactileTheme.swift       # Porcelain Light / Basalt Dark tactile primitives
├── Tests/
│   └── SuperfluidMenuBarTests/      # Unit tests for parsers, CLI, scanner, settings & SQLite
├── designs/
│   ├── design.json                  # Extracted tactile soft-UI token specification
│   ├── tactile-soft-ui.css          # Reusable web CSS variables & component classes
│   └── showcase.html                # Interactive Light/Dark/System component showcase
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
| `~/Library/LaunchAgents/com.tonyholovka.superfluid.menubar.plist` | Created when **Start at login** is enabled |
| `$BASERT_MODELS_DIR` (or `~/Library/Caches/baseRT/models`) | BaseRT `.base` model cache directory |

---

## Syncing with Upstream `basecompute/superfluid`

Because all custom files live under `menubar/` and `upstream` has push disabled (`DISABLED`), pulling new upstream Superfluid releases stays clean:

```bash
menubar/scripts/sync_upstream.sh
git push origin main --force-with-lease
```
