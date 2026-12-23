"""Verify the unified CrossOver archive without loading Wine."""
import hashlib
import json
import pathlib
import tarfile
import os

flavor = "wine-crossover-26.1.0-v2"
folder = pathlib.Path(os.getenv("OUTPUT_ROOT", "artifacts")) / flavor
archive = folder / (flavor + ".tar.gz")
sidecar = folder / (flavor + ".json")
driver = "lib/wine/x86_64-unix/winemac.so"
metadata = "share/bdhi/launcher-options.json"

def contents(file, root):
    entries = {}
    with tarfile.open(file, 'r|gz', bufsize=1024*1024) as tar:
        for item in tar:
            name = pathlib.PurePosixPath(item.name)
            assert name.parts[0] == root and '..' not in name.parts, name
            rel = str(name.relative_to(root))
            if item.isdir():
                continue
            assert rel not in entries, rel
            if item.issym():
                entries[rel] = item.linkname
                continue
            assert item.isfile(), name
            data = tar.extractfile(item)
            digest = hashlib.sha256()
            for chunk in iter(lambda: data.read(1024*1024), b''):
                digest.update(chunk)
            entries[rel] = (digest.hexdigest(), item.mode & 0o111)
    return entries

checksum = hashlib.sha256()
with archive.open("rb") as stream:
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        checksum.update(block)
assert pathlib.Path(str(archive) + ".sha256").read_text().strip() == f"{checksum.hexdigest()}  {archive.name}"
manifest = json.loads(sidecar.read_text())
assert manifest["name"] == "BDIH Wine • CrossOver 26.1.0 v2"
assert manifest["wineFamilies"] == ["crossover-26.1.0"]
new = contents(archive, flavor)
patches = [*pathlib.Path("patches/cx26.1.0-v2").glob("*.patch"),
           pathlib.Path("patches/common/0001-server-bdih-process-telemetry.patch")]
def check(path, src):
    assert new[path][0] == hashlib.sha256(src.read_bytes()).hexdigest(), path

prefix = "share/bdhi/patches/"
assert {k for k in new if k.startswith(prefix)} == {prefix + f.name for f in patches}
for patch in patches:
    check(prefix + patch.name, patch)
check("share/licenses/MIT-FurkanDGN.txt", pathlib.Path("LICENSES/MIT-FurkanDGN.txt"))
for doc in ("notch.md", "media.md"):
    check("share/bdhi/" + doc, pathlib.Path("docs/crossover-26.1.0-v2") / doc)
check(metadata, sidecar)
check(metadata, folder/flavor/metadata)
check(metadata, pathlib.Path(os.getenv("BDHI_LAUNCHER_OPTIONS_FILE") or
                             "metadata/bdhi-launcher-options.crossover-26.1.0-v2.json"))
for path in (driver, "lib/wine/x86_64-unix/win32u.so", "lib/wine/x86_64-unix/winegstreamer.so",
             "lib/wine/x86_64-windows/mfplat.dll", "lib/wine/i386-windows/mfplat.dll",
             "lib/gstreamer-1.0/libgstdeinterlace.dylib", "lib/gstreamer-1.0/libgstvideofilter.dylib",
             "libexec/gstreamer-1.0/gst-plugin-scanner", "lib/libMoltenVK.dylib"):
    check(path, folder/flavor/path)
assert new["bin/wine"][1] and new["bin/wineserver"][1]
print(len(new), "files,", len(patches), "patches, metadata and runtime checks OK")
