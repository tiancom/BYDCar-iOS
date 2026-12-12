#!/usr/bin/env python3
"""Generate Rekado.xcodeproj/project.pbxproj from the source tree.

Keeping the project file generated (instead of hand edited) means adding a Swift
file is a one line change: drop it in the folder and re-run this script.

    python3 scripts/generate_project.py
"""
from __future__ import annotations

import hashlib
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "Rekado.xcodeproj"
BUNDLE_ID = "com.pavelrekun.rekado.ios"
APP_NAME = "Rekado"

SWIFT_FILES = [
    "App/RekadoApp.swift",
    "App/RootView.swift",
    "Core/Models.swift",
    "Core/Preferences.swift",
    "Core/LogStore.swift",
    "Core/PayloadLibrary.swift",
    "Core/SerialNumberChecker.swift",
    "Core/BridgeClient.swift",
    "Core/InjectionEngine.swift",
    "Design/DesignSystem.swift",
    "Features/Payloads/PayloadsView.swift",
    "Features/Payloads/DownloadPayloadSheet.swift",
    "Features/Payloads/InjectView.swift",
    "Features/Tools/ToolsView.swift",
    "Features/Serial/SerialCheckerView.swift",
    "Features/Serial/BarcodeScannerView.swift",
    "Features/Guide/GuideView.swift",
    "Features/Logs/LogsView.swift",
    "Features/Settings/SettingsView.swift",
    "Features/About/AboutView.swift",
]


def oid(key: str) -> str:
    return hashlib.md5(key.encode()).hexdigest()[:24].upper()


def build() -> str:
    lines: list[str] = []
    add = lines.append

    sources_ids = [oid(f"build/{path}") for path in SWIFT_FILES]
    ref_ids = {path: oid(f"ref/{path}") for path in SWIFT_FILES}

    assets_ref = oid("ref/Assets.xcassets")
    assets_build = oid("build/Assets.xcassets")
    payloads_ref = oid("ref/Resources/Payloads")
    payloads_build = oid("build/Resources/Payloads")
    plist_ref = oid("ref/Info.plist")
    privacy_ref = oid("ref/PrivacyInfo.xcprivacy")
    privacy_build = oid("build/PrivacyInfo.xcprivacy")

    app_product_ref = oid("ref/product/app")
    target_id = oid("target/app")
    project_id = oid("project")
    main_group = oid("group/main")
    products_group = oid("group/products")
    app_group = oid("group/app")
    resources_group = oid("group/resources")
    sources_phase = oid("phase/sources")
    frameworks_phase = oid("phase/frameworks")
    resources_phase = oid("phase/resources")
    project_configs = oid("config/list/project")
    target_configs = oid("config/list/target")
    project_debug = oid("config/project/debug")
    project_release = oid("config/project/release")
    target_debug = oid("config/target/debug")
    target_release = oid("config/target/release")

    add("// !$*UTF8*$!")
    add("{")
    add("\tarchiveVersion = 1;")
    add("\tclasses = {")
    add("\t};")
    add("\tobjectVersion = 56;")
    add("\tobjects = {")
    add("")

    # PBXBuildFile
    add("/* Begin PBXBuildFile section */")
    for path, bid in zip(SWIFT_FILES, sources_ids):
        name = os.path.basename(path)
        add(f"\t\t{bid} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {ref_ids[path]} /* {name} */; }};")
    add(f"\t\t{assets_build} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {assets_ref} /* Assets.xcassets */; }};")
    add(f"\t\t{payloads_build} /* Payloads in Resources */ = {{isa = PBXBuildFile; fileRef = {payloads_ref} /* Payloads */; }};")
    add(f"\t\t{privacy_build} /* PrivacyInfo.xcprivacy in Resources */ = {{isa = PBXBuildFile; fileRef = {privacy_ref} /* PrivacyInfo.xcprivacy */; }};")
    add("/* End PBXBuildFile section */")
    add("")

    # PBXFileReference
    add("/* Begin PBXFileReference section */")
    add(f"\t\t{app_product_ref} /* {APP_NAME}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = {APP_NAME}.app; sourceTree = BUILT_PRODUCTS_DIR; }};")
    for path in SWIFT_FILES:
        name = os.path.basename(path)
        add(f"\t\t{ref_ids[path]} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = \"<group>\"; }};")
    add(f"\t\t{assets_ref} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = \"<group>\"; }};")
    add(f"\t\t{payloads_ref} /* Payloads */ = {{isa = PBXFileReference; lastKnownFileType = folder; path = Payloads; sourceTree = \"<group>\"; }};")
    add(f"\t\t{plist_ref} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = \"<group>\"; }};")
    add(f"\t\t{privacy_ref} /* PrivacyInfo.xcprivacy */ = {{isa = PBXFileReference; lastKnownFileType = text.xml; path = PrivacyInfo.xcprivacy; sourceTree = \"<group>\"; }};")
    add("/* End PBXFileReference section */")
    add("")

    # PBXFrameworksBuildPhase
    add("/* Begin PBXFrameworksBuildPhase section */")
    add(f"\t\t{frameworks_phase} /* Frameworks */ = {{")
    add("\t\t\tisa = PBXFrameworksBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXFrameworksBuildPhase section */")
    add("")

    # PBXGroup
    add("/* Begin PBXGroup section */")

    add(f"\t\t{main_group} = {{")
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add(f"\t\t\t\t{app_group} /* Rekado */,")
    add(f"\t\t\t\t{products_group} /* Products */,")
    add("\t\t\t);")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    add(f"\t\t{products_group} /* Products */ = {{")
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add(f"\t\t\t\t{app_product_ref} /* {APP_NAME}.app */,")
    add("\t\t\t);")
    add(f"\t\t\tname = Products;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    add(f"\t\t{app_group} /* Rekado */ = {{")
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    for sub in ("App", "Core", "Design", "Features"):
        add(f"\t\t\t\t{oid('group/' + sub)} /* {sub} */,")
    add(f"\t\t\t\t{assets_ref} /* Assets.xcassets */,")
    add(f"\t\t\t\t{resources_group} /* Resources */,")
    add(f"\t\t\t\t{plist_ref} /* Info.plist */,")
    add(f"\t\t\t\t{privacy_ref} /* PrivacyInfo.xcprivacy */,")
    add("\t\t\t);")
    add("\t\t\tpath = Rekado;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    add(f"\t\t{resources_group} /* Resources */ = {{")
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add(f"\t\t\t\t{payloads_ref} /* Payloads */,")
    add("\t\t\t);")
    add("\t\t\tpath = Resources;")
    add("\t\t\tsourceTree = \"<group>\";")
    add("\t\t};")

    # group tree: every directory that holds sources, nested as on disk
    files_by_dir: dict[str, list[str]] = {}
    for path in SWIFT_FILES:
        files_by_dir.setdefault(os.path.dirname(path), []).append(path)

    dirs = set(files_by_dir)
    for dir_path in list(dirs):
        parts = dir_path.split("/")
        for index in range(1, len(parts)):
            dirs.add("/".join(parts[:index]))

    children_of: dict[str, list[str]] = {d: [] for d in dirs}
    roots: list[str] = []
    for dir_path in sorted(dirs):
        if "/" in dir_path:
            children_of[dir_path.rsplit("/", 1)[0]].append(dir_path)
        else:
            roots.append(dir_path)

    def emit_group(dir_path: str) -> None:
        gid = oid("group/" + dir_path)
        leaf = dir_path.rsplit("/", 1)[-1]
        add(f"\t\t{gid} /* {leaf} */ = {{")
        add("\t\t\tisa = PBXGroup;")
        add("\t\t\tchildren = (")
        for child in sorted(children_of[dir_path]):
            add(f"\t\t\t\t{oid('group/' + child)} /* {child.rsplit('/', 1)[-1]} */,")
        for path in files_by_dir.get(dir_path, []):
            add(f"\t\t\t\t{ref_ids[path]} /* {os.path.basename(path)} */,")
        add("\t\t\t);")
        add(f"\t\t\tpath = {leaf};")
        add("\t\t\tsourceTree = \"<group>\";")
        add("\t\t};")

    for dir_path in sorted(dirs):
        emit_group(dir_path)
    add("/* End PBXGroup section */")
    add("")

    # PBXNativeTarget
    add("/* Begin PBXNativeTarget section */")
    add(f"\t\t{target_id} /* {APP_NAME} */ = {{")
    add("\t\t\tisa = PBXNativeTarget;")
    add(f"\t\t\tbuildConfigurationList = {target_configs} /* Build configuration list for PBXNativeTarget \"{APP_NAME}\" */;")
    add("\t\t\tbuildPhases = (")
    add(f"\t\t\t\t{sources_phase} /* Sources */,")
    add(f"\t\t\t\t{frameworks_phase} /* Frameworks */,")
    add(f"\t\t\t\t{resources_phase} /* Resources */,")
    add("\t\t\t);")
    add("\t\t\tbuildRules = (")
    add("\t\t\t);")
    add("\t\t\tdependencies = (")
    add("\t\t\t);")
    add(f"\t\t\tname = {APP_NAME};")
    add(f"\t\t\tproductName = {APP_NAME};")
    add(f"\t\t\tproductReference = {app_product_ref} /* {APP_NAME}.app */;")
    add("\t\t\tproductType = \"com.apple.product-type.application\";")
    add("\t\t};")
    add("/* End PBXNativeTarget section */")
    add("")

    # PBXProject
    add("/* Begin PBXProject section */")
    add(f"\t\t{project_id} /* Project object */ = {{")
    add("\t\t\tisa = PBXProject;")
    add("\t\t\tattributes = {")
    add("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    add("\t\t\t\tLastSwiftUpdateCheck = 1600;")
    add("\t\t\t\tLastUpgradeCheck = 1600;")
    add("\t\t\t\tTargetAttributes = {")
    add(f"\t\t\t\t\t{target_id} = {{")
    add("\t\t\t\t\t\tCreatedOnToolsVersion = 16.0;")
    add("\t\t\t\t\t};")
    add("\t\t\t\t};")
    add("\t\t\t};")
    add(f"\t\t\tbuildConfigurationList = {project_configs} /* Build configuration list for PBXProject \"{APP_NAME}\" */;")
    add("\t\t\tcompatibilityVersion = \"Xcode 14.0\";")
    add("\t\t\tdevelopmentRegion = en;")
    add("\t\t\thasScannedForEncodings = 0;")
    add("\t\t\tknownRegions = (")
    add("\t\t\t\ten,")
    add("\t\t\t\tBase,")
    add("\t\t\t);")
    add(f"\t\t\tmainGroup = {main_group};")
    add(f"\t\t\tproductRefGroup = {products_group} /* Products */;")
    add("\t\t\tprojectDirPath = \"\";")
    add("\t\t\tprojectRoot = \"\";")
    add("\t\t\ttargets = (")
    add(f"\t\t\t\t{target_id} /* {APP_NAME} */,")
    add("\t\t\t);")
    add("\t\t};")
    add("/* End PBXProject section */")
    add("")

    # PBXResourcesBuildPhase
    add("/* Begin PBXResourcesBuildPhase section */")
    add(f"\t\t{resources_phase} /* Resources */ = {{")
    add("\t\t\tisa = PBXResourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    add(f"\t\t\t\t{assets_build} /* Assets.xcassets in Resources */,")
    add(f"\t\t\t\t{payloads_build} /* Payloads in Resources */,")
    add(f"\t\t\t\t{privacy_build} /* PrivacyInfo.xcprivacy in Resources */,")
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXResourcesBuildPhase section */")
    add("")

    # PBXSourcesBuildPhase
    add("/* Begin PBXSourcesBuildPhase section */")
    add(f"\t\t{sources_phase} /* Sources */ = {{")
    add("\t\t\tisa = PBXSourcesBuildPhase;")
    add("\t\t\tbuildActionMask = 2147483647;")
    add("\t\t\tfiles = (")
    for path, bid in zip(SWIFT_FILES, sources_ids):
        add(f"\t\t\t\t{bid} /* {os.path.basename(path)} in Sources */,")
    add("\t\t\t);")
    add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    add("\t\t};")
    add("/* End PBXSourcesBuildPhase section */")
    add("")

    # XCBuildConfiguration
    add("/* Begin XCBuildConfiguration section */")

    common_project = [
        "ALWAYS_SEARCH_USER_PATHS = NO;",
        "CLANG_ANALYZER_NONNULL = YES;",
        "CLANG_ENABLE_MODULES = YES;",
        "CLANG_ENABLE_OBJC_ARC = YES;",
        "CLANG_WARN_BOOL_CONVERSION = YES;",
        "CLANG_WARN_DOCUMENTATION_COMMENTS = YES;",
        "CLANG_WARN_EMPTY_BODY = YES;",
        "CLANG_WARN_UNREACHABLE_CODE = YES;",
        "COPY_PHASE_STRIP = NO;",
        "ENABLE_STRICT_OBJC_MSGSEND = YES;",
        "ENABLE_USER_SCRIPT_SANDBOXING = NO;",
        "GCC_C_LANGUAGE_STANDARD = gnu17;",
        "GCC_NO_COMMON_BLOCKS = YES;",
        "GCC_WARN_UNDECLARED_SELECTOR = YES;",
        "GCC_WARN_UNINITIALIZED_AUTOS = YES;",
        "GCC_WARN_UNUSED_FUNCTION = YES;",
        "GCC_WARN_UNUSED_VARIABLE = YES;",
        "IPHONEOS_DEPLOYMENT_TARGET = 17.0;",
        "MTL_FAST_MATH = YES;",
        "SDKROOT = iphoneos;",
        "SWIFT_STRICT_CONCURRENCY = minimal;",
        "SWIFT_VERSION = 5.0;",
    ]

    add(f"\t\t{project_debug} /* Debug */ = {{")
    add("\t\t\tisa = XCBuildConfiguration;")
    add("\t\t\tbuildSettings = {")
    for setting in common_project:
        add(f"\t\t\t\t{setting}")
    add("\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;")
    add("\t\t\t\tENABLE_TESTABILITY = YES;")
    add("\t\t\t\tGCC_DYNAMIC_NO_PIC = NO;")
    add("\t\t\t\tGCC_OPTIMIZATION_LEVEL = 0;")
    add("\t\t\t\tGCC_PREPROCESSOR_DEFINITIONS = (")
    add("\t\t\t\t\t\"DEBUG=1\",")
    add("\t\t\t\t\t\"$(inherited)\",")
    add("\t\t\t\t);")
    add("\t\t\t\tONLY_ACTIVE_ARCH = YES;")
    add("\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;")
    add("\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-Onone\";")
    add("\t\t\t};")
    add("\t\t\tname = Debug;")
    add("\t\t};")

    add(f"\t\t{project_release} /* Release */ = {{")
    add("\t\t\tisa = XCBuildConfiguration;")
    add("\t\t\tbuildSettings = {")
    for setting in common_project:
        add(f"\t\t\t\t{setting}")
    add("\t\t\t\tDEBUG_INFORMATION_FORMAT = \"dwarf-with-dsym\";")
    add("\t\t\t\tENABLE_NS_ASSERTIONS = NO;")
    add("\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;")
    add("\t\t\t\tVALIDATE_PRODUCT = YES;")
    add("\t\t\t};")
    add("\t\t\tname = Release;")
    add("\t\t};")

    target_settings = [
        "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;",
        "CODE_SIGN_STYLE = Automatic;",
        "CURRENT_PROJECT_VERSION = 121;",
        "ENABLE_PREVIEWS = YES;",
        "GENERATE_INFOPLIST_FILE = NO;",
        "INFOPLIST_FILE = Rekado/Info.plist;",
        "LD_RUNPATH_SEARCH_PATHS = (",
        "\t\"$(inherited)\",",
        "\t\"@executable_path/Frameworks\",",
        ");",
        "MARKETING_VERSION = 5.4;",
        "PRODUCT_BUNDLE_IDENTIFIER = " + BUNDLE_ID + ";",
        "PRODUCT_NAME = \"$(TARGET_NAME)\";",
        "SUPPORTED_PLATFORMS = \"iphoneos iphonesimulator\";",
        "SUPPORTS_MACCATALYST = NO;",
        "SWIFT_EMIT_LOC_STRINGS = YES;",
        "TARGETED_DEVICE_FAMILY = 1;",
    ]

    for config_id, name in ((target_debug, "Debug"), (target_release, "Release")):
        add(f"\t\t{config_id} /* {name} */ = {{")
        add("\t\t\tisa = XCBuildConfiguration;")
        add("\t\t\tbuildSettings = {")
        for setting in target_settings:
            add("\t\t\t\t" + setting)
        add("\t\t\t};")
        add(f"\t\t\tname = {name};")
        add("\t\t};")

    add("/* End XCBuildConfiguration section */")
    add("")

    # XCConfigurationList
    add("/* Begin XCConfigurationList section */")
    add(f"\t\t{project_configs} /* Build configuration list for PBXProject \"{APP_NAME}\" */ = {{")
    add("\t\t\tisa = XCConfigurationList;")
    add("\t\t\tbuildConfigurations = (")
    add(f"\t\t\t\t{project_debug} /* Debug */,")
    add(f"\t\t\t\t{project_release} /* Release */,")
    add("\t\t\t);")
    add("\t\t\tdefaultConfigurationIsVisible = 0;")
    add("\t\t\tdefaultConfigurationName = Release;")
    add("\t\t};")
    add(f"\t\t{target_configs} /* Build configuration list for PBXNativeTarget \"{APP_NAME}\" */ = {{")
    add("\t\t\tisa = XCConfigurationList;")
    add("\t\t\tbuildConfigurations = (")
    add(f"\t\t\t\t{target_debug} /* Debug */,")
    add(f"\t\t\t\t{target_release} /* Release */,")
    add("\t\t\t);")
    add("\t\t\tdefaultConfigurationIsVisible = 0;")
    add("\t\t\tdefaultConfigurationName = Release;")
    add("\t\t};")
    add("/* End XCConfigurationList section */")
    add("")

    add("\t};")
    add(f"\trootObject = {project_id} /* Project object */;")
    add("}")
    return "\n".join(lines) + "\n"


def main() -> None:
    PROJECT.mkdir(parents=True, exist_ok=True)
    (PROJECT / "project.pbxproj").write_text(build())
    scheme_dir = PROJECT / "xcshareddata" / "xcschemes"
    scheme_dir.mkdir(parents=True, exist_ok=True)
    print(f"wrote {PROJECT / 'project.pbxproj'}")


if __name__ == "__main__":
    main()
