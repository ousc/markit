package seajson.tests

import seajson.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class JsonFastReaderTestSuite {

    @TestCase
    public func testFastParseObject(): Unit {
        let result = parseJsonFast("{\"name\":\"SeaJson\",\"version\":1,\"active\":true}")
        @Assert(result.byteCount > 0, true)
        @Assert(result.objectCount, 1)
        @Assert(result.stringCount, 4)
        @Assert(result.numberCount, 1)
    }

    @TestCase
    public func testFastParseNestedArray(): Unit {
        let result = parseJsonFast("{\"items\":[1,2,{\"ok\":false}],\"tail\":null}")
        @Assert(result.objectCount, 2)
        @Assert(result.arrayCount, 1)
        @Assert(result.valueCount > 5, true)
    }

    @TestCase
    public func testFastParseTopLevelScalar(): Unit {
        let result = parseJsonFast("\"hello\\nworld\"")
        @Assert(result.valueCount, 1)
        @Assert(result.stringCount, 1)
    }

    @TestCase
    public func testValidateFastAcceptsNumbers(): Unit {
        @Assert(validateJsonFast("-12.34e+5"), true)
    }

    @TestCase
    public func testFastRejectsTrailingContent(): Unit {
        @Assert(validateJsonFast("{\"a\":1}x"), false)
    }

    @TestCase
    public func testFastRejectsTrailingCommaObject(): Unit {
        @Assert(validateJsonFast("{\"a\":1,}"), false)
    }

    @TestCase
    public func testFastRejectsTrailingCommaArray(): Unit {
        @Assert(validateJsonFast("[1,]"), false)
    }

    @TestCase
    public func testFastRejectsLeadingZero(): Unit {
        @Assert(validateJsonFast("012"), false)
    }

    @TestCase
    public func testFastRejectsInvalidEscape(): Unit {
        @Assert(validateJsonFast("\"bad\\x\""), false)
    }

    @TestCase
    public func testTryParseFastReturnsNone(): Unit {
        match (tryParseJsonFast("{invalid}")) {
            case None => @Assert(true, true)
            case _ => @Assert(false, true)
        }
    }

    @TestCase
    public func testFastValueFieldAccess(): Unit {
        let value = parseJsonFastValue("{\"name\":\"SeaJson\",\"count\":42,\"active\":true}")
        @Assert(jsonFastObjectSize(value), 3)
        match (jsonFastFieldAscii(value, "name")) {
            case Some(v) =>
                match (jsonFastAsStringView(v)) {
                    case Some(view) => @Assert(view.toString(), "SeaJson")
                    case _ => @Assert(false, true)
                }
            case _ => @Assert(false, true)
        }
        match (jsonFastFieldAscii(value, "count")) {
            case Some(v) =>
                match (jsonFastAsInt(v)) {
                    case Some(n) => @Assert(n, 42)
                    case _ => @Assert(false, true)
                }
            case _ => @Assert(false, true)
        }
        match (jsonFastFieldAscii(value, "active")) {
            case Some(v) =>
                match (jsonFastAsBool(v)) {
                    case Some(b) => @Assert(b, true)
                    case _ => @Assert(false, true)
                }
            case _ => @Assert(false, true)
        }
    }

    @TestCase
    public func testFastValueNestedArray(): Unit {
        let value = parseJsonFastValue("{\"items\":[1,2,3]}")
        match (jsonFastFieldAscii(value, "items")) {
            case Some(v) => @Assert(jsonFastArraySize(v), 3)
            case _ => @Assert(false, true)
        }
    }

    @TestCase
    public func testFastValueRejectsNonAsciiLookupKey(): Unit {
        let value = parseJsonFastValue("{\"名字\":\"SeaJson\"}")
        match (jsonFastFieldAscii(value, "名字")) {
            case None => @Assert(true, true)
            case _ => @Assert(false, true)
        }
    }

    @TestCase
    public func testFastValueEscapedString(): Unit {
        let value = parseJsonFastValue("{\"text\":\"hello\\nworld\"}")
        match (jsonFastFieldAscii(value, "text")) {
            case Some(v) =>
                match (jsonFastAsStringView(v)) {
                    case Some(view) => @Assert(view.toString(), "hello\nworld")
                    case _ => @Assert(false, true)
                }
            case _ => @Assert(false, true)
        }
    }

    @TestCase
    public func testTryParseFastValueReturnsNone(): Unit {
        match (tryParseJsonFastValue("[1,]")) {
            case None => @Assert(true, true)
            case _ => @Assert(false, true)
        }
    }
}
