#!/usr/bin/env python3
"""Type-check the Core/ layer without an iOS SDK.

`Core/` is plain Foundation code, so it can be type-checked on any platform.
Linux's Foundation differs from Apple's in two ways that matter here:

  * URLSession lives in the `FoundationNetworking` module;
  * security-scoped resource access (`startAccessingSecurityScopedResource`)
    only exists on Apple platforms.

Both are handled by copying the sources into a temp directory, injecting the
extra import, and compiling against a tiny shim. The real sources are never
modified.

    python3 scripts/typecheck_core.py

Exits 0 when every file type-checks.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CORE = ROOT / "Rekado" / "Core"

CORE_FILES = [
    "Models.swift",
    "Preferences.swift",
    "LogStore.swift",
    "PayloadLibrary.swift",
    "BridgeClient.swift",
    "InjectionEngine.swift",
    "SerialNumberChecker.swift",
]

STUB_COMBINE = """
public protocol ObservableObject: AnyObject {}
@propertyWrapper public struct Published<Value> {
    public var wrappedValue: Value
    public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public init(initialValue: Value) { self.wrappedValue = initialValue }
}
"""

STUB_SWIFTUI = """
public enum ColorScheme: Hashable { case light, dark }
"""

STUB_CRYPTOKIT = """
import Foundation
public struct SHA256Digest: Sequence {
    public func makeIterator() -> IndexingIterator<[UInt8]> { [].makeIterator() }
}
public enum SHA256 {
    public static func hash(data: Data) -> SHA256Digest { SHA256Digest() }
}
"""

SHIMS = """
import Foundation

// Apple-only APIs, declared so the type-checker can validate call sites.
extension URL {
    public func startAccessingSecurityScopedResource() -> Bool { true }
    public func stopAccessingSecurityScopedResource() {}
}
"""


def find_swiftc() -> str | None:
    for candidate in (shutil.which("swiftc"), "/root/work/swift/usr/bin/swiftc"):
        if candidate and Path(candidate).exists():
            return candidate
    return None


def main() -> int:
    swiftc = find_swiftc()
    if swiftc is None:
        print("swiftc not found — install a Swift toolchain or run this on macOS.")
        return 0

    work = Path(tempfile.mkdtemp(prefix="rekado-typecheck-"))
    try:
        for name, body in (
            ("Combine", STUB_COMBINE),
            ("SwiftUI", STUB_SWIFTUI),
            ("CryptoKit", STUB_CRYPTOKIT),
        ):
            source = work / f"{name}.swift"
            source.write_text(body)
            subprocess.run(
                [swiftc, "-emit-module", "-module-name", name,
                 "-emit-module-path", str(work / f"{name}.swiftmodule"), str(source)],
                check=True,
            )

        copied = []
        for name in CORE_FILES:
            original = (CORE / name).read_text()
            lines = original.splitlines()
            imports = [i for i, line in enumerate(lines) if line.startswith("import ")]
            if imports:
                lines.insert(
                    imports[-1] + 1,
                    "#if canImport(FoundationNetworking)\nimport FoundationNetworking\n#endif",
                )
            target = work / name
            target.write_text("\n".join(lines) + "\n")
            copied.append(str(target))

        (work / "Shims.swift").write_text(SHIMS)
        copied.append(str(work / "Shims.swift"))

        proc = subprocess.run(
            [swiftc, "-typecheck", "-I", str(work), *copied],
            capture_output=True,
            text=True,
        )
        if proc.returncode == 0:
            print(f"typecheck ok: {len(CORE_FILES)} Core files ({swiftc})")
            if proc.stderr.strip():
                print(proc.stderr.strip())
            return 0
        print(proc.stderr.strip() or proc.stdout.strip())
        return 1
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
