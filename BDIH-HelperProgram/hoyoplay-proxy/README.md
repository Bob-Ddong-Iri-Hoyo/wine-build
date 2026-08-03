# HoYoPlay Launch Proxy

This small Windows process is returned to HoYoPlay when BDIH routes the real
game into a separate Wine prefix. It gives HoYoPlay a valid process handle
without exposing BDIH game-execution APIs inside the launcher prefix.

## Lifecycle

The proxy waits indefinitely without polling or consuming CPU. Wine process
telemetry lets BDIH correlate the proxy Wine PID with the routed game target.
After that exact target executable exits, BDIH terminates the matching proxy
with the launcher prefix's `taskkill.exe`.

There is intentionally no fixed timeout or control-file polling. Enable the
proxy only when the selected runtime advertises `bdihProcessTelemetry` support.

## Build

The WineHQ 11.0 and 11.11 `build-all.sh` pipelines build this helper and package
it at:

```text
<WINE_ROOT>/share/bdhi/helpers/hoyoplay-proxy.exe
```

Build the helper directly only when testing it in isolation:

```bash
./BDIH-HelperProgram/hoyoplay-proxy/build.sh
```

The output is written to `BDIH-HelperProgram/hoyoplay-proxy/build/`.
