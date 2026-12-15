package seajson.tests

import seajson.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class JsonObjectIndexTestSuite {

    @TestCase
    public func testJsonObjectIndexBasicFields(): Unit {
        let value = parseJson("{\"name\":\"SeaJson\",\"count\":42,\"active\":true,\"pi\":3.14}")

        match (jsonBuildObjectIndex(value)) {
            case Some(index) =>
                @Assert(index.size(), 4)
                @Assert(index.contains("name"), true)
                @Assert(index.contains("missing"), false)

                match (index.stringField("name")) {
                    case Some(v) => @Assert(v, "SeaJson")
                    case None => @Assert(false, true)
                }

                match (index.intField("count")) {
                    case Some(v) => @Assert(v, 42)
                    case None => @Assert(false, true)
                }

                match (index.boolField("active")) {
                    case Some(v) => @Assert(v, true)
                    case None => @Assert(false, true)
                }

                match (index.floatField("pi")) {
                    case Some(v) => @Assert(v > 3.1 && v < 3.2, true)
                    case None => @Assert(false, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectIndexNestedObject(): Unit {
        let value = parseJson("{\"meta\":{\"group\":\"g1\",\"code\":7},\"tags\":[\"a\",\"b\"]}")

        match (jsonBuildObjectIndex(value)) {
            case Some(index) =>
                match (index.nestedObjectIndex("meta")) {
                    case Some(metaIndex) =>
                        match (metaIndex.stringField("group")) {
                            case Some(v) => @Assert(v, "g1")
                            case None => @Assert(false, true)
                        }

                        match (metaIndex.intField("code")) {
                            case Some(v) => @Assert(v, 7)
                            case None => @Assert(false, true)
                        }
                    case None => @Assert(false, true)
                }

                match (index.arrayField("tags")) {
                    case Some(JsonArrVal(items)) => @Assert(items.size, 2)
                    case _ => @Assert(false, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectIndexKeepsFirstDuplicateKey(): Unit {
        let entries = ArrayList<(String, JsonValue)>()
        entries.add(("dup", jsonInt(1)))
        entries.add(("dup", jsonInt(2)))
        entries.add(("dup", jsonInt(3)))

        match (jsonBuildObjectIndex(jsonObj(entries))) {
            case Some(index) =>
                match (index.intField("dup")) {
                    case Some(v) => @Assert(v, 1)
                    case None => @Assert(false, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectIndexOnNonObjectReturnsNone(): Unit {
        match (jsonBuildObjectIndex(parseJson("[1,2,3]"))) {
            case Some(_) => @Assert(false, true)
            case None => @Assert(true, true)
        }
    }

    // ========================================================================
    // OD-I1: Failure-path tests for gated economics
    // ========================================================================

    @TestCase
    public func testJsonObjectIndexEmpty(): Unit {
        match (jsonBuildObjectIndex(parseJson("{}"))) {
            case Some(index) =>
                @Assert(index.size(), 0)
                @Assert(index.contains("anything"), false)
                match (index.field("anything")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectIndexTypeMismatch(): Unit {
        let value = parseJson("{\"str\":\"hello\",\"num\":42,\"flag\":true,\"arr\":[1,2]}")

        match (jsonBuildObjectIndex(value)) {
            case Some(index) =>
                // intField on string returns None
                match (index.intField("str")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // stringField on number returns None
                match (index.stringField("num")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // boolField on array returns None
                match (index.boolField("arr")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // objectField on string returns None
                match (index.objectField("str")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // arrayField on number returns None
                match (index.arrayField("num")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // floatField on bool returns None (bool is not float)
                match (index.floatField("flag")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectIndexBelowThresholdLinearScan(): Unit {
        // 3 fields < DEFAULT_OBJECT_INDEX_MIN_FIELDS (16) → linear scan fallback
        let value = parseJson("{\"a\":1,\"b\":\"two\",\"c\":true}")

        match (jsonBuildObjectIndex(value)) {
            case Some(index) =>
                @Assert(index.size(), 3)
                @Assert(index.contains("a"), true)
                @Assert(index.contains("missing"), false)

                match (index.intField("a")) {
                    case Some(v) => @Assert(v, 1)
                    case None => @Assert(false, true)
                }
                match (index.stringField("b")) {
                    case Some(v) => @Assert(v, "two")
                    case None => @Assert(false, true)
                }
                match (index.boolField("c")) {
                    case Some(v) => @Assert(v, true)
                    case None => @Assert(false, true)
                }
                // Missing field returns None
                match (index.field("z")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectIndexAboveThresholdHashMap(): Unit {
        // 20 fields >= DEFAULT_OBJECT_INDEX_MIN_FIELDS (16) → HashMap build
        let sb = StringBuilder()
        sb.append("{")
        var i: Int64 = 0
        while (i < 20) {
            if (i > 0) { sb.append(",") }
            sb.append("\"k")
            sb.append(Int64(i).toString())
            sb.append("\":")
            sb.append(Int64(i + 100).toString())
            i += 1
        }
        sb.append("}")

        let value = parseJson(sb.toString())
        match (jsonBuildObjectIndex(value)) {
            case Some(index) =>
                @Assert(index.size(), 20)
                @Assert(index.contains("k0"), true)
                @Assert(index.contains("k19"), true)
                @Assert(index.contains("missing"), false)

                match (index.intField("k0")) {
                    case Some(v) => @Assert(v, 100)
                    case None => @Assert(false, true)
                }
                match (index.intField("k19")) {
                    case Some(v) => @Assert(v, 119)
                    case None => @Assert(false, true)
                }
                // Missing field returns None via HashMap path
                match (index.field("k99")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectIndexCustomMinFields(): Unit {
        // 10 fields with minFields=5 (threshold met) → HashMap build
        // Use direct constructor with custom threshold (avoids JsonReadOptions full-named-param issue)
        let entries = ArrayList<(String, JsonValue)>()
        entries.add(("f0", jsonInt(0)))
        entries.add(("f1", jsonInt(1)))
        entries.add(("f2", jsonInt(2)))
        entries.add(("f3", jsonInt(3)))
        entries.add(("f4", jsonInt(4)))
        entries.add(("f5", jsonInt(5)))
        entries.add(("f6", jsonInt(6)))
        entries.add(("f7", jsonInt(7)))
        entries.add(("f8", jsonInt(8)))
        entries.add(("f9", jsonInt(9)))

        let index = JsonObjectIndex(entries, minFields: 5)
        @Assert(index.size(), 10)
        @Assert(index.contains("f0"), true)
        @Assert(index.contains("f9"), true)
        match (index.intField("f5")) {
            case Some(v) => @Assert(v, 5)
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectViewIndexBasicFields(): Unit {
        let value = parseJsonView("{\"name\":\"SeaJson\",\"count\":42,\"active\":true,\"pi\":3.14}")

        match (jsonBuildObjectViewIndex(value)) {
            case Some(index) =>
                @Assert(index.size(), 4)
                @Assert(index.contains("name"), true)
                @Assert(index.contains("missing"), false)

                match (index.stringField("name")) {
                    case Some(v) => @Assert(v.equals("SeaJson"), true)
                    case None => @Assert(false, true)
                }

                match (index.intField("count")) {
                    case Some(v) => @Assert(v, 42)
                    case None => @Assert(false, true)
                }

                match (index.boolField("active")) {
                    case Some(v) => @Assert(v, true)
                    case None => @Assert(false, true)
                }

                match (index.floatField("pi")) {
                    case Some(v) => @Assert(v > 3.1 && v < 3.2, true)
                    case None => @Assert(false, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectViewIndexNestedObject(): Unit {
        let value = parseJsonView("{\"meta\":{\"group\":\"g1\",\"code\":7},\"tags\":[\"a\",\"b\"]}")

        match (jsonBuildObjectViewIndex(value)) {
            case Some(index) =>
                match (index.nestedObjectIndex("meta")) {
                    case Some(metaIndex) =>
                        match (metaIndex.stringField("group")) {
                            case Some(v) => @Assert(v.equals("g1"), true)
                            case None => @Assert(false, true)
                        }

                        match (metaIndex.intField("code")) {
                            case Some(v) => @Assert(v, 7)
                            case None => @Assert(false, true)
                        }
                    case None => @Assert(false, true)
                }

                match (index.arrayField("tags")) {
                    case Some(JsonArrViewVal(items)) => @Assert(items.size, 2)
                    case _ => @Assert(false, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectViewIndexKeepsFirstDuplicateKey(): Unit {
        let value = parseJsonView("{\"dup\":1,\"dup\":2,\"dup\":3}")

        match (jsonBuildObjectViewIndex(value)) {
            case Some(index) =>
                match (index.intField("dup")) {
                    case Some(v) => @Assert(v, 1)
                    case None => @Assert(false, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectViewIndexOnNonObjectReturnsNone(): Unit {
        match (jsonBuildObjectViewIndex(parseJsonView("[1,2,3]"))) {
            case Some(_) => @Assert(false, true)
            case None => @Assert(true, true)
        }
    }

    // ========================================================================
    // OD-I1: Failure-path tests for gated economics (View equivalents)
    // ========================================================================

    @TestCase
    public func testJsonObjectViewIndexEmpty(): Unit {
        match (jsonBuildObjectViewIndex(parseJsonView("{}"))) {
            case Some(index) =>
                @Assert(index.size(), 0)
                @Assert(index.contains("anything"), false)
                match (index.field("anything")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectViewIndexTypeMismatch(): Unit {
        let value = parseJsonView("{\"str\":\"hello\",\"num\":42,\"flag\":true,\"arr\":[1,2]}")

        match (jsonBuildObjectViewIndex(value)) {
            case Some(index) =>
                // intField on string returns None
                match (index.intField("str")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // stringField on number returns None
                match (index.stringField("num")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // boolField on array returns None
                match (index.boolField("arr")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // objectField on string returns None
                match (index.objectField("str")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // arrayField on number returns None
                match (index.arrayField("num")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
                // floatField on bool returns None
                match (index.floatField("flag")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectViewIndexBelowThresholdLinearScan(): Unit {
        // 3 fields < DEFAULT_OBJECT_INDEX_MIN_FIELDS (16) → linear scan fallback
        let value = parseJsonView("{\"a\":1,\"b\":\"two\",\"c\":true}")

        match (jsonBuildObjectViewIndex(value)) {
            case Some(index) =>
                @Assert(index.size(), 3)
                @Assert(index.contains("a"), true)
                @Assert(index.contains("missing"), false)

                match (index.intField("a")) {
                    case Some(v) => @Assert(v, 1)
                    case None => @Assert(false, true)
                }
                match (index.stringField("b")) {
                    case Some(v) => @Assert(v.equals("two"), true)
                    case None => @Assert(false, true)
                }
                match (index.boolField("c")) {
                    case Some(v) => @Assert(v, true)
                    case None => @Assert(false, true)
                }
                // Missing field returns None
                match (index.field("z")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectViewIndexAboveThresholdHashMap(): Unit {
        // 20 fields >= DEFAULT_OBJECT_INDEX_MIN_FIELDS (16) → HashMap build
        let sb = StringBuilder()
        sb.append("{")
        var vi: Int64 = 0
        while (vi < 20) {
            if (vi > 0) { sb.append(",") }
            sb.append("\"k")
            sb.append(Int64(vi).toString())
            sb.append("\":")
            sb.append(Int64(vi + 100).toString())
            vi += 1
        }
        sb.append("}")
        let value = parseJsonView(sb.toString())

        match (jsonBuildObjectViewIndex(value)) {
            case Some(index) =>
                @Assert(index.size(), 20)
                @Assert(index.contains("k0"), true)
                @Assert(index.contains("k19"), true)
                @Assert(index.contains("missing"), false)

                match (index.intField("k0")) {
                    case Some(v) => @Assert(v, 100)
                    case None => @Assert(false, true)
                }
                match (index.intField("k19")) {
                    case Some(v) => @Assert(v, 119)
                    case None => @Assert(false, true)
                }
                // Missing field returns None via HashMap path
                match (index.field("k99")) {
                    case Some(_) => @Assert(false, true)
                    case None => @Assert(true, true)
                }
            case None => @Assert(false, true)
        }
    }

    @TestCase
    public func testJsonObjectViewIndexCustomMinFields(): Unit {
        // 10 fields with minFields=5 (threshold met) → HashMap build
        // Use parseJsonView + match to extract entries for direct construction
        let value = parseJsonView("{\"f0\":0,\"f1\":1,\"f2\":2,\"f3\":3,\"f4\":4,\"f5\":5,\"f6\":6,\"f7\":7,\"f8\":8,\"f9\":9}")
        match (value) {
            case JsonObjViewVal(entries) =>
                let index = JsonObjectViewIndex(entries, minFields: 5)
                @Assert(index.size(), 10)
                @Assert(index.contains("f0"), true)
                @Assert(index.contains("f9"), true)
                match (index.intField("f5")) {
                    case Some(v) => @Assert(v, 5)
                    case None => @Assert(false, true)
                }
            case _ => @Assert(false, true)
        }
    }
}
