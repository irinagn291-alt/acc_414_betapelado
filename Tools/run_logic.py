from pathlib import Path
import os
import re
import subprocess
import tempfile

project = Path(__file__).resolve().parents[1]
model = (project / "Sources/KoraData.swift").read_text().replace("import ActivityKit", "").split("struct vCount:")[0]
sources = [model] + [(project / "Sources" / name).read_text() for name in ("League.swift", "MatchRotation.swift")]
tests = (project / "Tests/NiloChecks.swift").read_text().split(" @MainActor func")[0] + "\n}"
methods = re.findall(r"^ func (test\w+)\(\)( throws)?", tests, re.MULTILINE)
harness = """
class XCTestCase {}
func check(_ valid: Bool, _ line: Int) {
    if !valid { print("FAIL on generated test line \\(line)"); exit(1) }
}
func XCTAssertTrue(_ value: Bool, line: Int = #line) { check(value, line) }
func XCTAssertFalse(_ value: Bool, line: Int = #line) { check(!value, line) }
func XCTAssertNil<T>(_ value: T?, line: Int = #line) { check(value == nil, line) }
func XCTAssertEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: T, line: Int = #line) {
    check((try? a()) == b, line)
}
func XCTUnwrap<T>(_ value: T?, line: Int = #line) throws -> T {
    guard let value else { print("Missing value on generated test line \\(line)"); exit(1) }
    return value
}
"""
tests = tests.replace("import XCTest", harness)
suite = "\n".join(f'{"try " if throws else ""}suite.{name}(); print("PASS {name}")' for name, throws in methods)
script = "\n".join(sources + [tests, "let suite = nChecks()", suite])
env = dict(os.environ, DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer")
with tempfile.TemporaryDirectory(prefix="betapelado-host-") as directory:
    env["CLANG_MODULE_CACHE_PATH"] = str(Path(directory) / "Cache")
    main = Path(directory) / "main.swift"
    main.write_text(script)
    result = subprocess.run(["swift", str(main)], env=env)
raise SystemExit(result.returncode)
