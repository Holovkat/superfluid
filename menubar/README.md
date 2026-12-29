# Superfluid Menu Bar (`SuperfluidMenuBar`)

Native macOS menu bar app and Studio window for managing and monitoring local `superfluid serve` instances on Apple Silicon.

## Key Capabilities
- **Safe Server Adoption:** Automatically detects and adopts an already-running `superfluid serve` process on startup (via `ps`, `/health`, `/props`, `/slots`, and `/metrics`) without restarting it. Quitting the menu bar app leaves the server running unless you explicitly click **Stop & Quit**.
- **Live Menu Bar Telemetry:** 2-second sampling of macOS Unified Memory (`host_statistics64` + `kern.memorystatus_vm_pressure_level`), `superfluid-workerd` RSS, KV Pool occupancy vs the `--pressure-high` eviction cliff, live prefill/decode tok/s & TTFT, and a 12-hour SQLite-backed token pulse strip (`~/Library/Application Support/Superfluid Menu Bar/telemetry.sqlite3`).
- **Superfluid Studio (`NSWindow`):**
  1. **Monitor & Charts:** Swift `Charts` for Unified Memory & Pressure, KV Pool vs Eviction Cliff, Throughput & TTFT, and Warm Prefix vs Cold Prefill vs Decoded Token Activity (`Live 5m`, `1h`, `12h`).
  2. **Hub Models & Downloads:** Installed Hub models, searchable/filterable catalog (`superfluid models --json`), Metal memory-fit badges, and custom Hugging Face / Model ID pull & serve.
  3. **Local Folders & Files:** Smart scanner for `.base`, `.gguf`, and MLX directories (including symlink-resolved Hugging Face cache snapshots), `NSOpenPanel` folder/file pickers, and one-click **Serve Model** / **Serve Folder (`--model-dir`)**.
  4. **Parameters & Runtimes:** Full CLI parameter editor with live shell preview, plus Runtimes Manager (`basert`, `llamacpp`, `mlx`) with streaming install logs.

## Build, Test & Install
```bash
swift test --package-path /Volumes/Seagate/workspace/Superfluid/menubar
chmod +x /Volumes/Seagate/workspace/Superfluid/menubar/scripts/install_menubar.sh
/Volumes/Seagate/workspace/Superfluid/menubar/scripts/install_menubar.sh
```
