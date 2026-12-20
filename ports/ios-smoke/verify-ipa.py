#!/usr/bin/env python3
"""Check the native iOS artifact layout; this does not install or launch an app."""
import argparse
import plistlib
import re
import stat
import subprocess
import tempfile
from pathlib import Path
from zipfile import BadZipFile, ZipFile


def require(condition, message):
    if not condition:
        raise ValueError(message)


def inspect(path, bundle_id, min_ios):
    with ZipFile(path) as archive:
        names = archive.namelist()
        require(len(names) == len(set(names)), "duplicate ZIP paths")
        unsafe = [n for n in names if not n.startswith("Payload/") or
                  any(part in (".", "..", "") for part in n.rstrip("/").split("/"))]
        require(not unsafe, f"unexpected archive path: {unsafe[:1]}")
        for entry in archive.infolist():
            require(not stat.S_ISLNK(entry.external_attr >> 16), "unexpected symlink")
        require(archive.testzip() is None, "ZIP CRC check failed")

        app_roots = {n.split("/")[1] for n in names if n != "Payload/"}
        require(app_roots == {"PowderToy.app"}, "expected exactly Payload/PowderToy.app")
        root = "Payload/PowderToy.app/"
        bundle = plistlib.loads(archive.read(root + "Info.plist"))
        require(bundle.get("CFBundlePackageType") == "APPL", "not an app bundle")
        require(bundle.get("CFBundleIdentifier") == bundle_id, "wrong bundle identifier")
        require(bundle.get("CFBundleExecutable") == "PowderToy", "wrong executable")
        require(bundle.get("MinimumOSVersion") == min_ios, "wrong deployment target")
        require(sorted(bundle.get("UIDeviceFamily", [])) == [1, 2], "missing iPhone or iPad support")
        require(not any("/_CodeSignature/" in n or n.endswith("/embedded.mobileprovision")
                        for n in names), "expected archive without provisioning or bundle signature")

        binary_info = archive.getinfo(root + "PowderToy")
        require((binary_info.external_attr >> 16) & 0o111, "executable mode not preserved")
        with tempfile.TemporaryDirectory() as workdir:
            executable = Path(workdir) / "PowderToy"
            executable.write_bytes(archive.read(binary_info))
            arch = subprocess.check_output(["xcrun", "lipo", "-archs", executable], text=True).strip()
            require(arch == "arm64", f"unexpected architectures: {arch}")
            build = subprocess.check_output(["xcrun", "vtool", "-show-build", executable], text=True)
            require(re.findall(r"(?m)^\s*platform\s+(\S+)\s*$", build) == ["IOS"],
                    "binary is not built for physical iOS")
            targets = re.findall(r"(?m)^\s*minos\s+(\S+)\s*$", build)
            require(targets == [min_ios], f"binary deployment target differs: {targets}")
    print(f"PASS: {bundle_id}, physical arm64 iOS {min_ios}+, intact IPA layout")
    print("No provisioning or bundle signature; launch and signing not verified.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path)
    parser.add_argument("--bundle-id", default="io.github.flyingsquirrel0419.powdertoy")
    parser.add_argument("--min-ios", default="16.0")
    args = parser.parse_args()
    try:
        inspect(args.ipa, args.bundle_id, args.min_ios)
    except (ValueError, BadZipFile, KeyError, OSError, plistlib.InvalidFileException,
            subprocess.SubprocessError) as err:
        parser.exit(1, f"FAIL: {err}\n")


if __name__ == "__main__":
    main()
