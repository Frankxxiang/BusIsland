#!/usr/bin/env python3
"""Run the same Swift core tests on a Mac with only command-line tools.

XCTest ships with full Xcode, so this lightweight assertion adapter lets the
unchanged test cases execute against the real Swift sources without XCTest.
"""
from pathlib import Path
import os
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
tests = (ROOT / "Tests/TransitCoreTests/TransitCoreTests.swift").read_text()
tests = tests.replace("import XCTest", "import Foundation").replace("@testable import TransitCore", "")
tests = tests.replace('Bundle.module.url(forResource: name, withExtension: "pb", subdirectory: "Fixtures")!',
                      'URL(fileURLWithPath: ProcessInfo.processInfo.environment["BUS_ISLAND_FIXTURES"]!).appendingPathComponent(name + ".pb")')
methods = re.findall(r"func (test\w+)\(\)( throws)?", tests)
adapter = r'''
var failures = 0
class XCTestCase {}
func fail(_ message: String, _ file: StaticString, _ line: UInt) {
    failures += 1; print("FAIL \(file):\(line): \(message)")
}
func XCTAssertTrue(_ v: @autoclosure () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
    if !v() { fail("Expected true", file, line) }
}
func XCTAssertFalse(_ v: @autoclosure () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
    if v() { fail("Expected false", file, line) }
}
func XCTAssertEqual<T: Equatable>(_ a: T, _ b: T, file: StaticString = #filePath, line: UInt = #line) {
    if a != b { fail("\(a) != \(b)", file, line) }
}
func XCTAssertGreaterThan<T: Comparable>(_ a: T, _ b: T, file: StaticString = #filePath, line: UInt = #line) {
    if a <= b { fail("\(a) is not greater than \(b)", file, line) }
}
func XCTAssertThrowsError<T>(_ body: @autoclosure () throws -> T, file: StaticString = #filePath, line: UInt = #line) {
    do { _ = try body(); fail("Expected an error", file, line) } catch {}
}
'''
runner = '\nlet suite = TransitCoreTests()\n'
for name, throwing in methods:
    runner += f'do {{ {"try " if throwing else ""}suite.{name}(); print("Checked {name}") }}'
    if throwing:
        runner += f' catch {{ fail("{name}: \\(error)", #filePath, #line) }}'
    runner += "\n"
runner += f'print("{len(methods)} Swift core checks; \\(failures) assertion failures")\nexit(failures == 0 ? 0 : 1)\n'
with tempfile.TemporaryDirectory(prefix="bus-island-core-") as directory:
    temp = Path(directory)
    main = temp / "main.swift"
    main.write_text(adapter + "\n" + tests + runner)
    sources = sorted((ROOT / "Sources/TransitCore").glob("*.swift"))
    environment = dict(os.environ, BUS_ISLAND_FIXTURES=str(ROOT / "Tests/TransitCoreTests/Fixtures"))
    subprocess.run(["swiftc", "-module-cache-path", str(temp / "cache"), *map(str, sources), str(main), "-o", str(temp / "checks")], check=True, env=environment)
    subprocess.run([str(temp / "checks")], check=True, env=environment)
