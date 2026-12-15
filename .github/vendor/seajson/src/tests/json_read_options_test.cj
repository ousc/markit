package seajson.tests

import seajson.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class JsonReadOptionsTestSuite {

    @TestCase
    public func testParseJsonWithOptionsUsesFeatures(): Unit {
        let features = ArrayList<JsonReadFeature>()
        features.add(AllowTrailingComma)

        let options = JsonReadOptions(
            features: features,
            internObjectKeys: false,
            useBufferPool: false,
            keyPool: StringPool(),
            bufferPool: JsonBufferPool()
        )

        let value = parseJson("[1,2,]", options)
        match (value) {
            case JsonArrVal(items) => @Assert(items.size, 2)
            case _ => @Assert(false, true)
        }
    }

    @TestCase
    public func testParseJsonWithOptionsInternsObjectKeys(): Unit {
        let keyPool = StringPool()
        let options = JsonReadOptions(
            features: ArrayList<JsonReadFeature>(),
            internObjectKeys: true,
            useBufferPool: false,
            keyPool: keyPool,
            bufferPool: JsonBufferPool()
        )

        let value = parseJson("{\"name\":\"top\",\"nested\":{\"name\":\"inner\"}}", options)
        @Assert(keyPool.size(), 2)

        match (value) {
            case JsonObjVal(entries) =>
                @Assert(entries.size, 2)
                let (key1, _) = entries[0]
                let (key2, _) = entries[1]
                @Assert(key1, "name")
                @Assert(key2, "nested")
            case _ => @Assert(false, true)
        }
    }

    @TestCase
    public func testParseJsonViewWithOptionsInternsObjectKeys(): Unit {
        let keyPool = StringPool()
        let options = JsonReadOptions(
            features: ArrayList<JsonReadFeature>(),
            internObjectKeys: true,
            useBufferPool: false,
            keyPool: keyPool,
            bufferPool: JsonBufferPool()
        )

        let view = parseJsonView("{\"name\":\"top\",\"nested\":{\"name\":\"inner\"}}", options)
        @Assert(keyPool.size(), 2)

        let nested = jsonFieldView(view, "nested")
        match (nested) {
            case Some(innerView) =>
                let innerName = jsonFieldStringView(innerView, "name")
                match (innerName) {
                    case Some(nameView) => @Assert(nameView.equals("inner"), true)
                    case None => @Assert(false, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testParseJsonWithOptionsReturnsBorrowedBufferToPool(): Unit {
        let bufferPool = JsonBufferPool(1)
        let options = JsonReadOptions(
            features: ArrayList<JsonReadFeature>(),
            internObjectKeys: false,
            useBufferPool: true,
            keyPool: StringPool(),
            bufferPool: bufferPool
        )

        let value = parseJson("{\"msg\":\"hello\\nworld\"}", options)
        @Assert(bufferPool.pooledCount(), 1)

        match (value) {
            case JsonObjVal(entries) =>
                let (_, msgValue) = entries[0]
                match (msgValue) {
                    case JsonStrVal(s) => @Assert(s, "hello\nworld")
                    case _ => @Assert(false, true)
                }
            case _ => @Assert(false, true)
        }
    }

    // ── DiagnosticStrategy tests ─────────────────────────────────────

    @TestCase
    public func testFullDiagnosticsPreservesErrorDetails(): Unit {
        var errPath = ""
        var errLine: Int64 = -99
        var errCol: Int64 = -99
        var errOffset: Int64 = -99
        try {
            parseJson("{\"key\": }")
        } catch (e: JsonDecodeError) {
            errPath = e.path
            errLine = e.line
            errCol = e.column
            errOffset = e.offset
        } catch (_: Exception) {}
        @Assert(errPath, "$.key")
        @Assert(errLine >= 1, true)
        @Assert(errCol >= 1, true)
        @Assert(errOffset >= 0, true)
    }

    @TestCase
    public func testLightDiagnosticsDegradesErrorDetails(): Unit {
        let lightOptions = JsonReadOptions(
            features: ArrayList<JsonReadFeature>(),
            internObjectKeys: false,
            useBufferPool: false,
            keyPool: StringPool(),
            bufferPool: JsonBufferPool(),
            objectIndexMinFields: DEFAULT_OBJECT_INDEX_MIN_FIELDS,
            diagnosticStrategy: LightDiagnostics
        )
        var errPath = "unset"
        var errLine: Int64 = -99
        var errCol: Int64 = -99
        var errOffset: Int64 = -99
        try {
            parseJson("{\"key\": }", lightOptions)
        } catch (e: JsonDecodeError) {
            errPath = e.path
            errLine = e.line
            errCol = e.column
            errOffset = e.offset
        } catch (_: Exception) {}
        @Assert(errPath, "")
        @Assert(errLine, 0)
        @Assert(errCol, 0)
        @Assert(errOffset >= 0, true)
    }

    @TestCase
    public func testDiagnosticStrategyParseSuccessIdentity(): Unit {
        let lightOptions = JsonReadOptions(
            features: ArrayList<JsonReadFeature>(),
            internObjectKeys: false,
            useBufferPool: false,
            keyPool: StringPool(),
            bufferPool: JsonBufferPool(),
            objectIndexMinFields: DEFAULT_OBJECT_INDEX_MIN_FIELDS,
            diagnosticStrategy: LightDiagnostics
        )
        let json = "{\"a\": 1, \"b\": \"hello\"}"
        let fullResult = parseJson(json)
        let lightResult = parseJson(json, lightOptions)
        match (fullResult) {
            case JsonObjVal(entries) =>
                @Assert(entries.size, 2)
            case _ => @Assert(false, true)
        }
        match (lightResult) {
            case JsonObjVal(entries) =>
                @Assert(entries.size, 2)
            case _ => @Assert(false, true)
        }
    }

    @TestCase
    public func testDiagnosticStrategyParseFailureIdentity(): Unit {
        let lightOptions = JsonReadOptions(
            features: ArrayList<JsonReadFeature>(),
            internObjectKeys: false,
            useBufferPool: false,
            keyPool: StringPool(),
            bufferPool: JsonBufferPool(),
            objectIndexMinFields: DEFAULT_OBJECT_INDEX_MIN_FIELDS,
            diagnosticStrategy: LightDiagnostics
        )
        var fullCaught = false
        var lightCaught = false
        var fullKind: ?JsonErrorKind = None
        var lightKind: ?JsonErrorKind = None
        try {
            parseJson("{invalid}")
        } catch (e: JsonDecodeError) {
            fullCaught = true
            fullKind = Some(e.kind)
        } catch (_: Exception) {}
        try {
            parseJson("{invalid}", lightOptions)
        } catch (e: JsonDecodeError) {
            lightCaught = true
            lightKind = Some(e.kind)
        } catch (_: Exception) {}
        @Assert(fullCaught, true)
        @Assert(lightCaught, true)
        match (fullKind) {
            case Some(k) =>
                match (k) {
                    case JsonErrSyntax =>
                        match (lightKind) {
                            case Some(JsonErrSyntax) => @Assert(true, true)
                            case _ => @Assert(false, true)
                        }
                    case _ =>
                        match (lightKind) {
                            case Some(_) => @Assert(true, true)
                            case _ => @Assert(false, true)
                        }
                }
            case None => @Assert(false, true)
        }
    }
}
