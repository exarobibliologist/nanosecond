# nanosecond v2 — Safe Preview & Testing Guide

This temporary repository (`exarobibliologist/nanosecond-preview`) contains all the v2 refactors, bug fixes, and 12 new commands—kept completely separate from your production `exarobibliologist/nanosecond` repo so you can experiment freely on your Linux desktop first.

---

## 1. Download & Test Without Touching `~/.bashrc` or `/etc/apt` (Zero-Risk Sandbox)

On your Linux desktop, clone this preview repo into a separate folder and test it in a **single temporary shell session**:

```bash
git clone https://github.com/exarobibliologist/nanosecond-preview.git ~/GIT/nanosecond-preview

# Open a sandboxed bash shell loaded with nanosecond v2 (exit returns to normal!)
bash --rcfile ~/GIT/nanosecond-preview/bashrc
```

Nothing on your system is modified when you use `bash --rcfile ...`! Close that shell (`exit`) and everything reverts instantly.

---

## 2. Optional: Persistent Shell-Only Install (Still Leaves `/etc/apt` Untouched)

If you want to live in the new shell commands for a few days without altering your existing `/etc/apt/sources.list` or `/etc/apt/preferences.d/`:

```bash
bash ~/GIT/nanosecond-preview/installbash.bash --no-apt
```

When you are ready to also adopt the updated hybrid Debian sources, fixed `sourcestopper` pinning (adding `stable-backports` + explicit on-demand `testing`/`unstable`/`experimental` support), and the instant APT update-count cache hook:

```bash
# Preview every change first:
bash ~/GIT/nanosecond-preview/installbash.bash --dry-run

# Apply (classic sources.list OR modern --deb822 format):
bash ~/GIT/nanosecond-preview/installbash.bash
# OR:
bash ~/GIT/nanosecond-preview/installbash.bash --deb822
```

---

## 3. Guided Feature Tour (Things to Try First!)

### Quick Health & Reference
* `nanodoctor` — Checks dependencies, verifies `/usr/bin/reset` isn't shadowed, checks APT pinning drift, and lints all 87 PS1 themes.
* `ns-help` (or `ns-help apt`, `ns-help ps1`) — Auto-generated color-grouped cheatsheet of every command.
* `bash ~/GIT/nanosecond-preview/tests/run_tests.bash` — Runs the automated regression test suite on your machine.

### PS1 & Terminal Aesthetics
* `ps1 select` — Paginated selector with `/search` filtering, `[F]zf` live preview, `[R]andom`, and active theme marker (`★`).
* `ps1 preview lcars_stardate` / `ps1 preview cyberpunk_hud_dynamic` / `ps1 preview debian_hybrid_ops` — Try the new showcase themes powered by lazy `PROMPT_COMMAND` hooks (`CURRENT_STARDATE`, git branch + dirty `*`, exit status badge, command timer, SSH/venv context).
* `ps1 create` — Guided prompt creator with border/info presets, live swatch checks, `[U]ndo`, static source-time color speed, and saves to `~/.config/nanosecond/ps1_themes/` so git stays clean.
* `swatch 256` / `swatch glyphs` / `swatch test 00F5FF 140A28` — Palette, WCAG readability contrast, and font glyph explorer.
* `lscolors_studio preview` / `lscolors_studio select` — Live `LS_COLORS` swatch viewer and paired palettes (`cyberpunk`, `lcars`, `deus_ex`).
* `colorconv '#FF00FF'` / `colorconv 0 0 0` — Unified RGB/Hex/CMYK/ANSI-256 converter (fixed precision & pure-black bugs).

### Hybrid Debian & Package Management
* `installstuff --list-profiles` and `installstuff --profile laptop --dry-run` — Batched installs from external [`packages/catalog.conf`](packages/catalog.conf), `whiptail` multi-select checklist, and machine profiles.
* `apt-branch <pkg>` — Compare a package across `stable`, `stable-backports`, `testing`, `unstable`, and `experimental`, simulate its **FrankenDebian blast radius** (flags `libc6`/`systemd` upgrades or removals), and manage scoped pins in `/etc/apt/preferences.d/pin-<pkg>`.
* `apt-audit` — Full Hybrid Debian health dashboard (suites, holds, residual `rc` configs, kernel reboot check).
* `apt-snapshot create before-test` then `apt-snapshot diff` — Snapshot exact dpkg versions & `/etc/apt/` before risky upgrades.
* `rebash` — Working `APT History`, modern `/etc/apt/keyrings/` importer (Debian 13+ compatible), `preferences.d` file picker, and `fzf`-backed purge with dry-run simulation.

### USB, Hardware, Notes & Daily Shortcuts
* `makeusb` — Space-safe `lsblk` JSON USB picker (root OS disk excluded!), exFAT/FAT32/EXT4/NTFS, MBR/GPT, volume labels, ISO SHA256 verification, safe eject, and `.img.zst` USB imaging.
* `unlockdrive` — Auto-detects NTFS partitions, repairs via `ntfsfix -d`, and offers one-key `udisksctl` remount.
* `drivehealth` — SMART & NVMe disk health table with temps, hours, wear/sectors, and short self-test trigger.
* `spacehog --scan` — Audits APT cache, journald, thumbnails, and `>100MB` files before interactive cleanup.
* `grimoire` / `grimoire netselect` / `grimoire add` — Interactive fuzzy-searchable reader for your 2,196-line `Grimoire`.
* `quickbak <file>` / `quickbak --diff <file>` / `quickbak --restore <file>` — Instant timestamped backups with auto-`sudo`.
* `portkill [port]` — Modern `ss -tulnp` listener inspector and safe killer.
* `extract` (tarbomb shield!), `lsb /var/log`, `ducolor /var`, `make_it_so`, `fighead --title "Hello"`.

---

## 4. Merging Into Your Main `nanosecond` Repo Once Happy

Once you've tested everything and like how it feels on your desktop:

```bash
cd ~/GIT/nanosecond
git remote add preview https://github.com/exarobibliologist/nanosecond-preview.git
git fetch preview
git merge preview/master
git push origin master
```

After merging, you can safely delete `exarobibliologist/nanosecond-preview` on GitHub.
