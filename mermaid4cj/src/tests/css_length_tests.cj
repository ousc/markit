package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import mermaid4cj.core.*

@Test
@Tag[MermaidSourceConfig]
class MermaidCssLengthOracleTests {
    @TestCase
    func length_0() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("12.5", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(12.5))
    }
    @TestCase
    func length_1() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("20px", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(20.0))
    }
    @TestCase
    func length_2() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("12pt", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(16.0))
    }
    @TestCase
    func length_3() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("1.5em", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(30.0))
    }
    @TestCase
    func length_4() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("1.5rem", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(24.0))
    }
    @TestCase
    func length_5() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("125%", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(25.0))
    }
    @TestCase
    func length_6() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("calc(1em + 4px)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(24.0))
    }
    @TestCase
    func length_7() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("calc((2em - 4px) / 2)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(18.0))
    }
    @TestCase
    func length_8() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("calc(2 * 1em)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(40.0))
    }
    @TestCase
    func length_9() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("calc(12px+2px)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect((value).isNone(), true)
    }
    @TestCase
    func length_10() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("calc(12px + 2)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect((value).isNone(), true)
    }
    @TestCase
    func length_11() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("calc(1px / 0)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect((value).isNone(), true)
    }
    @TestCase
    func length_12() {
        let variables = HashMap<String,String>()
        variables["--size"] = "24px"
        let value = mermaidCssLength("var(--size)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(24.0))
    }
    @TestCase
    func length_13() {
        let variables = HashMap<String,String>()
        variables["--a"] = "calc(var(--b) + 2px)"
        variables["--b"] = "1em"
        let value = mermaidCssLength("var(--a)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(22.0))
    }
    @TestCase
    func length_14() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("var(--missing, calc(1em + 2px))", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(22.0))
    }
    @TestCase
    func length_15() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("var(--missing)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect((value).isNone(), true)
    }
    @TestCase
    func length_16() {
        let variables = HashMap<String,String>()
        variables["--a"] = "var(--a, 25px)"
        let value = mermaidCssLength("var(--a, 18px)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect(value, Some(18.0))
    }
    @TestCase
    func length_17() {
        let variables = HashMap<String,String>()
        variables["--a"] = "var(--b)"
        variables["--b"] = "var(--a)"
        let value = mermaidCssLength("var(--a)", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect((value).isNone(), true)
    }
    @TestCase
    func length_18() {
        let variables = HashMap<String,String>()
        let value = mermaidCssLength("4unknown", parentFontSize: 20.0, rootFontSize: 16.0, percentBase: Some(20.0), variables: variables)
        @Expect((value).isNone(), true)
    }
    @TestCase
    func dependencyFreeLengthsRetainEscapedVarCommentsAndMalformedBoundaries() {
        let variables = HashMap<String, String>()
        variables["--x"] = "7px"
        variables["--cycle"] = "var(--cycle, 9px)"
        variables["font-size"] = "16px"
        @Expect(mermaidCssLength("16px", variables: variables), Some(16.0))
        @Expect(mermaidCssLength("calc(1em + 4px)", parentFontSize: 20.0, variables: variables), Some(24.0))
        @Expect(mermaidCssLength("16px/*var(--cycle)*/", variables: variables), Some(16.0))
        @Expect(mermaidCssLength("16p\\78", variables: variables), Some(16.0))
        @Expect(mermaidCssLength("v\\61 r(--x)", variables: variables), Some(7.0))
        @Expect(mermaidCssLength("var(--cycle, 18px)", variables: variables), Some(18.0))
        for (invalid in ["var()", "var(--)", "var(, 13px)", "v\\61 r()", "v/**/ar(--x)"]) {
            @Expect(mermaidCssLength(invalid, variables: variables).isNone(), true)
        }
        @Expect(mermaidCssLength("calc(12px+2px)", variables: variables).isNone(), true)
        @Expect(variables["--cycle"], "var(--cycle, 9px)")
        @Expect(variables["--x"], "7px")
    }
}
