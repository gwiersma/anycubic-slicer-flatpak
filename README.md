# Anycubic Slicer Next as a Flatpak

Anycubic only ships Slicer Next for Linux as a `.deb` for Ubuntu 24.04. This repo repackages that
official `.deb` as a Flatpak, so it runs on Fedora, openSUSE, Arch, Silverblue/Bazzite, SteamOS and
any other distro with Flatpak.

- Source: Anycubic's apt repository (`cdn-platform-slicer.anycubicloud.com`). The SHA256 from the
  package index is always verified.
- Runtime: `org.gnome.Platform//50`, which provides WebKitGTK 4.1, GStreamer and libsoup3, all
  required by the slicer.
- App ID: `com.anycubic.SlicerNext`
- A GitHub Actions pipeline checks for a new version every Monday. If there is one, it builds a new
  `.flatpak` and publishes it under [Releases](../../releases).

> This is an unofficial repackaging. The software itself belongs to Anycubic and is covered by
> their license (see `LICENSE.txt` in the package).

## Installing on Fedora

Fedora Workstation ships with Flatpak. Make sure Flathub is enabled, since the GNOME runtime comes
from there:

```bash
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

### Option A: prebuilt bundle from Releases (recommended)

1. Download `AnycubicSlicerNext-<version>-x86_64.flatpak` from the Releases page.
2. Install it (the runtime is pulled from Flathub automatically):

   ```bash
   flatpak install --user ./AnycubicSlicerNext-*-x86_64.flatpak
   ```

3. Launch the slicer from the app menu ("Anycubic Slicer Next"), or with:

   ```bash
   flatpak run com.anycubic.SlicerNext
   ```

**Updating:** install the new bundle the same way. It replaces the old version and keeps your
settings.

### Option B: build it yourself

All you need is `flatpak`, `curl`, `binutils` (for `ar`) and `gcc`. On Fedora:

```bash
sudo dnf install flatpak curl binutils gcc
git clone https://github.com/gwiersma/anycubic-slicer-flatpak.git
cd anycubic-slicer-flatpak
./build.sh
```

The script fetches the latest `.deb`, builds the Flatpak into a local repo (`./repo`) and installs
it with `--user` through the `anycubic-local` remote. To update, just run `./build.sh` again.

| Option         | Effect                                                      |
|----------------|-------------------------------------------------------------|
| `--bundle`     | also creates `dist/AnycubicSlicerNext-<version>-x86_64.flatpak` |
| `--no-install` | build only, don't install (used in CI)                      |
| `--check`      | only print the latest version available from Anycubic      |

### Option C: updates via `flatpak update` (like apt)

A daily systemd user timer fetches the latest GitHub release (using `gh`) and imports it into a
local Flatpak repo, the `anycubic-local` remote. New versions then arrive with a regular
`flatpak update`, and GNOME Software shows them too.

One-time setup (requires `gh auth login`):

```bash
git clone https://github.com/gwiersma/anycubic-slicer-flatpak.git
cd anycubic-slicer-flatpak
./local/sync-repo.sh                 # fetch the first release + add the remote
flatpak install --user anycubic-local com.anycubic.SlicerNext
./local/install-timer.sh             # enable the daily sync
```

After that, this is all you need:

```bash
flatpak update
```

You can also sync right away with `./local/sync-repo.sh` or
`systemctl --user start anycubic-sync.service`. Check the logs with
`journalctl --user -u anycubic-sync`.

> The clone can live anywhere. If you move it, rerun `./local/sync-repo.sh` and
> `./local/install-timer.sh` so the remote and the timer point to the new location.

## Updating

Updates happen in three automatic steps. All you have to do is run `flatpak update`.

```
Anycubic CDN ──(1) weekly──▶ GitHub release ──(2) daily──▶ local Flatpak repo ──(3) flatpak update──▶ installed app
```

1. **GitHub pipeline, every Monday at 06:00 UTC.** Reads Anycubic's apt index. If there is a newer
   version than the latest release, it downloads the `.deb`, verifies the SHA256, builds the
   Flatpak and publishes it as release `v<version>` on this repo. Otherwise it stops right away.
2. **Timer on your machine, daily (`anycubic-sync.timer`).** Runs `local/sync-repo.sh`, which uses
   `gh` to check the latest release. If it's new, it downloads the `.flatpak`, verifies the
   checksum, imports it into `./repo` (the `anycubic-local` remote) and shows a notification.
3. **You:** `flatpak update` (or GNOME Software). Your settings in
   `~/.var/app/com.anycubic.SlicerNext/` are kept.

**Speeding things up manually**, if you don't want to wait until Monday:

```bash
gh workflow run build.yml -R gwiersma/anycubic-slicer-flatpak   # build now (~5 min, needs write access)
./local/sync-repo.sh                                            # fetch now (from the clone)
flatpak update
```

**Checking status:**

```bash
systemctl --user list-timers anycubic-sync.timer   # when the next check runs
journalctl --user -u anycubic-sync                  # what the sync did
gh run list -R gwiersma/anycubic-slicer-flatpak     # pipeline runs
```

**What can go wrong:**

- **Pipeline:** if Anycubic changes the structure of the `.deb`, or a new version needs a runtime
  other than GNOME 50, the build fails. GitHub emails the repo owner about the failed run.
- **Sync:** the sync uses your `gh` login. If it expires, the sync fails silently; you'll only see
  it in `journalctl --user -u anycubic-sync`. Running `gh auth login` again fixes it.

## Where are my files?

| What                    | Location                                                        |
|-------------------------|-----------------------------------------------------------------|
| Settings/profiles       | `~/.var/app/com.anycubic.SlicerNext/config/AnycubicSlicerNext/` |
| Log files               | `…/config/AnycubicSlicerNext/log/`                              |
| Opening/saving models   | anywhere in your home directory, plus USB drives under `/run/media` |

To migrate settings from a previous native install (`~/.config/AnycubicSlicerNext`):

```bash
mkdir -p ~/.var/app/com.anycubic.SlicerNext/config
cp -r ~/.config/AnycubicSlicerNext ~/.var/app/com.anycubic.SlicerNext/config/
```

## Permissions

The app gets access to the network (cloud and printers on the LAN), the GPU (`/dev/dri`),
X11/XWayland, sound, your home directory, removable media, notifications and the keyring (for
login). To restrict that, use Flatseal or, for example:

```bash
flatpak override --user --nofilesystem=home --filesystem=xdg-documents com.anycubic.SlicerNext
```

## How it works

`build.sh`:

1. Reads `dists/noble/main/binary-amd64/Packages` from Anycubic's apt repo and extracts the
   version, filename and SHA256.
2. Downloads the `.deb`, verifies the checksum and unpacks it.
3. Puts the binary in `/app/usr/bin` and the resources in `/app/resources`, because the binary looks
   for its resources in `<bin>/../../resources`. The bundled `.so` libraries go to `/app/lib`.
4. Compiles `src/acnext-workbench-fix.c` and loads it via `LD_PRELOAD`. This fixes the blank
   Workbench tab: Anycubic's `pages://` scheme handler doesn't set a content type, so WebKitGTK
   refuses the page. The fix comes from the AUR package `anycubicslicernext-bin`
   (Martin Fritzsche, 0BSD).
5. Launches via X11 (`GDK_BACKEND=x11`). The wxWidgets/OpenGL viewport is more reliable there than
   under native Wayland.

## Pipeline

`.github/workflows/build.yml` runs every Monday at 06:00 UTC. It can also be started manually via
*Actions → Build Flatpak → Run workflow* (with `force` to rebuild an existing version).

1. **check**: `./build.sh --check` prints the latest version. If release `v<version>` already
   exists, the pipeline stops.
2. **build**: installs Flatpak and the GNOME 50 runtime/SDK, runs
   `./build.sh --bundle --no-install` and creates a GitHub Release with the `.flatpak` and its
   `.sha256`.

## Troubleshooting

- **Black or empty 3D view:** try `flatpak run --env=LIBGL_ALWAYS_SOFTWARE=1 com.anycubic.SlicerNext`
  to see whether the GPU driver is to blame.
- **Workbench tab stays blank:** launch with `--env=ACNEXT_FIX_DEBUG=1` and check that
  `[acnext-workbench-fix]` lines show up in the terminal.
- **Login doesn't open a browser or never returns:** the app registers the `acnext://` handler.
  Log out and back in once after installing the Flatpak so the desktop database is refreshed.
