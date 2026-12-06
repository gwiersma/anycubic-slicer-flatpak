# Anycubic Slicer Next als Flatpak

Anycubic levert Slicer Next voor Linux alleen als `.deb` voor Ubuntu 24.04. Deze repo pakt die
officiële `.deb` om tot een Flatpak, zodat hij draait op Fedora, openSUSE, Arch, Silverblue/Bazzite,
SteamOS en elke andere distro met Flatpak.

- Bron: de apt-repository van Anycubic (`cdn-platform-slicer.anycubicloud.com`). De SHA256 uit de
  pakketindex wordt altijd gecontroleerd.
- Runtime: `org.gnome.Platform//50`. Die levert WebKitGTK 4.1, GStreamer en libsoup3, die de slicer
  nodig heeft.
- App-ID: `com.anycubic.SlicerNext`
- Een GitHub Actions-pipeline kijkt elke maandag of er een nieuwe versie is. Is die er, dan bouwt hij
  een nieuwe `.flatpak` en zet die bij de [Releases](../../releases).

> Dit is een onofficiële herverpakking. De software zelf is van Anycubic en valt onder hun licentie
> (zie `LICENSE.txt` in het pakket).

## Installeren op Fedora

Op Fedora Workstation is Flatpak al geïnstalleerd. Zorg dat Flathub aanstaat, want de GNOME-runtime
komt daarvandaan:

```bash
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

### Optie A: kant-en-klare bundle uit Releases (aanbevolen)

1. Download `AnycubicSlicerNext-<versie>-x86_64.flatpak` van de Releases-pagina.
2. Installeer hem (de runtime wordt automatisch van Flathub gehaald):

   ```bash
   flatpak install --user ./AnycubicSlicerNext-*-x86_64.flatpak
   ```

3. Start de slicer via het app-menu ("Anycubic Slicer Next"), of met:

   ```bash
   flatpak run com.anycubic.SlicerNext
   ```

**Updaten:** installeer de nieuwe bundle op dezelfde manier. De oude versie wordt dan vervangen en
je instellingen blijven bewaard.

### Optie B: zelf bouwen

Daarvoor heb je alleen `flatpak`, `curl`, `binutils` (voor `ar`) en `gcc` nodig. Op Fedora:

```bash
sudo dnf install flatpak curl binutils gcc
git clone <deze-repo> anycubic-slicer-flatpak
cd anycubic-slicer-flatpak
./build.sh
```

Het script haalt de nieuwste `.deb` op, bouwt de Flatpak in een lokale repo (`./repo`) en
installeert hem met `--user` via de remote `anycubic-local`. Voor een update draai je `./build.sh`
gewoon opnieuw.

| Optie          | Effect                                                    |
|----------------|-----------------------------------------------------------|
| `--bundle`     | maakt ook `dist/AnycubicSlicerNext-<versie>-x86_64.flatpak` |
| `--no-install` | alleen bouwen, niet installeren (gebruikt in CI)           |
| `--check`      | toont alleen de nieuwste versie bij Anycubic               |

### Optie C: updates via `flatpak update` (zoals apt)

Een dagelijkse systemd user-timer haalt de nieuwste GitHub-release op (via `gh`, dus het werkt ook
met deze private repo) en importeert die in een lokale Flatpak-repo, de remote `anycubic-local`.
Daarna komt een nieuwe versie gewoon binnen met `flatpak update`, en ook GNOME Software laat hem zien.

Eenmalig instellen (vereist `gh auth login`):

```bash
git clone git@github.com:gwiersma/anycubic-slicer-flatpak.git ~/anycubic-slicer-flatpak
cd ~/anycubic-slicer-flatpak
./local/sync-repo.sh                 # eerste release ophalen + remote toevoegen
flatpak install --user anycubic-local com.anycubic.SlicerNext
./local/install-timer.sh             # dagelijkse sync aanzetten
```

Daarna is dit genoeg:

```bash
flatpak update
```

Je kunt ook direct synchroniseren met `./local/sync-repo.sh`, of
`systemctl --user start anycubic-sync.service`. De logs bekijk je met
`journalctl --user -u anycubic-sync`.

> Een openbare Flatpak-remote (bijvoorbeeld via GitHub Pages) kan ook, maar dan staan de binaries
> van Anycubic publiek online. Daarom is hier bewust voor een lokale mirror gekozen.

## Updaten

Updaten gaat in drie automatische stappen. Jij hoeft alleen `flatpak update` te draaien.

```
Anycubic CDN ──(1) wekelijks──▶ GitHub-release ──(2) dagelijks──▶ lokale Flatpak-repo ──(3) flatpak update──▶ geïnstalleerde app
```

1. **GitHub-pipeline, elke maandag om 06:00 UTC.** Leest de apt-index van Anycubic. Is er een
   nieuwere versie dan de laatste release, dan downloadt hij de `.deb`, controleert de SHA256,
   bouwt de Flatpak en zet die als release `v<versie>` op deze repo. Anders stopt hij meteen.
2. **Timer op je pc, dagelijks (`anycubic-sync.timer`).** Draait `local/sync-repo.sh`, dat via
   `gh` naar de nieuwste release kijkt. Is die nieuw, dan downloadt hij de `.flatpak`, controleert
   de checksum, importeert hem in `./repo` (de remote `anycubic-local`) en geeft je een melding.
3. **Jij:** `flatpak update` (of via GNOME Software). Je instellingen in
   `~/.var/app/com.anycubic.SlicerNext/` blijven bewaard.

**Handmatig versnellen**, als je niet tot maandag wilt wachten:

```bash
gh workflow run build.yml -R gwiersma/anycubic-slicer-flatpak   # nu laten bouwen (~5 min)
~/anycubic-slicer-flatpak/local/sync-repo.sh                    # nu ophalen
flatpak update
```

**Status bekijken:**

```bash
systemctl --user list-timers anycubic-sync.timer   # wanneer de volgende check is
journalctl --user -u anycubic-sync                  # wat de sync deed
gh run list -R gwiersma/anycubic-slicer-flatpak     # pipeline-runs
```

**Waar het mis kan gaan:**

- **Pipeline:** verandert Anycubic de structuur van de `.deb`, of vereist een nieuwe versie een
  andere runtime dan GNOME 50, dan faalt de build. GitHub mailt je dan over de mislukte run.
- **Synchronisatie:** de sync gebruikt je `gh`-login. Verloopt die, dan faalt de sync stil; je ziet
  het alleen in `journalctl --user -u anycubic-sync`. Opnieuw `gh auth login` lost het op.

## Waar staan mijn bestanden?

| Wat                     | Locatie                                                         |
|-------------------------|-----------------------------------------------------------------|
| Instellingen/profielen  | `~/.var/app/com.anycubic.SlicerNext/config/AnycubicSlicerNext/` |
| Logbestanden            | `…/config/AnycubicSlicerNext/log/`                              |
| Modellen openen/opslaan | overal in je home-map, plus USB-sticks onder `/run/media`       |

Instellingen van een eerdere installatie (`~/.config/AnycubicSlicerNext`) overzetten:

```bash
mkdir -p ~/.var/app/com.anycubic.SlicerNext/config
cp -r ~/.config/AnycubicSlicerNext ~/.var/app/com.anycubic.SlicerNext/config/
```

## Rechten

De app krijgt toegang tot netwerk (cloud en printers op het LAN), GPU (`/dev/dri`), X11/XWayland,
geluid, je home-map, verwisselbare media, notificaties en de keyring (voor de login). Wil je dat
beperken, gebruik dan bijvoorbeeld Flatseal of:

```bash
flatpak override --user --nofilesystem=home --filesystem=xdg-documents com.anycubic.SlicerNext
```

## Hoe het werkt

`build.sh`:

1. Leest `dists/noble/main/binary-amd64/Packages` uit de apt-repo van Anycubic en haalt daaruit
   versie, bestandsnaam en SHA256.
2. Downloadt de `.deb`, controleert de checksum en pakt hem uit.
3. Zet de binary in `/app/usr/bin` en de resources in `/app/resources`. De binary zoekt zijn
   resources namelijk in `<bin>/../../resources`. De bijgeleverde `.so`-libraries gaan naar `/app/lib`.
4. Compileert `src/acnext-workbench-fix.c` en laadt die via `LD_PRELOAD`. Dat verhelpt de lege
   Workbench-tab: Anycubic's `pages://`-schemehandler geeft geen content-type mee, waardoor
   WebKitGTK de pagina weigert. De fix komt uit het AUR-pakket `anycubicslicernext-bin`
   (Martin Fritzsche, 0BSD).
5. Start via X11 (`GDK_BACKEND=x11`). De wxWidgets/OpenGL-viewport werkt daar betrouwbaarder dan
   onder native Wayland.

## Pipeline

`.github/workflows/build.yml` draait elke maandag om 06:00 UTC. Je kunt hem ook met de hand starten
via *Actions → Build Flatpak → Run workflow* (met `force` om een bestaande versie opnieuw te bouwen).

1. **check**: `./build.sh --check` geeft de nieuwste versie. Bestaat release `v<versie>` al, dan
   stopt de pipeline.
2. **build**: installeert Flatpak en de GNOME 50-runtime/SDK, draait
   `./build.sh --bundle --no-install` en maakt een GitHub Release met de `.flatpak` en de
   `.sha256` erbij.

## Problemen

- **Zwart of leeg 3D-venster:** probeer `flatpak run --env=LIBGL_ALWAYS_SOFTWARE=1 com.anycubic.SlicerNext`
  om te zien of het aan de GPU-driver ligt.
- **Workbench-tab blijft leeg:** start met `--env=ACNEXT_FIX_DEBUG=1` en controleer of er
  `[acnext-workbench-fix]`-regels in de terminal verschijnen.
- **Inloggen opent geen browser of komt niet terug:** de app registreert de `acnext://`-handler.
  Log één keer uit en weer in nadat de Flatpak geïnstalleerd is, zodat de desktop-database is
  bijgewerkt.
