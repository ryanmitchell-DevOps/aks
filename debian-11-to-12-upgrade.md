# Debian 11 → 12 Upgrade Guide (bullseye → bookworm)

A staged, repeatable procedure for upgrading Azure VMs from Debian 11 to Debian 12,
where the boxes also carry **Docker** and **Microsoft** third-party repos.

> **Rollback plan:** every VM is snapshotted before the upgrade. If anything goes
> wrong, restore from the snapshot. That is the safety net for the whole procedure.

---

## 0. Before you start — understand the repo layout

`apt` merges **all** of these into one combined view:

- `/etc/apt/sources.list` — the main Debian repo
- every `*.list` file in `/etc/apt/sources.list.d/` — e.g. `docker.list`, `microsoft-prod.list`

So the folder a repo lives in does **not** isolate it from an upgrade — apt looks at
everything at once. That's why the third-party repos must be temporarily disabled
during the core OS upgrade (see Phase 2).

**Note on the Debian mirror:** these Azure images use `debian-archive.trafficmanager.net`
(Azure's internal Debian mirror) instead of `deb.debian.org`. Keep the mirror as-is —
only the **codename** changes (`bullseye` → `bookworm`).

### Useful checks before anything

```bash
cat /etc/debian_version                 # current version (expect 11.x to start)
cat /etc/os-release                      # VERSION_CODENAME = bullseye
cat /etc/apt/sources.list                # main Debian repo
ls -la /etc/apt/sources.list.d/          # third-party repos
```

---

## 1. Patch Debian 11 fully first

Bring the box completely up to date on bullseye **before** changing anything to bookworm:

```bash
sudo apt update
sudo apt full-upgrade
sudo apt autoremove
```

---

## 2. Switch the Debian repo to bookworm

Change every `bullseye` to `bookworm` in the main sources file. This keeps the Azure
mirror URL and components untouched — only the codename moves:

```bash
sudo sed -i 's/bullseye/bookworm/g' /etc/apt/sources.list
```

If a **backports** line exists, comment it out for the upgrade (re-enable later if needed):

```bash
sudo sed -i '/backports/s/^deb/#deb/' /etc/apt/sources.list
```

Verify — every line should now say `bookworm`, none should say `bullseye`:

```bash
cat /etc/apt/sources.list
```

---

## 3. Disable the third-party repos for the upgrade

Docker and Microsoft are still pinned to bullseye. Park them so apt only has to resolve
Debian's own dependency transition (renaming to `.disabled` makes apt ignore them — apt
only reads files ending in `.list`):

```bash
sudo mv /etc/apt/sources.list.d/docker.list /etc/apt/sources.list.d/docker.list.disabled
sudo mv /etc/apt/sources.list.d/microsoft-prod.list /etc/apt/sources.list.d/microsoft-prod.list.disabled
```

> Disabling does **not** uninstall or downgrade Docker/Microsoft. Those packages stay
> installed and keep running at their current versions; they're simply frozen during the
> OS jump, then upgraded to bookworm builds in Phase 7.

---

## 4. Refresh and checkpoint

```bash
sudo apt update
```

**Go / no-go gate** — confirm:

- [ ] No **"Failed to fetch"** errors
- [ ] No **GPG / NO_PUBKEY** errors
- [ ] It fetches `bookworm` and `bookworm-security` InRelease

> ⛔ If anything errors here, **STOP** and fix it before upgrading. This is the last
> safe point before the system changes.

---

## 5. Snapshot the VM

If you haven't already, **take a disk snapshot now**. This is your one-click rollback.

---

## 6. Upgrade — staged order

The two-step order (minimal first, then full) is Debian's recommended path for major
upgrades; it reduces the chance of a dependency tangle mid-transition.

```bash
sudo apt upgrade --without-new-pkgs
sudo apt full-upgrade
```

**If prompted during the upgrade:**

- **Config file change** ("keep local / install maintainer's version") → press **N**
  (keep your current version) unless you specifically know it should be replaced.
- **needrestart** (service restart) → accept the default / allow restarts.

---

## 7. Clean up and reboot

```bash
sudo apt autoremove
sudo reboot
```

---

## 8. Verify the OS upgraded

Reconnect after the reboot, then:

```bash
cat /etc/debian_version          # expect 12.x
lsb_release -a                   # expect Debian 12 (bookworm)
uptime -p                        # confirms recent reboot
systemctl is-system-running      # want "running"
systemctl --failed               # want empty (no failed units)
journalctl -p err -b --no-pager  # scan for boot errors
```

- [ ] Version shows **12.x**
- [ ] System state **running**, no failed units

---

## 9. Re-point and re-enable the third-party repos at bookworm/12

Now the OS is ready, move Docker and Microsoft to their bookworm builds.

**Docker** — codename only:

```bash
sudo sed -i 's/bullseye/bookworm/g' /etc/apt/sources.list.d/docker.list.disabled
sudo mv /etc/apt/sources.list.d/docker.list.disabled /etc/apt/sources.list.d/docker.list
```

**Microsoft** — path (`debian/11` → `debian/12`) **and** codename:

```bash
sudo sed -i -e 's#debian/11#debian/12#g' -e 's/bullseye/bookworm/g' /etc/apt/sources.list.d/microsoft-prod.list.disabled
sudo mv /etc/apt/sources.list.d/microsoft-prod.list.disabled /etc/apt/sources.list.d/microsoft-prod.list
```

Refresh and upgrade those packages (this is the step that actually pulls the bookworm
versions — switching the repo alone doesn't move already-installed packages):

```bash
sudo apt update
sudo apt upgrade
```

- [ ] `apt update` reaches `download.docker.com/.../bookworm` and
      `packages.microsoft.com/debian/12/...` with no errors

---

## 10. Verify the third-party packages are on bookworm

```bash
cat /etc/apt/sources.list.d/docker.list           # says bookworm
cat /etc/apt/sources.list.d/microsoft-prod.list   # says debian/12 ... bookworm
apt-cache policy docker-ce                         # Installed version contains "bookworm"
```

The `Installed:` line from `apt-cache policy docker-ce` should contain `bookworm`, and the
`500` source line should point at the bookworm repo. That's the definitive proof.

If `Installed:` still shows `bullseye`:

```bash
sudo apt install --only-upgrade docker-ce docker-ce-cli containerd.io
```

---

## 11. Final health check (workloads)

```bash
docker version          # client + server both respond
docker ps               # all containers show "Up"
systemctl --failed      # still empty
```

- [ ] Docker daemon healthy, containers running
- [ ] No failed services

---

## Mental model

| Action | What it changes |
|---|---|
| Edit repo file + `apt update` | what's **available** |
| `apt upgrade` / `full-upgrade` | what's **installed** |
| `apt-cache policy <pkg>` | what **actually got installed**, and from where |

## Quick reference — the whole flow

```text
1.  apt update && full-upgrade && autoremove      (patch 11)
2.  sed bullseye->bookworm in sources.list        (point Debian at 12)
3.  disable docker.list + microsoft-prod.list     (.disabled)
4.  apt update                                    (GO / NO-GO checkpoint)
5.  snapshot the VM
6.  apt upgrade --without-new-pkgs && full-upgrade
7.  autoremove && reboot
8.  verify: /etc/debian_version = 12.x, systemctl --failed empty
9.  re-point docker (codename) + microsoft (11->12 + codename), re-enable
10. apt update && apt upgrade
11. apt-cache policy docker-ce  ->  Installed = bookworm
12. docker ps  ->  workloads healthy
```

2026/06/08 03:46PM WRN github.com/portainer/portainer/api/docker/snapshot.go:52 > unable to snapshot engine information | error="Error response from daemon: client version 1.37 is too old. Minimum supported API version is 1.40, please upgrade your client to a newer vers
ion" environment=local
2026/06/08 03:46PM WRN github.com/portainer/portainer/api/docker/snapshot.go:69 > unable to snapshot containers | error="Error response from daemon: client version 1.37 is too old. Minimum supported API version is 1.40, please upgrade your client to a newer version" env
ironment=local
2026/06/08 03:46PM WRN github.com/portainer/portainer/api/docker/snapshot.go:74 > unable to snapshot images | error="Error response from daemon: client version 1.37 is too old. Minimum supported API version is 1.40, please upgrade your client to a newer version" environ
ment=local
2026/06/08 03:46PM WRN github.com/portainer/portainer/api/docker/snapshot.go:79 > unable to snapshot volumes | error="Error response from daemon: client version 1.37 is too old. Minimum supported API version is 1.40, please upgrade your client to a newer version" enviro
nment=local
2026/06/08 03:46PM WRN github.com/portainer/portainer/api/docker/snapshot.go:84 > unable to snapshot networks | error="Error response from daemon: client version 1.37 is too old. Minimum supported API version is 1.40, please upgrade your client to a newer version" envir
onment=local
2026/06/08 15:46:38 server: Listening on 0.0.0.0:8000...
2026/06/08 03:46PM WRN github.com/portainer/portainer/api/docker/snapshot.go:89 > unable to snapshot engine version | error="Error response from daemon: client version 1.37 is too old. Minimum supported API version is 1.40, please upgrade your client to a newer version"
 environment=local
2026/06/08 03:46PM FTL github.com/portainer/portainer/api/cmd/portainer/main.go:730 > failed initializing upgrade service | error="failed to determine container platform: failed to retrieve docker info: Error response from daemon: client version 1.37 is too old. Minimum
 supported API version is 1.40, please upgrade your client to a newer version" stack_trace=[{"func":"NewService","line":"55","source":"upgrade.go"},{"func":"buildServer","line":"728","source":"main.go"},{"func":"main","line":"801","source":"main.go"},{"func":"main","lin
e":"250","source":"proc.go"},{"func":"goexit","line":"1594","source":"asm_amd64.s"}]
