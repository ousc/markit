package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.parser.MermaidSourcePreprocessor

@Test
@Tag[MermaidSourceConfig]
class MermaidYamlOfficialOracleTests {
    @TestCase
    func oracle_plain_fold() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  fontFamily: Trebuchet\n    MS\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Trebuchet MS"))
    }
    @TestCase
    func oracle_single_escape() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: 'A''B'}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("A'B"))
    }
    @TestCase
    func oracle_double_escape() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: \"A\\u4e2d\\nB\"}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("A中\nB"))
    }
    @TestCase
    func oracle_double_fold() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  fontFamily: \"A\n    B\"\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("A B"))
    }
    @TestCase
    func oracle_literal_clip() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  themeCSS: |\n    A\n    B\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.themeCSS, Some("A\nB\n"))
    }
    @TestCase
    func oracle_literal_strip() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  themeCSS: |-\n    A\n    B\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.themeCSS, Some("A\nB"))
    }
    @TestCase
    func oracle_literal_keep() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  themeCSS: |+\n    A\n\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.themeCSS, Some("A\n\n"))
    }
    @TestCase
    func oracle_fold_strip() {
        let value = MermaidSourcePreprocessor().prepare("---\ntitle: >-\n  A\n  B\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.metadata.title, Some("A B"))
    }
    @TestCase
    func oracle_fold_blank() {
        let value = MermaidSourcePreprocessor().prepare("---\ntitle: >-\n  A\n\n  B\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.metadata.title, Some("A\nB"))
    }
    @TestCase
    func oracle_fold_indented() {
        let value = MermaidSourcePreprocessor().prepare("---\ntitle: >-\n  A\n    B\n  C\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.metadata.title, Some("A\n  B\nC"))
    }
    @TestCase
    func oracle_explicit_indent() {
        let value = MermaidSourcePreprocessor().prepare("---\ntitle: |2-\n  A\n    B\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.metadata.title, Some("A\n  B"))
    }
    @TestCase
    func oracle_anchor_scalar() {
        let value = MermaidSourcePreprocessor().prepare("---\nname: &f Arial\nconfig: {fontFamily: *f}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
    }
    @TestCase
    func oracle_anchor_map() {
        let value = MermaidSourcePreprocessor().prepare("---\nmap: &m {fontFamily: Arial}\nconfig: *m\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
    }
    @TestCase
    func oracle_flow_multiline() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {\n fontFamily: Arial,\n themeCSS: \"ok\"\n}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
    }
    @TestCase
    func oracle_tag_string() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: !!str 123}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("123"))
    }
    @TestCase
    func oracle_tag_uri() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: !<tag:yaml.org,2002:str> 123}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("123"))
    }
    @TestCase
    func oracle_date_string() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: 2024-01-01}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("2024-01-01"))
    }
    @TestCase
    func oracle_yes_string() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: yes}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("yes"))
    }
    @TestCase
    func oracle_hex() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: 0x10}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontSize, Some(16.0))
    }
    @TestCase
    func oracle_octal() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: 0o20}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontSize, Some(16.0))
    }
    @TestCase
    func oracle_binary() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: 0b10000}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontSize, Some(16.0))
    }
    @TestCase
    func oracle_leading_zero() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: 016}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontSize, Some(16.0))
    }
    @TestCase
    func oracle_plus_float() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: +12.5}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontSize, Some(12.5))
    }
    @TestCase
    func oracle_exponent() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: 1.6e1}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontSize, Some(16.0))
    }
    @TestCase
    func oracle_json_colon() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {\"fontFamily\":\"Arial\"}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
    }
    @TestCase
    func oracle_comment_colon() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  fontFamily: Arial # comment: ignored\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
    }
    @TestCase
    func oracle_block_array() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  secure:\n  - secure\n  - maxEdges\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.secure.getOrThrow().size, 6)
        @Expect(value.diagnostics[0].code, "config.secure")
    }
    @TestCase
    func oracle_literal_merge() {
        let value = MermaidSourcePreprocessor().prepare("---\nmap: &m {fontFamily: Arial}\nconfig: {<<: *m, fontFamily: Georgia}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Georgia"))
    }
    @TestCase
    func oracle_duplicate() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: A, fontFamily: B}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), true)
    }
    @TestCase
    func oracle_bad_tag() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: !custom {fontSize: 16}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), true)
    }
    @TestCase
    func oracle_bad_alias() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: *unknown}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), true)
    }
    @TestCase
    func oracle_mixed_bool_string() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: TrUe}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("TrUe"))
    }
    @TestCase
    func oracle_mixed_null_string() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: nUlL}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("nUlL"))
    }
    @TestCase
    func oracle_upper_hex_string() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: 0X10}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("0X10"))
    }
    @TestCase
    func oracle_tag_null_string() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: !!str ~}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("~"))
    }
    @TestCase
    func oracle_tag_quoted_float() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: !!float \"12.5\"}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontSize, Some(12.5))
    }
    @TestCase
    func oracle_tag_map() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: !!map {fontFamily: Arial}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
    }
    @TestCase
    func oracle_tag_block_map() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: !!map\n  fontFamily: Arial\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
    }
    @TestCase
    func oracle_explicit_key() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  ? fontFamily\n  : Arial\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
    }
    @TestCase
    func oracle_anchor_block_string() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  fontFamily: &name |-\n    A\n    B\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("A\nB"))
    }
    @TestCase
    func oracle_plain_fold_blanks() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  fontFamily: A\n\n\n    B\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("A\n\nB"))
    }
    @TestCase
    func oracle_numeric_plain_fold() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  fontFamily: 12\n    more\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("12 more"))
    }
    @TestCase
    func oracle_anchor_numeric_fold() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  fontFamily: &f 12\n    more\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("12 more"))
    }
    @TestCase
    func oracle_tag_string_hex() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: !!str 0x10}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("0x10"))
    }
    @TestCase
    func oracle_nonspecific_string() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: ! 12}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("12"))
    }
    @TestCase
    func oracle_document_end() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: Arial}\n...\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
    }
    @TestCase
    func oracle_bad_int_fraction() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: !!int \"12.5\"}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), true)
    }
    @TestCase
    func oracle_bad_float_hex() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: !!float 0x10}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), true)
    }
    @TestCase
    func oracle_bad_string_container() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: !!str [A,B]}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), true)
    }
}
