package seajson

// Keep one root-package test so the current Cangjie nightly reliably discovers
// and runs the seajson.tests subpackage suites during `cjpm test`.
import std.unittest.*
import std.unittest.testmacro.*

@Test
public func seajsonRootPackageSmokeTest(): Unit {
    let value = parseJson("{\"ok\":true}")
    @Assert(isJsonObject(value), true)
    @Assert(jsonFieldBoolOr(value, "ok", false), true)
}
