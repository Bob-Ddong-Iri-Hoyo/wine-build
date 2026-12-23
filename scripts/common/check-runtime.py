"""Relocate the CrossOver runtime and check its native dependencies."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess


def output(*args):
    return subprocess.check_output(args, text=True)


def run(*args):
    subprocess.run(args, check=True)


def audit(root, relocate=False):
    def internal(path):
        return root in path.resolve().parents and path.is_file()

    icd = root / "share/vulkan/icd.d/MoltenVK_icd.json"
    driver = icd.parent / json.loads(icd.read_text())["ICD"]["library_path"]
    if not internal(driver) or driver.resolve() != root / "lib/libMoltenVK.dylib":
        raise ValueError(driver)
    paths = []
    for p in root.rglob("*"):
        if p.is_symlink() and (os.path.isabs(os.readlink(p)) or not internal(p)):
            raise ValueError(p)
        if not p.is_file():
            continue
        with p.open("rb") as f:
            magic = f.read(4).hex()
        if magic in ("cffaedfe", "cefaedfe", "cafebabe", "cafebabf", "bebafeca", "bfbafeca"):
            paths.append(p)
        elif p.suffix in (".so", ".dylib"):
            raise ValueError(f"Invalid Mach-O file {p}")
    for rel in ("bin/wine.bin", "bin/wineserver", "lib/wine/x86_64-unix/winegstreamer.so",
                "libexec/gstreamer-1.0/gst-plugin-scanner", "lib/gstreamer-1.0/libgstdeinterlace.dylib",
                "lib/gstreamer-1.0/libgstvideofilter.dylib", "lib/libMoltenVK.dylib"):
        if root / rel not in paths:
            raise ValueError(f"Missing runtime component {rel}")
    report = output("otool", "-arch", "x86_64", "-l", *paths)
    errors = []
    count = 0
    for section in re.split(r"(?m)^(?=/)", report.strip()):
        if not section:
            continue
        header, _, body = section.partition("\n")
        path = Path(header.split(" (architecture")[0].rstrip(":"))
        if "Load command 0" not in body:
            raise ValueError(header)
        count += 1
        def resolve(value):
            exe = path.parent if path.name == "gst-plugin-scanner" else root / "bin"
            return Path(value.replace("@loader_path", str(path.parent)).replace("@executable_path", str(exe)))
        rpaths = [root / "lib"]  # DYLD_LIBRARY_PATH set by the wrapper
        remove = []
        for value in re.findall(r"cmd LC_RPATH\s+cmdsize \d+\s+path (.*?) \(offset", body):
            if not value.startswith(("@loader_path", "@executable_path")) or root not in resolve(value).resolve().parents:
                if relocate and value.startswith(("/usr/local/", "/opt/homebrew/", "@loader_path/")):
                    remove.extend(["-delete_rpath", value])
                    continue
                errors.append((path.name, value))
            rpaths.append(resolve(value))
        if relocate and (remove or "cmd LC_CODE_SIGNATURE" in body or path.name in (
                "libgstdeinterlace.dylib", "libgstvideofilter.dylib", "winemac.so", "win32u.so", "winegstreamer.so")):
            path.chmod(path.stat().st_mode | 0o200)
            if remove:
                run("install_name_tool", *remove, path)
            run("codesign", "--force", "--sign", "-", path)
            run("codesign", "--verify", path)
        for cmd, dep in re.findall(r"cmd (LC_\w+)\s+cmdsize \d+\s+name (.*?) \(offset", body):
            if cmd == "LC_ID_DYLIB" or dep.startswith(("/usr/lib/", "/System/Library/")):
                continue
            if dep.startswith("@rpath/") and any(internal(d / dep[7:]) for d in rpaths):
                continue
            if dep.startswith(("@loader_path/", "@executable_path/")) and internal(resolve(dep)):
                continue
            errors.append((path.name, dep))
    if count != len(paths) or errors:
        raise ValueError((count, len(paths), errors))
    print(f"Checked {count} x86_64 Mach-O files, local MoltenVK manifest and symlinks")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    parser.add_argument("--relocate", action="store_true")
    args = parser.parse_args()
    root = args.root.resolve()
    if args.relocate:
        audit(root, relocate=True)
    audit(root)
