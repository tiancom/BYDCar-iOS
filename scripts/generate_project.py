#!/usr/bin/env python3
"""Generate BYDCar.xcodeproj from the source tree. Re-run after adding files.

The group tree is derived from the filesystem so nested folders (UIAssets/ui/wbg,
Resources/byd) are represented faithfully. All .swift go into Sources; everything
else under BYDCar/ (except Info.plist) goes into Resources as a folder reference.
"""
import hashlib
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "BYDCar"
PROJ = ROOT / "BYDCar.xcodeproj"

lines: list[str] = []
def add(s=""):
    lines.append(s)

def oid(key: str) -> str:
    return hashlib.md5(key.encode()).hexdigest()[:24].upper()

# ---- Collect files ----
swift_files = sorted(p.relative_to(ROOT).as_posix() for p in SRC.rglob("*.swift"))
info_plist = SRC / "Info.plist"
assets = SRC / "Assets.xcassets"

main_group = oid("group/main")
products = oid("group/products")
app_ref = oid("ref/app")
plist_ref = oid("ref/Info.plist")
assets_ref = oid("ref/Assets.xcassets")

build_files = []
file_refs = []
sections_children: dict[str, list[str]] = {}

# Source file references
ref_ids = {}
for path in swift_files:
    rid = oid("ref/" + path)
    bid = oid("build/" + path)
    ref_ids[path] = rid
    name = os.path.basename(path)
    file_refs.append(f'\t\t{rid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = "<group>"; }};')
    build_files.append(f'\t\t{bid} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {rid} /* {name} */; }};')

# Resources: two folder references (UIAssets, Resources) + assets catalog
ui_ref = oid("ref/UIAssets")
ui_build = oid("build/UIAssets")
res_ref = oid("ref/Resources")
res_build = oid("build/Resources")
assets_build = oid("build/Assets.xcassets")

file_refs.append(f'\t\t{ui_ref} /* UIAssets */ = {{isa = PBXFileReference; lastKnownFileType = folder; path = UIAssets; sourceTree = "<group>"; }};')
build_files.append(f'\t\t{ui_build} /* UIAssets in Resources */ = {{isa = PBXBuildFile; fileRef = {ui_ref} /* UIAssets */; }};')
file_refs.append(f'\t\t{res_ref} /* Resources */ = {{isa = PBXFileReference; lastKnownFileType = folder; path = Resources; sourceTree = "<group>"; }};')
build_files.append(f'\t\t{res_build} /* Resources in Resources */ = {{isa = PBXBuildFile; fileRef = {res_ref} /* Resources */; }};')
file_refs.append(f'\t\t{assets_ref} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; }};')
build_files.append(f'\t\t{assets_build} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {assets_ref} /* Assets.xcassets */; }};')
file_refs.append(f'\t\t{plist_ref} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};')
file_refs.append(f'\t\t{app_ref} /* BYDCar.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = BYDCar.app; sourceTree = BUILT_PRODUCTS_DIR; }};')

# bridge-shim.js MUST be shipped inside the app bundle. It is injected into the
# WKWebView at document start and provides window.AndroidBridge; without it every
# native call from the UI silently returns null (app looks fine, does nothing).
# File references are flattened by Copy Bundle Resources, so it lands at
# BYDCar.app/bridge-shim.js — which is exactly what WebViewController.loadShim()
# falls back to.
shim_ref = oid("ref/Bridge/bridge-shim.js")
shim_build = oid("build/Bridge/bridge-shim.js")
file_refs.append(f'\t\t{shim_ref} /* bridge-shim.js */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.javascript; path = bridge-shim.js; sourceTree = "<group>"; }};')
build_files.append(f'\t\t{shim_build} /* bridge-shim.js in Resources */ = {{isa = PBXBuildFile; fileRef = {shim_ref} /* bridge-shim.js */; }};')
extra_group_children = {"BYDCar/Bridge": [f'{shim_ref} /* bridge-shim.js */,']}

# ---- Group tree from directories of swift files ----
dirs = set()
for path in swift_files:
    d = os.path.dirname(path)
    parts = d.split("/")
    for i in range(1, len(parts) + 1):
        dirs.add("/".join(parts[:i]))

children_of: dict[str, list[str]] = {d: [] for d in dirs}
roots: list[str] = []
for d in sorted(dirs):
    if "/" in d:
        children_of[d.rsplit("/", 1)[0]].append(d)
    else:
        roots.append(d)

group_defs = []
def emit_group(d: str):
    gid = oid("group/" + d)
    leaf = d.rsplit("/", 1)[-1]
    add(f'\t\t{gid} /* {leaf} */ = {{')
    add('\t\t\tisa = PBXGroup;')
    add('\t\t\tchildren = (')
    for child in sorted(children_of.get(d, [])):
        add(f'\t\t\t\t{oid("group/" + child)} /* {child.rsplit("/",1)[-1]} */,')
    for path in swift_files:
        if os.path.dirname(path) == d:
            add(f'\t\t\t\t{ref_ids[path]} /* {os.path.basename(path)} */,')
    for line in extra_group_children.get(d, []):
        add(f'\t\t\t\t{line}')
    add('\t\t\t);')
    add(f'\t\t\tpath = {leaf};')
    add('\t\t\tsourceTree = "<group>";')
    add('\t\t};')

# top-level app group
add('// !$*UTF8*$!')
add('{')
add('\tarchiveVersion = 1;')
add('\tclasses = {')
add('\t};')
add('\tobjectVersion = 56;')
add('\tobjects = {')

# PBXBuildFile
add('/* Begin PBXBuildFile section */')
for line in build_files: add(line)
add('/* End PBXBuildFile section */')

# PBXFileReference
add('/* Begin PBXFileReference section */')
for line in file_refs: add(line)
add('/* End PBXFileReference section */')

# PBXFrameworksBuildPhase
fw_phase = oid("phase/frameworks")
add('/* Begin PBXFrameworksBuildPhase section */')
add(f'\t\t{fw_phase} /* Frameworks */ = {{')
add('\t\t\tisa = PBXFrameworksBuildPhase;')
add('\t\t\tbuildActionMask = 2147483647;')
add('\t\t\tfiles = (')
add('\t\t\t);')
add('\t\t\trunOnlyForDeploymentPostprocessing = 0;')
add('\t\t};')
add('/* End PBXFrameworksBuildPhase section */')

# PBXGroup
add('/* Begin PBXGroup section */')
add(f'\t\t{main_group} = {{')
add('\t\t\tisa = PBXGroup;')
add('\t\t\tchildren = (')
add(f'\t\t\t\t{oid("group/BYDCar")} /* BYDCar */,')
add(f'\t\t\t\t{products} /* Products */,')
add('\t\t\t);')
add('\t\t\tsourceTree = "<group>";')
add('\t\t};')
add(f'\t\t{products} /* Products */ = {{')
add('\t\t\tisa = PBXGroup;')
add('\t\t\tchildren = (')
add(f'\t\t\t\t{app_ref} /* BYDCar.app */,')
add('\t\t\t);')
add('\t\t\tname = Products;')
add('\t\t\tsourceTree = "<group>";')
add('\t\t};')
# BYDCar group: define exactly ONCE.
# The children are the immediate source subdirectories plus the resource refs.
# Do NOT include `roots` here (that self-references this same group id), and
# do NOT let emit_group() re-emit "BYDCar" below (that caused a duplicate
# object definition which made UIAssets/Resources resolve from the project
# root instead of BYDCar/, breaking `xcodebuild archive`).
add(f'\t\t{oid("group/BYDCar")} /* BYDCar */ = {{')
add('\t\t\tisa = PBXGroup;')
add('\t\t\tchildren = (')
for child in sorted(children_of.get("BYDCar", [])):
    add(f'\t\t\t\t{oid("group/" + child)} /* {child.rsplit("/", 1)[-1]} */,')
add(f'\t\t\t\t{assets_ref} /* Assets.xcassets */,')
add(f'\t\t\t\t{ui_ref} /* UIAssets */,')
add(f'\t\t\t\t{res_ref} /* Resources */,')
add(f'\t\t\t\t{plist_ref} /* Info.plist */,')
add('\t\t\t);')
add('\t\t\tpath = BYDCar;')
add('\t\t\tsourceTree = "<group>";')
add('\t\t};')
for d in sorted(dirs):
    if d == "BYDCar":
        continue
    emit_group(d)
add('/* End PBXGroup section */')

# PBXNativeTarget
sources_phase = oid("phase/sources")
resources_phase = oid("phase/resources")
target = oid("target/app")
add('/* Begin PBXNativeTarget section */')
add(f'\t\t{target} /* BYDCar */ = {{')
add('\t\t\tisa = PBXNativeTarget;')
add('\t\t\tbuildConfigurationList = ' + oid("configlist/target") + ' /* Build configuration list for PBXNativeTarget "BYDCar" */;')
add('\t\t\tbuildPhases = (')
add(f'\t\t\t\t{sources_phase} /* Sources */,')
add(f'\t\t\t\t{fw_phase} /* Frameworks */,')
add(f'\t\t\t\t{resources_phase} /* Resources */,')
add('\t\t\t);')
add('\t\t\tbuildRules = (')
add('\t\t\t);')
add('\t\t\tdependencies = (')
add('\t\t\t);')
add('\t\t\tname = BYDCar;')
add('\t\t\tproductName = BYDCar;')
add('\t\t\tproductReference = ' + app_ref + ' /* BYDCar.app */;')
add('\t\t\tproductType = "com.apple.product-type.application";')
add('\t\t};')
add('/* End PBXNativeTarget section */')

# PBXProject
project = oid("project")
add('/* Begin PBXProject section */')
add(f'\t\t{project} /* Project object */ = {{')
add('\t\t\tisa = PBXProject;')
add('\t\t\tattributes = {')
add('\t\t\t\tBuildIndependentTargetsInParallel = 1;')
add('\t\t\t\tLastUpgradeCheck = 2600;')
add('\t\t\t\tTargetAttributes = {')
add(f'\t\t\t\t\t{target} = {{')
add('\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;')
add('\t\t\t\t\t};')
add('\t\t\t\t};')
add('\t\t\t};')
add('\t\t\tbuildConfigurationList = ' + oid("configlist/project") + ' /* Build configuration list for PBXProject "BYDCar" */;')
add('\t\t\tcompatibilityVersion = "Xcode 14.0";')
add('\t\t\tdevelopmentRegion = zh-Hans;')
add('\t\t\thasScannedForEncodings = 0;')
add('\t\t\tknownRegions = (')
add('\t\t\t\tzh-Hans,')
add('\t\t\t\ten,')
add('\t\t\t\tBase,')
add('\t\t\t);')
add('\t\t\tmainGroup = ' + main_group + ';')
add('\t\t\tproductRefGroup = ' + products + ' /* Products */;')
add('\t\t\tprojectDirPath = "";')
add('\t\t\tprojectRoot = "";')
add('\t\t\ttargets = (')
add(f'\t\t\t\t{target} /* BYDCar */,')
add('\t\t\t);')
add('\t\t};')
add('/* End PBXProject section */')

# PBXResourcesBuildPhase
add('/* Begin PBXResourcesBuildPhase section */')
add(f'\t\t{resources_phase} /* Resources */ = {{')
add('\t\t\tisa = PBXResourcesBuildPhase;')
add('\t\t\tbuildActionMask = 2147483647;')
add('\t\t\tfiles = (')
add(f'\t\t\t\t{assets_build} /* Assets.xcassets in Resources */,')
add(f'\t\t\t\t{ui_build} /* UIAssets in Resources */,')
add(f'\t\t\t\t{res_build} /* Resources in Resources */,')
add(f'\t\t\t\t{shim_build} /* bridge-shim.js in Resources */,')
add('\t\t\t);')
add('\t\t\trunOnlyForDeploymentPostprocessing = 0;')
add('\t\t};')
add('/* End PBXResourcesBuildPhase section */')

# PBXSourcesBuildPhase
add('/* Begin PBXSourcesBuildPhase section */')
add(f'\t\t{sources_phase} /* Sources */ = {{')
add('\t\t\tisa = PBXSourcesBuildPhase;')
add('\t\t\tbuildActionMask = 2147483647;')
add('\t\t\tfiles = (')
for path in swift_files:
    name = os.path.basename(path)
    add(f'\t\t\t\t{oid("build/" + path)} /* {name} in Sources */,')
add('\t\t\t);')
add('\t\t\trunOnlyForDeploymentPostprocessing = 0;')
add('\t\t};')
add('/* End PBXSourcesBuildPhase section */')

# XCBuildConfiguration
common = [
    'IPHONEOS_DEPLOYMENT_TARGET = 17.0;',
    'SDKROOT = iphoneos;',
    'SWIFT_VERSION = 5.0;',
    'TARGETED_DEVICE_FAMILY = "1,2";',
    'CODE_SIGN_STYLE = Manual;',
    'DEVELOPMENT_TEAM = "$(BYD_TEAM_ID)";',
    'PROVISIONING_PROFILE_SPECIFIER = "$(BYD_PROFILE_NAME)";',
    # iOS apps must not use Hardened Runtime; with ad-hoc/development signing
    # codesign -o runtime fails on bundle resources ("code object is not signed at all").
    'ENABLE_HARDENED_RUNTIME = NO;',
]
proj_debug = oid("cfg/project/debug")
proj_release = oid("cfg/project/release")
tgt_debug = oid("cfg/target/debug")
tgt_release = oid("cfg/target/release")

def emit_config(cid, name, is_target):
    add(f'\t\t{cid} /* {name} */ = {{')
    add('\t\t\tisa = XCBuildConfiguration;')
    add('\t\t\tbuildSettings = {')
    if is_target:
        add('\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;')
        add('\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;')
        add('\t\t\t\tCURRENT_PROJECT_VERSION = 209;')
        add('\t\t\t\tGENERATE_INFOPLIST_FILE = NO;')
        add('\t\t\t\tINFOPLIST_FILE = BYDCar/Info.plist;')
        add('\t\t\t\tINFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;')
        add('\t\t\t\tINFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents = YES;')
        add('\t\t\t\tINFOPLIST_KEY_UILaunchScreen_Generation = YES;')
        add('\t\t\t\tINFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";')
        add('\t\t\t\tINFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = UIInterfaceOrientationPortrait;')
        add('\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (')
        add('\t\t\t\t\t"$(inherited)",')
        add('\t\t\t\t\t"@executable_path/Frameworks",')
        add('\t\t\t\t);')
        add('\t\t\t\tMARKETING_VERSION = 3.26.209;')
        add('\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = "$(BYD_BUNDLE_ID)";')
        add('\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";')
        add('\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;')
        for c in common: add('\t\t\t\t' + c)
        if name == "Debug":
            add('\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;')
            add('\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";')
        else:
            add('\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-O";')
            add('\t\t\t\tVALIDATE_PRODUCT = YES;')
    else:
        add('\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;')
        add('\t\t\t\tCLANG_ENABLE_MODULES = YES;')
        add('\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;')
        add('\t\t\t\tCOPY_PHASE_STRIP = NO;')
        add('\t\t\t\tENABLE_STRICT_OBJC_MSGSEND = YES;')
        add('\t\t\t\tGCC_C_LANGUAGE_STANDARD = gnu17;')
        add('\t\t\t\tGCC_NO_COMMON_BLOCKS = YES;')
        add('\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;')
        add('\t\t\t\tSDKROOT = iphoneos;')
        add('\t\t\t\tSWIFT_VERSION = 5.0;')
        add('\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";')
        if name == "Debug":
            add('\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;')
            add('\t\t\t\tENABLE_TESTABILITY = YES;')
            add('\t\t\t\tGCC_OPTIMIZATION_LEVEL = 0;')
            add('\t\t\t\tGCC_PREPROCESSOR_DEFINITIONS = (')
            add('\t\t\t\t\t"DEBUG=1",')
            add('\t\t\t\t\t"$(inherited)",')
            add('\t\t\t\t);')
            add('\t\t\t\tMTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;')
            add('\t\t\t\tONLY_ACTIVE_ARCH = YES;')
            add('\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;')
            add('\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";')
        else:
            add('\t\t\t\tDEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";')
            add('\t\t\t\tMTL_ENABLE_DEBUG_INFO = NO;')
            add('\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;')
            add('\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-O";')
    add('\t\t\t};')
    add(f'\t\t\tname = {name};')
    add('\t\t};')

add('/* Begin XCBuildConfiguration section */')
emit_config(proj_debug, "Debug", False)
emit_config(proj_release, "Release", False)
emit_config(tgt_debug, "Debug", True)
emit_config(tgt_release, "Release", True)
add('/* End XCBuildConfiguration section */')

# XCConfigurationList
add('/* Begin XCConfigurationList section */')
for lst, ref, comment in [
    (oid("configlist/project"), project, "PBXProject"),
    (oid("configlist/target"), target, 'PBXNativeTarget "BYDCar"'),
]:
    add(f'\t\t{lst} /* Build configuration list for {comment} */ = {{')
    add('\t\t\tisa = XCConfigurationList;')
    add('\t\t\tbuildConfigurations = (')
    if lst == oid("configlist/project"):
        add(f'\t\t\t\t{proj_debug} /* Debug */,')
        add(f'\t\t\t\t{proj_release} /* Release */,')
    else:
        add(f'\t\t\t\t{tgt_debug} /* Debug */,')
        add(f'\t\t\t\t{tgt_release} /* Release */,')
    add('\t\t\t);')
    add('\t\t\tdefaultConfigurationIsVisible = 0;')
    add('\t\t\tdefaultConfigurationName = Release;')
    add('\t\t};')
add('/* End XCConfigurationList section */')

add('\t};')
add('\trootObject = ' + project + ' /* Project object */;')
add('}')

PROJ.mkdir(exist_ok=True)
(PROJ / "project.pbxproj").write_text("\n".join(lines) + "\n")
print(f"Generated: {len(swift_files)} swift, {len(build_files)} build files")
