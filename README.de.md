# gbomacfly/apt

[English](README.md) · **Deutsch**

Eine Paketquelle für Debian, Ubuntu, Raspberry Pi OS und Proxmox VE. Updates kommen danach mit `apt upgrade`.

| Paket | |
|---|---|
| [`watchyourlan`](https://github.com/gbomacfly/WatchYourLAN) | zeigt die Geräte in deinem Netzwerk; amd64, arm64, armhf, armel, i386 |
| [`groovelint`](https://github.com/gbomacfly/groovelint) | bringt Ordnung in eine Musiksammlung; amd64, arm64 |
| [`rbtop`](https://github.com/gbomacfly/rbtop) | zeigt, was dein Rechner gerade macht; amd64, arm64 |

> [!WARNING]
> **Von einer KI geschrieben.** Die Dateien hier, groovelint, rbtop und die Änderungen im Fork von WatchYourLAN hat eine KI
> geschrieben (Claude, Anthropic). **Kein Mensch hat den Code Zeile für Zeile geprüft.** Das ursprüngliche WatchYourLAN
> stammt von [aceberg](https://github.com/aceberg/WatchYourLAN), dafür gilt das nicht. Nutzung auf eigene Gefahr, siehe [LICENSE](LICENSE).

```sh
sudo install -d -m 755 /etc/apt/keyrings
sudo curl -fsSLo /etc/apt/keyrings/gbomacfly.asc https://gbomacfly.github.io/apt/gbomacfly.asc
sudo curl -fsSLo /etc/apt/sources.list.d/gbomacfly.sources https://gbomacfly.github.io/apt/gbomacfly.sources
sudo apt update
sudo apt install groovelint   # oder watchyourlan, rbtop
```

Es braucht mindestens Debian 11 oder Ubuntu 22.04. Die letzten drei Versionen bleiben verfügbar:
`sudo apt install groovelint=0.21.0`.

Zum Entfernen löschst du die beiden Dateien und führst `sudo apt update` aus.

## So funktioniert es

Von Hand wird hier nichts geändert. Nach einem Release ändert sich eine Datei in `released/`. Der Workflow holt dann die Pakete
aus den Releases auf GitHub, signiert die Listen, installiert alles in sechs Versionen von Debian und Ubuntu und stellt es erst
danach auf GitHub Pages. Von Hand startest du ihn mit `gh workflow run apt`.

| Datei | Wofür |
|---|---|
| `packages` | wessen Releases enthalten sind |
| `collect.sh`, `build.sh` | Pakete holen, Archiv bauen und signieren |
| `test.sh`, `check.sh` | Updates und veränderte Dateien durchspielen, die echten Pakete installieren |
| `announce.yml` in `.github/workflows` | der letzte Job eines Releases in den Projekten, schreibt nach `released/` |
| `appstream-catalog.py`, `icons/` | was KDE Discover und GNOME Software anzeigen |
| `gbomacfly.asc` | der öffentliche Schlüssel |
| `setup.sh` | richtet das alles ein, einmal nötig |

## Lizenz

[Apache-2.0](LICENSE). Sie gilt für die Skripte hier. Die Pakete haben die Lizenzen ihrer Projekte, das Icon von WatchYourLAN stammt von
[Freepik bei Flaticon](https://www.flaticon.com/free-icons/access-point).
