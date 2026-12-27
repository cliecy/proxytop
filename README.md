# proxytop

[![CI](https://github.com/cliecy/proxytop/actions/workflows/ci.yml/badge.svg)](https://github.com/cliecy/proxytop/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

`proxytop` is a macOS terminal dashboard for answering whether each application is using a local proxy, VPN/TUN, overlay network, or physical interface.

It correlates system HTTP/HTTPS/SOCKS settings, local listeners, configured VPN services, active `utun` devices, DNS scopes, ZeroTier `feth` devices, routes, and per-process `nettop` connections. It does not inspect TLS payloads or modify proxy settings.

## Requirements

- macOS on Apple Silicon (arm64), currently tested against macOS 27
- Bun 1.3 or newer

## Install

Via Homebrew ([cliecy/homebrew-tap](https://github.com/cliecy/homebrew-tap)):

```bash
brew install cliecy/tap/proxytop
proxytop
```

Or download the arm64 archive from [GitHub Releases](https://github.com/cliecy/proxytop/releases).

Run from source:

```bash
bun install
bun run start
```

Optional Apple pktap metadata capture:

```bash
proxytop --privileged
```

Only the fixed `tcpdump` child process receives elevated privileges. It is launched with sudo's no-timestamp-update mode and drops back to the invoking user after opening the capture interface. It excludes common plaintext DNS ports and limits each in-memory capture to the first 64 bytes. `proxytop` retains only process, PID, interface, direction, and counters; raw packet lines and payloads are not saved to disk. This is a diagnostic packet counter only: pktap evidence is not joined into `FlowStore` and does not change application path verdicts. The menu bar app does not request sudo or enable this CLI-only diagnostic mode. The privileged `tcpdump` process still temporarily sees packet headers and potentially a few application bytes, so use this mode only when needed.

## Menu Bar App

A native macOS menu bar app (SwiftUI shell + the same Bun engine) is available on every release.

### Install

```bash
# download Proxytop-<version>.dmg from the release, or via Homebrew (cask in cliecy/tap):
brew tap cliecy/tap
brew install --cask cliecy/tap/proxytop-app
```

Releases use a dedicated self-signed certificate for the app, embedded daemon and CLI. If macOS cannot verify the developer, check the download and follow [Apple’s first-launch instructions](https://support.apple.com/en-us/102445) only if you trust the source. The self-signed release has no Apple notarization.

### Build from source

```bash
scripts/build-app.sh
open build/Proxytop.app
```

The app embeds the engine as a daemon (`proxytop daemon --supervised`) communicating over a private Unix socket at `~/Library/Application Support/Proxytop/engine.sock`. No TCP port is opened and requests require a per-launch bearer token.

### Release pipeline

```bash
scripts/build-app.sh        # engine + Swift shell -> Proxytop.app (ad-hoc signed locally)
scripts/package-dmg.sh      # -> Proxytop-<version>.dmg (+ notarization with PROXYTOP_NOTARY_*)
```

In `.github/workflows/release.yml`, the CLI archive is signed with the pinned self-signed identity (`MACOS_RELEASE_P12` / `MACOS_RELEASE_PASSWORD` via `.github/import-macos-key.sh`). The menu bar app signs with a Developer ID certificate if `PROXYTOP_CERT_B64` / `PROXYTOP_CERT_PASSWORD` are configured; otherwise it falls back to the same pinned self-signed identity (without Apple notarization). DMG notarization runs when the following repository secrets are configured:

- `PROXYTOP_NOTARY_KEY_ID` / `PROXYTOP_NOTARY_KEY_ISSUER_ID` / `PROXYTOP_NOTARY_KEY_B64` — App Store Connect API key (or `PROXYTOP_APPLE_ID` / `PROXYTOP_APPLE_PASSWORD` / `PROXYTOP_APPLE_TEAM_ID`)

The Homebrew cask (`proxytop-app`) lives in the [cliecy/tap](https://github.com/cliecy/homebrew-tap) tap and is updated automatically on each release.

On macOS 26 and later, the app must be enabled under System Settings → Menu Bar before its status bar icon appears.

## Diagnostics

```bash
proxytop doctor
proxytop check git
proxytop check git https://github.com/owner/repository.git
proxytop check ssh github.com
proxytop check url https://example.com
proxytop check dns example.com
proxytop inspect opencode
```

`inspect` passively observes existing traffic for four seconds. Network probes only run when a `check` command is invoked.

## Offline Country Data

Country lookup is disabled until its offline database is explicitly installed:

```bash
proxytop geo update
proxytop geo status
```

The update downloads the `server-country` database used by `ip-location-api` into a private fixed cache directory. Its updater is launched directly with an argument array rather than through the dependency's shell-building wrapper. Normal monitoring performs local lookups and does not send observed destination IPs to a geolocation service. The displayed **target country** is the remote/destination IP allocation country. The **node country** is inferred from a connected VPN server address or a proxy engine's outer hop when available. Neither is a guaranteed VPN exit location or exact physical location.

## Clash-Compatible Controller

`proxytop` automatically connects when a known Clash/Mihomo process owns a standard loopback controller port (`9090` or `9097`). A custom controller can be supplied without storing its secret:

```bash
export PROXYTOP_CLASH_CONTROLLER=http://127.0.0.1:9090
read -s PROXYTOP_CLASH_SECRET
export PROXYTOP_CLASH_SECRET
proxytop
```

When a secret is present, an explicit HTTPS controller URL is required. For a local controller, use a literal loopback IP; proxytop verifies the exact listener PID, user, process, IP, and port before every request and stops if ownership changes. Controller requests use direct sockets and never ambient HTTP proxies. The secret is removed from the environment before system collectors and diagnostics spawn child processes. Secret-free loopback controllers may still use HTTP.

When available, the Apps view associates controller connections by source IP, port, transport, and process, then adds the exact destination hostname, rule, and proxy chain. Without a controller, macOS can still prove the local proxy port or TUN owner but cannot reliably recover the selected node or rule. Hiddify builds that expose a Clash-compatible API can use the same settings.

## Keys

Default mode is simple: only the app coverage list (status / via / exit).

- `a`: toggle advanced mode (topology, flows, diagnostics, collectors)
- `1`: application coverage
- `2`: topology (advanced) or settings (simple)
- `3`: raw connection evidence (advanced)
- `4`: diagnostics and uncertainty (advanced)
- `5`: settings
- `l`: switch between English and Chinese
- `/`: filter by application or endpoint
- `j`, `k`, or arrow keys: select or scroll
- `s`: sort by speed, process, or path
- `p` or Space: pause rendering
- `q`: quit

The menu bar app mirrors this: Apps is the default signal view; enable **Advanced mode** in Settings to show the Status tab and full evidence. The choice is stored in `~/.config/proxytop/config.json` as `advancedMode`.

## Path Labels

- `PROXY`: application connected to a known local proxy listener
- `TUN`: application traffic uses the active VPN-backed tunnel
- `DIRECT`: application traffic uses a physical interface without an observed local proxy hop
- `BYPASS`: a Clash/Mihomo-compatible controller explicitly selected its `DIRECT` path
- `OUTBOUND`: proxy engine traffic leaving through a physical interface
- `OVERLAY`: traffic on an attributed overlay such as ZeroTier
- `LAN`: loopback, private, link-local, or local traffic
- `UNKNOWN`: insufficient evidence to make a reliable claim

Application verdicts:

- `PROXIED`: an explicit local proxy hop, attributed VPN/TUN path, or non-direct controller chain was observed
- `DIRECT`: a physical-interface connection with no local proxy hop or controller decision was observed
- `BYPASSED`: a compatible controller captured the connection but explicitly selected `DIRECT`
- `MIXED`: the application currently has more than one route class, such as proxy plus direct or bypassed traffic
- `OVERLAY`: the application is using an attributed overlay such as ZeroTier
- `ENGINE`: the process is a proxy/VPN engine creating outer connections
- `UNKNOWN`: evidence is insufficient for a reliable claim

## Proxy Ownership And Coverage

The Apps view reports both the verdict and the observed control mechanism. It can identify a system proxy, a local listener, a VPN/TUN interface, an overlay, a proxy-engine outer connection, or a physical/VM bridge direct path. The diagnostics view also lists active proxy engines and why each one was detected: known client name, system-proxy port, common proxy port, VPN service, or local-listener-plus-outbound behavior.

`DIRECT` is intentional evidence: the process used a physical, bridge, or VM egress without an observed local proxy hop or controller decision. `BYPASSED` is different: a Clash/Mihomo-compatible controller observed the connection and explicitly chose its `DIRECT` policy. `MIXED` means the same process has more than one route class and should be investigated. For virtual machines and containers, macOS can identify the host-side VM/bridge connection, but not the individual process inside the guest; configure the guest's proxy when its host-side connection is direct.

The Settings view contains a built-in README for users who are not familiar with networking terminology. It explains verdicts such as `PROXIED`, `DIRECT`, `BYPASSED`, and `MIXED`, path labels such as `PROXY`, `TUN`, and `OVERLAY`, and why some destinations are shown as hidden or unknown. Press `l` there to switch the guide between English and Chinese.

The selected language is saved persistently in `~/.config/proxytop/config.json` (or `$XDG_CONFIG_HOME/proxytop/config.json` when `XDG_CONFIG_HOME` is set). Missing or invalid settings default to English.

`DIRECT` does not automatically mean a leak. Some applications and destinations intentionally avoid a proxy. When a Clash/Mihomo-compatible controller explicitly reports a `DIRECT` decision, proxytop labels it `BYPASSED` and shows the exact rule when available. For other local HTTP/SOCKS proxies and packet tunnels, macOS does not expose a reliable application-to-final-node join, so proxytop reports the proven local port or TUN owner and marks the final destination/country as hidden instead of guessing. Shadowrocket has no equivalent stable public Controller API.

The header's `WAN observed` rate counts only physical-interface direct and proxy-engine outer sockets. It intentionally excludes loopback proxy copies and TUN copies to avoid double counting the same traffic.
