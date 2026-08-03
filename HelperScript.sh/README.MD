# Runtime Helper Scripts

## Install DXMT

`cpDXMT.sh` installs an external DXMT runtime into a packaged Wine root and an
existing prefix.

```bash
./HelperScript.sh/cpDXMT.sh \
  /path/to/dxmt-runtime \
  /path/to/wine-root \
  /path/to/wine-prefix
```

The source directory may contain architecture subdirectories or the expected
files directly. The script installs:

```text
winemetal.so
  -> <wine-root>/lib/wine/x86_64-unix/winemetal.so

winemetal.dll
  -> <wine-root>/lib/wine/x86_64-windows/winemetal.dll
  -> <wine-prefix>/drive_c/windows/system32/winemetal.dll

d3d11.dll
  -> <wine-root>/lib/wine/x86_64-windows/d3d11.dll

dxgi.dll
  -> <wine-root>/lib/wine/x86_64-windows/dxgi.dll
```

The command modifies both targets in place. Use a dedicated runtime/prefix or
keep a matching backup when comparing DXMT versions.
