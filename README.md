# njsPC + dashPanel Home Assistant add-ons (HAOS)

Home Assistant OS add-ons for [nodejs-poolController](https://github.com/tagyoureit/nodejs-poolController)
(njsPC) and its web UI [dashPanel](https://github.com/rstrouse/nodejs-poolController-dashPanel),
with the fixes needed to make them work on a current HAOS install and to talk to a
Pentair **IntelliCenter over the network** (no RS-485 adapter).

This is a fixed-up version of
[arieltools/njs-pc-ha-addons](https://github.com/arieltools/njs-pc-ha-addons) (CC0-1.0).
Tested with njsPC **10.1.0** and dashPanel **10.0.1** on HAOS (amd64), December 2026.
The apps themselves are not in this repo; they are pulled/built when the add-ons
are installed.

## Why this exists (what was broken in the original)

| Problem | Symptom | Fix in this repo |
|---|---|---|
| Old Docker Hub images (`msmi/...`, dashPanel 8.1.1, ~2 years old) | Port Type list has only Local / Network / ScreenLogic / Mock - no **IntelliCenter Network** | njsPC uses the official `ghcr.io/tagyoureit/njspc:latest` (10.x); dashPanel is built from upstream source (10.x) |
| The old dashPanel image ships JSON files with a UTF-8 BOM | dashPanel crash-loops: `Unexpected token '﻿', "﻿{ "web""... is not valid JSON` | BOM is stripped at build time (harmless no-op if the files are clean) |
| `ingress_port: 0` in the dashPanel add-on | Sidebar item says "The app seems to not be ready", direct `:5150` link works | `ingress_port: 5150` |
| HA recreates the container on **every restart** | All njsPC/dashPanel settings reset (comms port back to `/dev/ttyUSB0`, interfaces gone) | `map: addon_config:rw` + `run.sh` symlinks `config.json` and data dirs into the persistent folder |

## Requirements

- HAOS with the **Advanced SSH & Web Terminal** add-on (turn **Protection mode** off if you want to use the `docker` commands below).
- A Pentair **IntelliCenter** on your LAN (Ethernet) with firmware **v3.004+** and **"Web and Mobile Interface"** enabled on the OCP.
  njsPC then talks to it on **TCP 6680** using Pentair's JSON WebSocket protocol. There is no authentication on that port, so keep it on a trusted LAN and never port-forward it.
- Give the IntelliCenter a **DHCP reservation** in your router so its address doesn't change.
- For Home Assistant entities: the **Mosquitto broker** add-on and the **MQTT** integration (see Part 3).

## Part 1 - Install the add-ons

In the SSH add-on:

```sh
git clone https://github.com/YOUR-USER/YOUR-REPO /tmp/njspc-bundle
cp -r /tmp/njspc-bundle/nodejs-poolController /tmp/njspc-bundle/nodejs-poolController-dashPanel /addons/
rm -rf /tmp/njspc-bundle
ls /addons    # should list the two add-on folders directly
```

Each add-on folder has to sit **directly** under `/addons` (that is how I got
it working: I cloned into `/addons` and moved the two folders up one level), which is
why they're copied out of the clone.

Then in Home Assistant:

1. **Settings -> Add-ons -> Add-on Store -> (three dots) -> Check for updates**, then reload the browser tab.
2. Under **Local add-ons**, install **nodejs-poolController** and start it.
3. Install **nodejs-poolController-dashPanel**. The first build is slow: it clones the source, runs `npm install` and compiles TypeScript. Start it afterward.
4. Open dashPanel from the sidebar, or directly at `http://<HA-IP>:5150`.

**Changing files later:** HA only notices changes to a local add-on when the
`version:` in its `config.yaml` changes. Bump it, check for updates, and
update or reinstall. If the add-on doesn't show an update, uninstall and
reinstall it. Back up (or copy) the `/addon_configs/...` folders first if you
care about the saved settings: I did not test whether an uninstall removes them.

> Optional / untested: the repo also has a `repository.yaml`, so you could try
> adding it under **Add-on Store -> (three dots) -> Repositories** instead of
> copying folders by hand. Edit the placeholders in `repository.yaml` first.
> I only tested the copy-to-`/addons` route.

## Part 2 - Point njsPC at the IntelliCenter

1. In dashPanel, set the njsPC server address if it asks: use the HA host's address with port **4200**. (dashPanel's own README says to use the menu at the top left and press **Apply**.)
   The browser may be the one making this connection, so `127.0.0.1` would mean *your* computer, not HA.
2. Go to **Controller -> Comms**. Set **Port Type** to **IntelliCenter Network**, click **Discover** (mDNS) and **Save**.
   If Discover finds nothing, the add-on's Docker network may be blocking mDNS; see if your version has a field for entering the controller's IP.
   (Don't use **ScreenLogic**: that's a different protocol for ScreenLogic gateways, and its **Find Units** button won't find an IntelliCenter.)
3. When it works, dashPanel shows your real bodies, circuits and temperatures instead of "Nixie Single Body".
4. Restart the njsPC add-on and confirm the setting is still there. That tells you persistence works.

**Where the config lives:** each add-on's settings are in HA's per-add-on config
folder, visible from the SSH add-on as `/addon_configs/<hash>_nodejs_poolcontroller/` (njsPC)
and `/addon_configs/<hash>_nodejs_poolcontroller_dashpanel/` (dashPanel). These folders
are included in HA backups.

## Part 3 - Get the pool into Home Assistant (MQTT)

njsPC publishes MQTT; its **Home Assistant** binding sends MQTT discovery
messages, so entities (heaters, lights, temperatures, salt level, ...) appear
automatically under the MQTT integration.

1. **Install the Mosquitto broker add-on** and add the **MQTT** integration in HA.
2. **Create a login for njsPC.** I created it in the *Mosquitto add-on's configuration* (its `logins:` list, a username and password), not as a Home Assistant user. Either works with the stock add-on; HA users are accepted too. Use a dedicated, strong password.
3. **In dashPanel, add the interfaces** (**Controller -> Interfaces**): enable the **MQTT** interface and the **Home Assistant** interface. Host `127.0.0.1`, port `1883`, protocol `mqtt://`.
   `127.0.0.1` works because the njsPC add-on uses the host network. You can test that from the container:
   ```sh
   docker exec app_local_nodejs_poolcontroller node -e "require('net').connect(1883,'127.0.0.1').on('connect',()=>{console.log('open');process.exit()}).on('error',e=>{console.log(e.message);process.exit(1)})"
   ```
4. **Put the credentials in `config.json`.** This dashPanel version has no username/password fields for these interfaces, but the config supports them.
   Stop the njsPC add-on first (it rewrites the file), then:
   ```sh
   cd /addon_configs/*_nodejs_poolcontroller/
   cp config.json config.json.bak
   nano config.json
   ```
   Find the `"homeAssistant"` block and fill in `username` and `password` under `options`.
   Do the same for the plain `"mqtt"` interface block. The Home Assistant binding's note says its `mqttTopic` "should match the topic in the MQTT binding", so both need to be enabled and connected.
   Start the add-on again.
5. **Check it.** In HA open **Settings -> Devices & services -> MQTT -> Configure -> Listen to a topic**, subscribe to `#`, and look for `homeassistant/...` discovery topics. Entities should show up under the MQTT integration and a "Pool Controller - njsPC" device.

The password is stored in plain text in `config.json`, which is included in HA backups. A dedicated low-privilege login limits the exposure.

## Checking what's running

```sh
# images and when the containers were created
docker ps -a --format '{{.Names}}  {{.Image}}  {{.CreatedAt}}' | grep -i pool

# versions (expect njsPC 10.x and dashPanel 10.x)
docker exec app_local_nodejs_poolcontroller sh -c 'grep "\"version\"" /app/package.json'
docker exec app_local_nodejs_poolcontroller_dashpanel sh -c 'grep "\"version\"" /app/package.json'

# is the config a symlink into the persistent folder?
docker exec app_local_nodejs_poolcontroller ls -l /app/config.json

# what does njsPC itself think the heaters are doing?
docker exec app_local_nodejs_poolcontroller node -e "fetch('http://127.0.0.1:4200/state/temps').then(r=>r.text()).then(console.log)"
```

Container names follow HA's `app_local_<slug>` pattern in my setup; use `docker ps` if yours differ.

## Troubleshooting

| You see | Likely cause |
|---|---|
| `Error opening port 0 ... /dev/ttyUSB0` retrying | Comms type is still the serial default. Set **IntelliCenter Network** (Part 2). If it keeps coming back after a restart, persistence isn't working |
| dashPanel log: `Unexpected token '﻿' ... is not valid JSON` | BOM in the dashPanel image's JSON files. The Dockerfile here strips it; rebuild |
| Sidebar: "The app seems to not be ready" | `ingress_port` isn't `5150` |
| No **IntelliCenter Network** in the Port Type list | dashPanel older than 10.x. Check its version with the command above |
| Settings gone after every add-on restart | Missing `map: addon_config:rw` or `run.sh` not running. Check `ls -l /app/config.json` |
| MQTT entities don't appear | Wrong or missing broker credentials (see the Mosquitto add-on log), only one of the two interfaces enabled, or njsPC not connected to a real controller yet |
| "Find Units" finds nothing on ScreenLogic | Wrong transport for an IntelliCenter - use **IntelliCenter Network** |

## Known issues

- **Heater mode can differ between dashPanel and HA.** I saw the pool's Heat Mode as Off in dashPanel while HA's pool heater showed mode Heat. I did not finish diagnosing it. Spa heat mode "MasterTemp" is a heating mode, so Heat in HA is correct there; the row `Off (Heat)` appears to mean *action* Off, *mode* Heat. If you hit this, compare njsPC's `heatMode` (the `/state/temps` command above) with the MQTT state topic named in the heater's discovery config.
- **`:latest` and the upstream default branch move.** njsPC and dashPanel are rebuilt from upstream whenever you reinstall. To pin a known-good version, change the njsPC `FROM` tag, and add `--branch <tag>` to the `git clone` in the dashPanel Dockerfile.
- **dashPanel under Ingress** loaded fine for me. If your sidebar page is blank, use a Webpage dashboard pointing at `http://<HA-IP>:5150` instead (it won't load if you reach HA over HTTPS).
- **Exposure:** both apps listen on the host network (4200 and 5150) with no authentication, like upstream. Keep them off the internet.

## Credits

- Original add-on packaging: [arieltools/njs-pc-ha-addons](https://github.com/arieltools/njs-pc-ha-addons) (CC0-1.0).
- [tagyoureit/nodejs-poolController](https://github.com/tagyoureit/nodejs-poolController) (njsPC) and [rstrouse/nodejs-poolController-dashPanel](https://github.com/rstrouse/nodejs-poolController-dashPanel) - each under its own upstream license.
