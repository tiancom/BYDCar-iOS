#!/usr/bin/env python3
"""Static pre-flight checks for the Rekado iOS project.

The iOS SDK only exists on macOS, so everything that can be verified without
Xcode is verified here: project-file integrity, resource wiring, plists, asset
catalog rules, workflow config and the API/deployment-target contract.

    python3 scripts/verify_project.py

Exit code 0 means every check passed. `--verbose` prints every check.
"""
from __future__ import annotations

import json
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PBXPROJ = ROOT / "Rekado.xcodeproj" / "project.pbxproj"
APP_DIR = ROOT / "Rekado"

failures: list[str] = []
warnings: list[str] = []
checks = 0


def ok(label: str) -> None:
    global checks
    checks += 1
    if "--verbose" in sys.argv:
        print(f"  ok  {label}")


def fail(label: str, detail: str = "") -> None:
    global checks
    checks += 1
    failures.append(f"{label}{(': ' + detail) if detail else ''}")


def warn(label: str, detail: str = "") -> None:
    global checks
    checks += 1
    warnings.append(f"{label}{(': ' + detail) if detail else ''}")


# ---------------------------------------------------------------- project file

def check_pbxproj() -> None:
    if not PBXPROJ.exists():
        fail("project.pbxproj exists")
        return
    ok("project.pbxproj exists")
    text = PBXPROJ.read_text()

    if text.count("{") == text.count("}"):
        ok("braces balanced")
    else:
        fail("braces balanced", f"{text.count('{')} open / {text.count('}')} close")

    if text.count("(") == text.count(")"):
        ok("parentheses balanced")
    else:
        fail("parentheses balanced", f"{text.count('(')} open / {text.count(')')} close")

    defined = set(re.findall(r"^\t\t([0-9A-F]{24}) ", text, re.M))
    referenced = set(re.findall(r"\b([0-9A-F]{24})\b", text))
    dangling = sorted(referenced - defined)
    if dangling:
        fail("every object reference is defined", ", ".join(dangling))
    else:
        ok(f"all {len(referenced)} object references resolve")

    # every Swift file on disk must be in the project, and vice versa
    on_disk = {p.relative_to(APP_DIR).as_posix() for p in APP_DIR.rglob("*.swift")}
    in_project = set(
        re.findall(r'path = ([A-Za-z0-9_+]+\.swift); sourceTree = "<group>";', text)
    )
    basenames_on_disk = {Path(p).name for p in on_disk}
    missing = basenames_on_disk - in_project
    stale = in_project - basenames_on_disk
    if missing:
        fail("every Swift file is in the project", ", ".join(sorted(missing)))
    elif stale:
        fail("no stale Swift references", ", ".join(sorted(stale)))
    else:
        ok(f"all {len(on_disk)} Swift files are wired into the target")

    # sources phase references exactly as many build files as there are sources
    sources_block = re.search(
        r"isa = PBXSourcesBuildPhase;.*?files = \((.*?)\);", text, re.S
    )
    if not sources_block:
        fail("PBXSourcesBuildPhase present")
    else:
        count = len(re.findall(r"[0-9A-F]{24}", sources_block.group(1)))
        if count == len(on_disk):
            ok(f"Sources phase has {count} entries")
        else:
            fail("Sources phase entry count", f"{count} entries for {len(on_disk)} files")

    # resources phase must carry the asset catalog, the payload folder and the privacy manifest
    resources_block = re.search(
        r"isa = PBXResourcesBuildPhase;.*?files = \((.*?)\);", text, re.S
    )
    res = resources_block.group(1) if resources_block else ""
    for needle in ("Assets.xcassets", "Payloads", "PrivacyInfo.xcprivacy"):
        if needle in res:
            ok(f"resource phase includes {needle}")
        else:
            fail(f"resource phase includes {needle}")

    # payload folder must be a blue folder reference so Bundle subdirectory lookup works
    if re.search(r"lastKnownFileType = folder; path = Payloads;", text):
        ok("Payloads is a folder reference (preserves subdirectory in bundle)")
    else:
        fail("Payloads is a folder reference", "files would be flattened into the bundle root")

    # scheme target id must match the real target
    scheme = next(ROOT.glob("Rekado.xcodeproj/xcshareddata/xcschemes/*.xcscheme"), None)
    if scheme is None:
        fail("shared scheme exists")
    else:
        blueprint = re.search(r'BlueprintIdentifier = "([0-9A-F]{24})"', scheme.read_text())
        target = re.search(r"([0-9A-F]{24}) /\* Rekado \*/ = \{\s*isa = PBXNativeTarget;", text)
        if blueprint and target and blueprint.group(1) == target.group(1):
            ok("scheme points at the app target")
        else:
            fail("scheme points at the app target")

    # settings that decide whether the IPA installs at all
    for key, expected in (
        ("IPHONEOS_DEPLOYMENT_TARGET", "17.0"),
        ("TARGETED_DEVICE_FAMILY", "1"),
        ("SWIFT_VERSION", "5.0"),
    ):
        values = set(re.findall(rf"{key} = ([^;]+);", text))
        if values == {expected}:
            ok(f"{key} = {expected}")
        else:
            fail(f"{key} = {expected}", f"found {sorted(values)}")

    if "INFOPLIST_FILE = Rekado/Info.plist;" in text:
        ok("Info.plist wired into target")
    else:
        fail("Info.plist wired into target")


# ---------------------------------------------------------------------- plists

def check_info_plist() -> None:
    path = APP_DIR / "Info.plist"
    try:
        info = plistlib.loads(path.read_bytes())
    except Exception as exc:  # noqa: BLE001
        fail("Info.plist parses", str(exc))
        return
    ok("Info.plist parses")

    for key in (
        "CFBundleIdentifier",
        "CFBundleExecutable",
        "CFBundleShortVersionString",
        "CFBundleVersion",
        "CFBundleIconName",
        "UILaunchScreen",
    ):
        if key in info:
            ok(f"Info.plist has {key}")
        else:
            fail(f"Info.plist has {key}")

    # missing usage strings are rejected at launch, not at build time
    for key in ("NSCameraUsageDescription", "NSLocalNetworkUsageDescription"):
        value = info.get(key)
        if isinstance(value, str) and len(value) > 10:
            ok(f"Info.plist has {key}")
        else:
            fail(f"Info.plist has {key}")

    if info.get("UIFileSharingEnabled") and info.get("LSSupportsOpeningDocumentsInPlace"):
        ok("Documents folder exposed to the Files app")
    else:
        fail("Documents folder exposed to the Files app")

    ats = info.get("NSAppTransportSecurity") or {}
    if ats.get("NSAllowsLocalNetworking") is True:
        ok("ATS allows local networking (http bridge)")
    else:
        fail("ATS allows local networking (http bridge)")

    if info.get("UIUserInterfaceStyle") == "Automatic":
        ok("appearance follows the system by default")
    else:
        fail("appearance follows the system by default")


def check_privacy_manifest() -> None:
    path = APP_DIR / "PrivacyInfo.xcprivacy"
    if not path.exists():
        fail("PrivacyInfo.xcprivacy exists")
        return
    try:
        data = plistlib.loads(path.read_bytes())
    except Exception as exc:  # noqa: BLE001
        fail("PrivacyInfo.xcprivacy parses", str(exc))
        return
    ok("PrivacyInfo.xcprivacy parses")

    reasons = {
        entry.get("NSPrivacyAccessedAPIType"): entry.get("NSPrivacyAccessedAPITypeReasons")
        for entry in data.get("NSPrivacyAccessedAPITypes", [])
    }
    if reasons.get("NSPrivacyAccessedAPICategoryUserDefaults"):
        ok("UserDefaults reason code declared")
    else:
        fail("UserDefaults reason code declared")
    if reasons.get("NSPrivacyAccessedAPICategoryFileTimestamp"):
        ok("FileTimestamp reason code declared")
    else:
        fail("FileTimestamp reason code declared")


def check_export_options() -> None:
    path = ROOT / "scripts" / "ExportOptions.plist"
    try:
        data = plistlib.loads(path.read_bytes())
    except Exception as exc:  # noqa: BLE001
        fail("ExportOptions.plist parses", str(exc))
        return
    ok("ExportOptions.plist parses")
    for key in ("method", "teamID"):
        if isinstance(data.get(key), str) and data[key].startswith("__"):
            ok(f"ExportOptions.{key} is a workflow placeholder")
        else:
            fail(f"ExportOptions.{key} is a workflow placeholder", repr(data.get(key)))


# -------------------------------------------------------------------- payloads

def check_payload_resources() -> None:
    folder = APP_DIR / "Resources" / "Payloads"
    index = folder / "payloads-index.json"
    if not index.exists():
        fail("payloads-index.json exists")
        return
    try:
        catalog = json.loads(index.read_text())
    except Exception as exc:  # noqa: BLE001
        fail("payloads-index.json parses", str(exc))
        return
    ok("payloads-index.json parses")

    entries = catalog.get("payloads", [])
    if not entries:
        fail("payloads-index.json lists payloads")
        return
    for entry in entries:
        name = entry.get("title", "")
        needle = folder / name
        if needle.exists() and needle.stat().st_size > 0:
            ok(f"bundled payload {name} present ({needle.stat().st_size} bytes)")
        else:
            fail(f"bundled payload {name} present")
        if not str(entry.get("downloadUrl", "")).startswith("https://"):
            fail(f"{name} download URL is https")
        if not re.fullmatch(r"\d+\.\d+(\.\d+)?", str(entry.get("version", ""))):
            fail(f"{name} version looks like a version", str(entry.get("version")))

    # Payload.swift decodes these exact keys
    model = (APP_DIR / "Core" / "Models.swift").read_text()
    for field in ("revision", "payloads", "downloadUrl"):
        if field in model:
            ok(f"PayloadCatalog decodes {field}")
        else:
            fail(f"PayloadCatalog decodes {field}")


# ---------------------------------------------------------------------- assets

def check_asset_catalog() -> None:
    icon_dir = APP_DIR / "Assets.xcassets" / "AppIcon.appiconset"
    contents = icon_dir / "Contents.json"
    try:
        meta = json.loads(contents.read_text())
    except Exception as exc:  # noqa: BLE001
        fail("AppIcon Contents.json parses", str(exc))
        return
    ok("AppIcon Contents.json parses")

    files = [image.get("filename") for image in meta.get("images", []) if image.get("filename")]
    if not files:
        fail("AppIcon has an image file")
        return
    for name in files:
        path = icon_dir / name
        if not path.exists():
            fail(f"AppIcon {name} exists")
            continue
        ok(f"AppIcon {name} exists")
        try:
            from PIL import Image  # noqa: PLC0415

            with Image.open(path) as img:
                size = img.size
                mode = img.mode
                has_alpha = mode in ("RGBA", "LA") and img.getextrema()[-1][0] < 255
            if size == (1024, 1024):
                ok("AppIcon is 1024x1024")
            else:
                fail("AppIcon is 1024x1024", str(size))
            if has_alpha:
                fail("AppIcon has no alpha channel", "App Store rejects transparent icons")
            else:
                ok("AppIcon is opaque")
        except ImportError:
            warn("Pillow not installed, skipping icon pixel check")


# -------------------------------------------------------------- api contract

IOS17_APIS = {
    "navigationDestination(item:": "iOS 17",
    "topBarTrailing": "iOS 17",
    ".onChange(of:": "iOS 17 two-parameter form",
    ".symbolEffect": "iOS 17",
    "ContentUnavailableView": "iOS 17",
    ".scrollBounceBehavior": "iOS 16.4",
    ".presentationDetents": "iOS 16",
    ".scrollContentBackground": "iOS 16",
}


def check_api_contract() -> None:
    text = "\n".join(p.read_text() for p in APP_DIR.rglob("*.swift"))
    target = 17.0
    for needle, minimum in IOS17_APIS.items():
        if needle in text:
            required = float(re.search(r"[\d.]+", minimum).group())
            if required <= target:
                ok(f"{needle.strip()} needs {minimum}, target is {target}")
            else:
                fail(f"{needle.strip()} needs {minimum}, target is {target}")

    # APIs that would silently break on iOS 17 if the newer form is used
    if re.search(r"\.onChange\(of: [^)]+\) \{ _ in", text):
        fail("no iOS 16 onChange closure form mixed with the iOS 17 one")

    # Force unwraps in shipping paths are the most common runtime crash source
    risky = re.findall(r"(?<![=!<>])try!\s", text)
    if risky:
        warn(f"{len(risky)} force-try usages", "acceptable only if failure is impossible")
    else:
        ok("no force-try in the codebase")


# -------------------------------------------------------------------- workflow

def check_workflow() -> None:
    try:
        import yaml  # noqa: PLC0415
    except ImportError:
        warn("PyYAML not installed, skipping workflow checks")
        return

    path = ROOT / ".github" / "workflows" / "build-ipa.yml"
    if not path.exists():
        fail("build-ipa.yml exists")
        return
    try:
        data = yaml.safe_load(path.read_text())
    except Exception as exc:  # noqa: BLE001
        fail("build-ipa.yml parses", str(exc))
        return
    ok("build-ipa.yml parses")

    if data.get("permissions", {}).get("contents") == "write":
        ok("workflow can create releases (contents: write)")
    else:
        fail("workflow can create releases (contents: write)")

    jobs = data.get("jobs", {})
    if jobs:
        ok(f"workflow defines {len(jobs)} job(s): {', '.join(jobs)}")
    else:
        fail("workflow defines at least one job")

    step_names = [
        step.get("name", "")
        for job in jobs.values()
        for step in job.get("steps", [])
    ]
    for wanted in ("Compile (unsigned)", "Detect signing assets", "Archive", "Export IPA"):
        if any(wanted.lower() in name.lower() for name in step_names):
            ok(f"step '{wanted}' present")
        else:
            fail(f"step '{wanted}' present")

    text = path.read_text()
    for secret in (
        "BUILD_CERTIFICATE_BASE64",
        "P12_PASSWORD",
        "PROVISIONING_PROFILE_BASE64",
        "KEYCHAIN_PASSWORD",
    ):
        if f"secrets.{secret}" in text:
            ok(f"secret {secret} is consumed")
        else:
            fail(f"secret {secret} is consumed")

    if "CODE_SIGNING_ALLOWED=NO" in text:
        ok("unsigned compile check exists (works without a certificate)")
    else:
        fail("unsigned compile check exists (works without a certificate)")

    if "GITHUB_STEP_SUMMARY" in text:
        ok("download link is surfaced in the run summary")
    else:
        fail("download link is surfaced in the run summary")


# ---------------------------------------------------------------------- swift

def check_swift_syntax() -> None:
    import shutil
    import subprocess

    swiftc = shutil.which("swiftc") or "/root/work/swift/usr/bin/swiftc"
    if not Path(swiftc).exists():
        warn("swiftc not available, skipping syntax check")
        return
    files = sorted(APP_DIR.rglob("*.swift"))
    bad = 0
    for path in files:
        proc = subprocess.run(
            [swiftc, "-parse", str(path)], capture_output=True, text=True
        )
        if proc.returncode != 0:
            bad += 1
            fail(f"swift parse {path.relative_to(ROOT)}", proc.stderr.strip().splitlines()[0] if proc.stderr else "")
    if bad == 0:
        ok(f"{len(files)} Swift files parse")


def main() -> int:
    for check in (
        check_pbxproj,
        check_info_plist,
        check_privacy_manifest,
        check_export_options,
        check_payload_resources,
        check_asset_catalog,
        check_api_contract,
        check_workflow,
        check_swift_syntax,
    ):
        check()

    print()
    print(f"{checks} checks, {len(failures)} failed, {len(warnings)} warnings")
    for item in warnings:
        print(f"  warn: {item}")
    for item in failures:
        print(f"  FAIL: {item}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
