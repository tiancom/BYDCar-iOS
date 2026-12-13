#!/usr/bin/env python3
"""Static preflight for the BYDCar iOS project. No Mac required."""
import re
import sys
import pathlib
import subprocess
import tempfile
import plistlib
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parent.parent
passed = 0
failed = 0
warned = 0
verbose = "--verbose" in sys.argv

def ok(msg):
    global passed
    passed += 1
    if verbose: print(f"  PASS  {msg}")

def fail(msg):
    global failed
    failed += 1
    print(f"  FAIL  {msg}")

def warn(msg):
    global warned
    warned += 1
    print(f"  WARN  {msg}")

# 1. project.pbxproj
pbx = ROOT / "BYDCar.xcodeproj/project.pbxproj"
if pbx.exists():
    s = pbx.read_text()
    id_list = re.findall(r'^\t\t([0-9A-F]{24}) ', s, re.M)
    ids = set(id_list)
    refs = set(re.findall(r'\b([0-9A-F]{24})\b', s))
    dup = [i for i in ids if id_list.count(i) > 1]
    if dup: fail(f"DUPLICATE object definitions: {dup}")
    else: ok("pbxproj no duplicate object ids")
    if refs - ids: fail(f"undefined object refs: {refs - ids}")
    else: ok("pbxproj object refs all defined")
    # duplicate object definitions (caused archive-time resource path failures)
    defs = re.findall(r'^\t\t([0-9A-F]{24}) ', s, re.M)
    dups = [k for k, v in Counter(defs).items() if v > 1]
    if dups: fail(f"duplicate object definitions: {dups}")
    else: ok("pbxproj no duplicate object definitions")
    if s.count('{') != s.count('}'): fail("unbalanced braces")
    else: ok("pbxproj braces balanced")
    depth = 0; bad = False
    for line in s.splitlines():
        for ch in line:
            if ch == '(': depth += 1
            elif ch == ')': depth -= 1
            if depth < 0: bad = True
    if bad or depth != 0: fail(f"pbxproj parens unbalanced (depth {depth})")
    else: ok("pbxproj parens balanced")
    # all swift files are in Sources
    swifts = list((ROOT / "BYDCar").rglob("*.swift"))
    in_sources = len(re.findall(r'in Sources \*/', s))
    if in_sources >= len(swifts): ok(f"all {len(swifts)} swift files in Sources")
    else: fail(f"only {in_sources}/{len(swifts)} swift in Sources")
    # resources referenced
    for key in ["UIAssets in Resources", "Resources in Resources", "Assets.xcassets in Resources"]:
        if key in s: ok(f"resource {key}")
        else: fail(f"resource {key} missing")
else:
    fail("project.pbxproj missing")

# 2. Scheme
scheme = ROOT / "BYDCar.xcodeproj/xcshareddata/xcschemes/BYDCar.xcscheme"
if scheme.exists() and "BlueprintIdentifier" in scheme.read_text(): ok("shared scheme present")
else: fail("shared scheme missing")

# 3. Swift parse
swiftc = pathlib.Path("/root/work/swift/usr/bin/swiftc")
if swiftc.exists():
    bad = []
    for f in (ROOT / "BYDCar").rglob("*.swift"):
        r = subprocess.run([str(swiftc), "-parse", str(f)], capture_output=True, text=True)
        if r.returncode != 0 or r.stderr.strip(): bad.append(f.name)
    if not bad: ok("all Swift files parse")
    else: fail(f"swift parse errors: {bad}")
else:
    warn("swiftc unavailable, skipped parse")

# 4. JS shim coverage
shim = (ROOT / "BYDCar/Bridge/bridge-shim.js").read_text()
m = re.search(r'var names = \[(.*?)\];', shim, re.S)
defined = set(re.findall(r"'([a-zA-Z0-9_]+)'", m.group(1))) if m else set()
called = set()
for f in ["BYDCar/UIAssets/ui/app.js", "BYDCar/UIAssets/ui/index.html"]:
    txt = (ROOT / f).read_text()
    called |= set(re.findall(r"call\('([a-zA-Z0-9_]+)'", txt))
    called |= set(re.findall(r"AndroidBridge\.([a-zA-Z0-9_]+)", txt))
missing = called - defined
if missing: fail(f"shim missing methods: {sorted(missing)}")
else: ok(f"shim covers all {len(called)} JS-called methods")

# 5. UI resources
for f in ["index.html", "app.js", "styles.css"]:
    if (ROOT / "BYDCar/UIAssets/ui" / f).exists(): ok(f"UI asset {f}")
    else: fail(f"UI asset {f} missing")
for d in ["wbg"]:
    if list((ROOT / "BYDCar/UIAssets/ui" / d).glob("*")): ok(f"UI dir {d}")
    else: fail(f"UI dir {d} empty")

# 6. App icon
icon = ROOT / "BYDCar/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
if icon.exists():
    from PIL import Image
    im = Image.open(icon)
    if im.size == (1024, 1024): ok("AppIcon 1024x1024")
    else: fail(f"AppIcon size {im.size}")
else: fail("AppIcon missing")

# 7. Info.plist
info = ROOT / "BYDCar/Info.plist"
if info.exists():
    d = plistlib.load(info.open("rb"))
    for k in ["NSBluetoothAlwaysUsageDescription", "NSLocationWhenInUseUsageDescription",
              "CFBundleIdentifier", "MinimumOSVersion"]:
        if k in d: ok(f"Info.plist {k}")
        else: fail(f"Info.plist {k} missing")
else: fail("Info.plist missing")

# 8. Workflow YAML + shell syntax
wf = ROOT / ".github/workflows/build-ipa.yml"
if wf.exists():
    try:
        import yaml
        data = yaml.safe_load(wf.read_text())
        steps = data["jobs"]["build"]["steps"]
        ok(f"workflow YAML valid ({len(steps)} steps)")
        # bash -n each run block (strip ${{ }} expressions)
        bad = 0
        for st in steps:
            sc = st.get("run")
            if not sc: continue
            test = re.sub(r'\$\{\{[^}]*\}\}', 'x', sc)
            with tempfile.NamedTemporaryFile("w", suffix=".sh", delete=False) as fh:
                fh.write(test); path = fh.name
            r = subprocess.run(["bash", "-n", path], capture_output=True, text=True)
            if r.returncode != 0:
                bad += 1; fail(f"shell syntax in step '{st.get('name')}': {r.stderr[:120]}")
        if bad == 0: ok("all workflow shell blocks pass bash -n")
        for secret in ["BUILD_CERTIFICATE_BASE64", "P12_PASSWORD", "PROVISIONING_PROFILE_BASE64", "KEYCHAIN_PASSWORD"]:
            if secret in wf.read_text(): ok(f"workflow consumes {secret}")
            else: fail(f"workflow missing secret {secret}")
    except ImportError:
        warn("yaml module unavailable, skipped workflow checks")
else:
    fail("workflow missing")

print(f"\nRESULT: {passed} passed, {failed} failed, {warned} warnings")
sys.exit(1 if failed else 0)
