# psa-update — Homebrew tap and winget package

This repository only packages **[psa-update](https://github.com/zeld/psa-update)** for
[Homebrew](https://brew.sh/) on macOS and Linux, and for
[winget](https://learn.microsoft.com/windows/package-manager/) on Windows.

psa-update is created and maintained by **[zeld](https://github.com/zeld)**. All credit
for the tool goes to them. For documentation, usage, bug reports and questions about
psa-update itself, please use the [upstream repository](https://github.com/zeld/psa-update).

This repository contains no code of the tool itself: the Homebrew formula and the winget
package install the official, prebuilt binaries published on the
[psa-update releases page](https://github.com/zeld/psa-update/releases).

## Install

### macOS and Linux (Homebrew)

```shell
brew install ShaneCoufreur/psa-update/psa-update
```

On Linux, Homebrew requires a C compiler even though this formula installs a prebuilt binary
(see [Homebrew on Linux requirements](https://docs.brew.sh/Homebrew-on-Linux#requirements)).
If `brew install` stops with "No developer tools installed", install them first, e.g. on
Debian/Ubuntu: `sudo apt-get install build-essential`.

Upgrade and uninstall:

```shell
brew upgrade psa-update
brew uninstall psa-update
brew untap ShaneCoufreur/psa-update
```

### Windows (winget)

```shell
winget install zeld.psa-update
```

Upgrade and uninstall:

```shell
winget upgrade zeld.psa-update
winget uninstall zeld.psa-update
```

winget installs the Microsoft Visual C++ Redistributable as a dependency when it is missing.

## Supported platforms

| Platform                     | Supported |
|------------------------------|-----------|
| macOS, Apple Silicon (ARM64) | ✅ Homebrew |
| macOS, Intel (x86-64)        | ⚠️ Homebrew, existing installs only: Homebrew's installer no longer supports Intel Macs ([Tier 3](https://docs.brew.sh/Support-Tiers)) |
| Linux, x86-64                | ✅ Homebrew, with glibc 2.38 or newer (e.g. Ubuntu 24.04+, Debian 13+, Fedora 39+) and OpenSSL 3 |
| Linux, ARM                   | ❌ no upstream binary |
| Windows, x86-64              | ✅ winget |
| Windows, ARM64               | ⚠️ winget, via x64 emulation on Windows 11 (no native upstream build) |

**WSL:** the Linux formula works in WSL2 (Ubuntu 24.04 or newer), but on Windows use winget:
it runs natively and detects USB drives directly.

Homebrew only offers the latest psa-update release. winget usually keeps some earlier
versions as well (`winget install zeld.psa-update --version <version>`). Any version can be
downloaded from the [releases page](https://github.com/zeld/psa-update/releases).

## How updates work

**Homebrew:** a scheduled GitHub Actions workflow (`update`) checks daily for a new
psa-update release. When one is found, it updates the formula, installs and tests it on
macOS (ARM and Intel) and Linux, and only publishes the update when all of them pass.

**winget:** a second scheduled workflow (`winget`) opens a pull request for each new
release in Microsoft's [winget-pkgs](https://github.com/microsoft/winget-pkgs) repository,
using [komac](https://github.com/russellbanks/Komac). The new version becomes available in
winget once Microsoft's validation passes and the pull request is merged, which can take
a day or more.

Problems with the packaging itself can be reported in this repository's issues.

## Maintenance

- GitHub disables scheduled workflows after 60 days without repository activity. The weekly
  `keepalive` workflow re-enables them through the API to prevent that. If they are disabled
  anyway, re-enable `keepalive`, `update` and `winget` in the Actions tab.
- The `winget` workflow needs a repository secret `WINGET_TOKEN`: a classic personal access
  token with only the `public_repo` scope (do not add `workflow`: it also grants full `repo`
  access, including private repositories). If komac ever fails to sync the fork, use "Sync fork" on GitHub.
  komac submits from a winget-pkgs fork of the token's account and creates it if missing.
- komac is pinned in `.github/workflows/winget.yml` (`KOMAC_VERSION`, `KOMAC_SHA256`). Bump it
  only when the workflow fails on komac itself.
- If Microsoft closes a winget pull request without merging, the workflow does not open a new
  one. Check why it was closed, then run the `winget` workflow manually with `force`.

## Licence

psa-update is released under the [Unlicense](https://github.com/zeld/psa-update/blob/main/LICENCE.md);
this repository uses the same licence.
