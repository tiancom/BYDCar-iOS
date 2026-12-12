# RCM bridge (helper host)

iOS gives third-party apps no host-side USB access, so the fusée gelée handshake
cannot run on the phone itself. This agent runs on a machine that is physically
wired to the console and exposes the two endpoints the app talks to.

```
iPhone (payload library)  ──Wi-Fi──>  bridge.py  ──USB-C──>  Switch in RCM
```

## Requirements

* Python 3.9+ (standard library only for the bridge itself)
* A USB data cable from the helper host to the console
* An injector that can talk to the RCM device, e.g.
  [`fusee-launcher`](https://github.com/nh-server/fusee-launcher)

```bash
pip install pyusb
git clone https://github.com/nh-server/fusee-launcher ~/fusee-launcher
```

## Run

```bash
python3 bridge.py \
  --command "sudo python3 $HOME/fusee-launcher/fusee-launcher.py {file}" \
  --token "optional-shared-secret"
```

The script prints the address to paste into
**Rekado › Settings › RCM bridge**, for example `http://192.168.1.20:8420`.
If you set a token, put the same string in the app's token field.

Linux usually needs a udev rule so the launcher can claim the device:

```
# /etc/udev/rules.d/99-switch-rcm.rules
SUBSYSTEM=="usb", ATTR{idVendor}=="0955", ATTR{idProduct}=="7321", MODE="0666"
```

## Endpoints

| Method | Path      | Body                        | Response |
| ------ | --------- | --------------------------- | -------- |
| GET    | `/ping`   | –                           | `{"ok":true,"platform":"linux","version":"1.0.0","device":"..."}` |
| POST   | `/inject` | raw `.bin`, header `X-Payload-Name` | `{"ok":true,"message":"Exploit triggered!","log":["..."]}` |

Both require `Authorization: Bearer <token>` when a token is configured.

## Security notes

* Bind to your LAN only; do not expose the port to the internet.
* The agent executes the command you configure — keep `--command` under your
  control and out of untrusted hands.
* Payload files are written to a temporary file and deleted after the run.
