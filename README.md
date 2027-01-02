# gbomacfly/apt

**English** · [Deutsch](README.de.md)

One package source for Debian, Ubuntu, Raspberry Pi OS and Proxmox VE. Updates then come with `apt upgrade`.

| Package | |
|---|---|
| [`watchyourlan`](https://github.com/gbomacfly/WatchYourLAN) | shows the devices in your network; amd64, arm64, armhf, armel, i386 |
| [`groovelint`](https://github.com/gbomacfly/groovelint) | puts a music collection in order; amd64, arm64 |
| [`rbtop`](https://github.com/gbomacfly/rbtop) | shows what your computer is doing; amd64, arm64 |

> [!WARNING]
> **Written by an AI.** The files here, groovelint, rbtop and the changes in the WatchYourLAN fork were written by an AI
> (Claude, Anthropic). **No human has reviewed the code line by line.** The original WatchYourLAN is by
> [aceberg](https://github.com/aceberg/WatchYourLAN), this does not apply to it. Use at your own risk, see [LICENSE](LICENSE).

```sh
sudo install -d -m 755 /etc/apt/keyrings
sudo curl -fsSLo /etc/apt/keyrings/gbomacfly.asc https://gbomacfly.github.io/apt/gbomacfly.asc
sudo curl -fsSLo /etc/apt/sources.list.d/gbomacfly.sources https://gbomacfly.github.io/apt/gbomacfly.sources
sudo apt update
sudo apt install groovelint   # or watchyourlan, rbtop
```

It needs Debian 11, Ubuntu 22.04 or newer. The last three versions stay available: `sudo apt install groovelint=0.21.0`.

To remove it, delete the two files and run `sudo apt update`.

## How it works

Nothing is edited here by hand. After a release, a file in `released/` changes. The workflow then takes the packages from the
releases on GitHub, signs the lists, installs everything in six versions of Debian and Ubuntu, and only then puts it on GitHub
Pages. To start it by hand: `gh workflow run apt`.

| File | For |
|---|---|
| `packages` | whose releases are included |
| `collect.sh`, `build.sh` | download the packages, make and sign the archive |
| `test.sh`, `check.sh` | try updates and changed files, install the real packages |
| `announce.yml` in `.github/workflows` | the last job of a release in the projects, writes to `released/` |
| `appstream-catalog.py`, `icons/` | what KDE Discover and GNOME Software show |
| `gbomacfly.asc` | the public key |
| `setup.sh` | sets all of this up, needed once |

## License

[Apache-2.0](LICENSE). It applies to the scripts here. The packages have the licenses of their projects, the icon of WatchYourLAN is by
[Freepik from Flaticon](https://www.flaticon.com/free-icons/access-point).
