package mermaid4cj.core

import std.collection.ArrayList
import std.convert.*

internal class MermaidCssSpecificity {
    MermaidCssSpecificity(let ids: Int64, let classes: Int64, let tags: Int64) {}
    func plus(other: MermaidCssSpecificity): MermaidCssSpecificity {
        return MermaidCssSpecificity(ids + other.ids, classes + other.classes, tags + other.tags)
    }
    func greater(other: MermaidCssSpecificity): Bool {
        return ids > other.ids || (ids == other.ids && (classes > other.classes || (classes == other.classes && tags > other
            .tags)))
    }
}

// A match can depend on a layout-generated attribute. Known false branches win
// over pending facts; this is not conflated with an actually absent attribute.
internal class MermaidCssMatch {
    MermaidCssMatch(let state: Int64, let specificity: MermaidCssSpecificity, let valid!: Bool = true,
        let uncertainSpecificity!: Bool = false) {}
    prop matches: Bool {
        get() {
            return valid && state == 1
        }
    }
    prop pending: Bool {
        get() {
            return valid && (state == 2 || uncertainSpecificity)
        }
    }
}

internal func mermaidCssAnd(left: Int64, right: Int64): Int64 {
    if (left == 0 || right == 0) {
        return 0
    }
    return if (left == 2 || right == 2) {
        2
    } else {
        1
    }
}

internal func mermaidCssOr(left: Int64, right: Int64): Int64 {
    if (left == 1 || right == 1) {
        return 1
    }
    return if (left == 2 || right == 2) {
        2
    } else {
        0
    }
}

internal class MermaidCssSimpleSelector {
    let kind: String
    let name: String
    let value: String
    let operation: String
    let insensitive: Bool
    let alternatives: Array<MermaidCssComplexSelector>
    MermaidCssSimpleSelector(kind: String, name!: String = "", value!: String = "", operation!: String = "",
        insensitive!: Bool = false, alternatives!: Array<MermaidCssComplexSelector> = []) {
        this.kind = kind
        this.name = name
        this.value = value
        this.operation = operation
        this.insensitive = insensitive
        this.alternatives = alternatives
    }
}

internal class MermaidCssCompoundSelector {
    let tests: Array<MermaidCssSimpleSelector>
    let combinator: String
    MermaidCssCompoundSelector(tests: Array<MermaidCssSimpleSelector>, combinator: String) {
        this.tests = tests
        this.combinator = combinator
    }
}

internal class MermaidCssComplexSelector {
    let parts: Array<MermaidCssCompoundSelector>
    let specificity: MermaidCssSpecificity
    let valid: Bool
    MermaidCssComplexSelector(parts: Array<MermaidCssCompoundSelector>, specificity: MermaidCssSpecificity, valid: Bool) {
        this.parts = parts
        this.specificity = specificity
        this.valid = valid
    }
}

internal func mermaidCssSelectorTokens(tokens: Array<MermaidCssToken>, start: Int64, end: Int64): Array<MermaidCssToken> {
    return Array<MermaidCssToken>(end - start, {i => tokens[start + i]})
}

internal func mermaidCssSelectorGroups(tokens: Array<MermaidCssToken>): Array<Array<MermaidCssToken>> {
    let groups = ArrayList<Array<MermaidCssToken>>()
    var start: Int64 = 0;
    var depth: Int64 = 0
    for (i in 0..tokens.size) {
        let token = tokens[i]
        if (token.kind == MermaidCssTokenKind.Function || (token.kind == MermaidCssTokenKind.Delimiter && (token.value ==
            "[" || token.value == "("))) {
            depth++
        } else if (token.kind == MermaidCssTokenKind.Delimiter && (token.value == "]" || token.value == ")")) {
            depth--
        } else if (depth == 0 && token.kind == MermaidCssTokenKind.Delimiter && token.value == ",") {
            groups.add(mermaidCssSelectorTokens(tokens, start, i));
            start = i + 1
        }
    }
    groups.add(mermaidCssSelectorTokens(tokens, start, tokens.size))
    return groups.toArray()
}

internal class MermaidCssSelectorReader {
    let tokens: Array<MermaidCssToken>
    var at: Int64 = 0
    var valid = true
    var specificity = MermaidCssSpecificity(0, 0, 0)
    MermaidCssSelectorReader(tokens: Array<MermaidCssToken>) {
        this.tokens = tokens
    }
    func spaces(): Bool {
        let before = at
        while (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Whitespace) {
            at++
        }
        return at != before
    }
    func isDelimiter(value: String): Bool {
        return at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Delimiter && tokens[at].value == value
    }
    func takeIdentifier(): ?String {
        if (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Identifier) {
            let value = tokens[at].value;
            at++;
            return Some(value)
        }
        valid = false
        return None
    }
    func read(): MermaidCssComplexSelector {
        let result = ArrayList<MermaidCssCompoundSelector>();
        var combinator = ""
        spaces()
        while (at < tokens.size && valid) {
            let tests = compound()
            if (tests.isEmpty()) {
                valid = false
                break
            }
            result.add(MermaidCssCompoundSelector(tests, combinator))
            let gap = spaces()
            if (at == tokens.size) {
                break
            }
            if (isDelimiter(">") || isDelimiter("+") || isDelimiter("~")) {
                combinator = tokens[at].value
                at++;
                spaces()
                if (at == tokens.size || isDelimiter(">") || isDelimiter("+") || isDelimiter("~")) {
                    valid = false
                }
            } else if (gap) {
                combinator = " "
            } else {
                valid = false
            }
        }
        return MermaidCssComplexSelector(result.toArray(), specificity, valid && !result.isEmpty() && at == tokens.size)
    }
    func compound(): Array<MermaidCssSimpleSelector> {
        let tests = ArrayList<MermaidCssSimpleSelector>()
        if (isDelimiter("*")) {
            tests.add(MermaidCssSimpleSelector("universal"));
            at++
        } else if (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Identifier) {
            tests.add(MermaidCssSimpleSelector("tag", name: tokens[at].value.toAsciiLower()));
            at++
            specificity = specificity.plus(MermaidCssSpecificity(0, 0, 1))
        }
        while (at < tokens.size && valid) {
            let token = tokens[at]
            if (token.kind == MermaidCssTokenKind.Hash) {
                // A hash whose original name does not start an identifier is not
                // an ID selector (e.g. #123); an escaped initial digit is valid.
                if (!mermaidCssStartsNameFromHash(token)) {
                    valid = false
                    break
                }
                tests.add(MermaidCssSimpleSelector("id", name: token.value));
                at++
                specificity = specificity.plus(MermaidCssSpecificity(1, 0, 0))
            } else if (isDelimiter(".")) {
                at++
                if (let Some(name) <- takeIdentifier()) {
                    tests.add(MermaidCssSimpleSelector("class", name: name))
                }
                specificity = specificity.plus(MermaidCssSpecificity(0, 1, 0))
            } else if (isDelimiter("[")) {
                at++;
                tests.add(attribute());
                specificity = specificity.plus(MermaidCssSpecificity(0, 1, 0))
            } else if (isDelimiter(":")) {
                at++;
                tests.add(pseudo())
            } else {
                break
            }
        }
        return tests.toArray()
    }
    func attribute(): MermaidCssSimpleSelector {
        spaces();
        let name = takeIdentifier().getOrDefault({=> ""}).toAsciiLower();
        spaces()
        if (isDelimiter("]")) {
            at++;
            return MermaidCssSimpleSelector("attribute", name: name)
        }
        var operation = ""
        if (isDelimiter("=")) {
            operation = "="
            at++
        } else if (isDelimiter("~") || isDelimiter("|") || isDelimiter("^") || isDelimiter("$") || isDelimiter("*")) {
            operation = tokens[at].value
            at++
            if (isDelimiter("=")) {
                operation += "="
                at++
            } else {
                valid = false
            }
        } else {
            valid = false
        }
        spaces();
        var value = ""
        if (at < tokens.size && (tokens[at].kind == MermaidCssTokenKind.Identifier || tokens[at].kind == MermaidCssTokenKind
            .Quoted)) {
            value = tokens[at].value
            at++
        } else {
            valid = false
        }
        spaces();
        var insensitive = false
        if (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Identifier) {
            let flag = tokens[at].value.toAsciiLower();
            at++
            if (flag == "i") {
                insensitive = true
            } else if (flag != "s") {
                valid = false
            }
            spaces()
        }
        if (isDelimiter("]")) {
            at++
        } else {
            valid = false
        }
        return MermaidCssSimpleSelector("attribute", name: name, operation: operation, value: value,
            insensitive: insensitive)
    }
    func pseudo(): MermaidCssSimpleSelector {
        if (at >= tokens.size) {
            valid = false
            return MermaidCssSimpleSelector("invalid")
        }
        let token = tokens[at];
        let name = token.value.toAsciiLower();
        at++
        if (token.kind == MermaidCssTokenKind.Identifier) {
            specificity = specificity.plus(MermaidCssSpecificity(0, 1, 0))
            if (name != "root" && name != "first-child" && name != "last-child" && name != "only-child" && name !=
                "hover" && name != "active" && name != "focus" && name != "focus-visible" && name != "focus-within" &&
                name != "visited") {
                valid = false
            }
            return MermaidCssSimpleSelector("pseudo", name: name)
        }
        if (token.kind != MermaidCssTokenKind.Function) {
            valid = false
            return MermaidCssSimpleSelector("invalid")
        }
        let start = at;
        var depth: Int64 = 1
        while (at < tokens.size && depth > 0) {
            let t = tokens[at]
            if (t.kind == MermaidCssTokenKind.Function || (t.kind == MermaidCssTokenKind.Delimiter && t.value == "(")) {
                depth++
            } else if (t.kind == MermaidCssTokenKind.Delimiter && t.value == ")") {
                depth--
            }
            if (depth > 0) {
                at++
            }
        }
        if (at == tokens.size) {
            valid = false
            return MermaidCssSimpleSelector("invalid")
        }
        let argument = mermaidCssSelectorTokens(tokens, start, at);
        at++
        if (name == "is" || name == "where" || name == "not") {
            let alternatives = ArrayList<MermaidCssComplexSelector>();
            var largest = MermaidCssSpecificity(0, 0, 0)
            for (group in mermaidCssSelectorGroups(argument)) {
                let selected = MermaidCssSelectorReader(group).read()
                if (!selected.valid) {
                    if (name == "not") {
                        valid = false
                    }
                } else {
                    alternatives.add(selected);
                    if (selected.specificity.greater(largest)) {
                        largest = selected.specificity
                    }
                }
            }
            if (name != "where") {
                specificity = specificity.plus(largest)
            }
            return MermaidCssSimpleSelector("alternatives", name: name, alternatives: alternatives.toArray())
        }
        if (name == "nth-child" || name == "nth-last-child") {
            let text = StringBuilder()
            for (i in 0..argument.size) {
                let t = argument[i]
                if (t.kind != MermaidCssTokenKind.Whitespace) {
                    text.append(t.value)
                }
                if (t.kind == MermaidCssTokenKind.Number && i + 1 < argument.size && argument[i + 1].kind == MermaidCssTokenKind
                    .Whitespace) {
                    var next = i + 1
                    while (next < argument.size && argument[next].kind == MermaidCssTokenKind.Whitespace) {
                        next++
                    }
                    if (next < argument.size && argument[next].kind == MermaidCssTokenKind.Identifier &&
                        argument[next].value.toAsciiLower() == "n") {
                        valid = false
                    }
                }
            }
            let expression = text.toString().toAsciiLower()
            if (mermaidCssNthCoefficients(expression).isNone()) {
                valid = false
            }
            specificity = specificity.plus(MermaidCssSpecificity(0, 1, 0))
            return MermaidCssSimpleSelector("pseudo", name: name, value: expression)
        }
        valid = false
        return MermaidCssSimpleSelector("invalid")
    }
}

internal func mermaidCssStartsNameFromHash(token: MermaidCssToken): Bool {
    // The tokenizer retains decoded values and source offsets; ID hash validity
    // is retained explicitly by its original identifier-start lexing fact.
    return token.identifierHash
}

internal func mermaidCssNthCoefficients(text: String): ?(Int64, Int64) {
    if (text == "odd") {
        return Some((2, 1))
    }
    if (text == "even") {
        return Some((2, 0))
    }
    try {
        if (let Some(at) <- text.indexOf("n")) {
            let head = text[..at]
            let a: Int64 = if (head == "" || head == "+") {
                1
            } else if (head == "-") {
                -1
            } else {
                Int64.parse(head)
            }
            let tail = text[at + 1..]
            if (!tail.isEmpty() && !tail.startsWith("+") && !tail.startsWith("-")) {
                return None
            }
            let b: Int64 = if (tail.isEmpty()) {
                0
            } else {
                Int64.parse(tail)
            }
            return Some((a, b))
        }
        return Some((0, Int64.parse(text)))
    } catch (_: Exception) {
        return None
    }
}

internal func mermaidCssNthMatches(text: String, index: Int64): Bool {
    if (let Some((a, b)) <- mermaidCssNthCoefficients(text)) {
        if (index <= 0) {
            return false
        }
        if (a == 0) {
            return index == b
        }
        if (a > 0) {
            if (index < b) {
                return false
            }
            let remainder = b % a
            return index % a == if (remainder < 0) {
                remainder + a
            } else {
                remainder
            }
        }
        return index <= b && (b - index) % a == 0
    }
    return false
}

internal func mermaidCssAttribute(element: MermaidStyleElement, name: String): ?String {
    if (name == "id" && !element.id.isEmpty()) {
        return Some(element.id)
    }
    if (name == "class" && !element.classes.isEmpty()) {
        return Some(String.join(element.classes, delimiter: " "))
    }
    for ((key, value) in element.attributes) {
        if (key.toAsciiLower() == name) {
            return Some(value)
        }
    }
    return None
}

internal func mermaidCssAttributeState(test: MermaidCssSimpleSelector, element: MermaidStyleElement): Int64 {
    let actual = mermaidCssAttribute(element, test.name)
    if (actual.isNone()) {
        for (pending in element.pendingAttributes) {
            if (pending.toAsciiLower() == test.name) {
                return 2
            }
        }
        return 0
    }
    if (test.operation.isEmpty()) {
        return 1
    }
    for (name in element.pendingAttributeValues) {
        if (name.toAsciiLower() == test.name) {
            return 2
        }
    }
    let value = if (test.insensitive) {
        actual.getOrThrow().toAsciiLower()
    } else {
        actual.getOrThrow()
    }
    let expected = if (test.insensitive) {
        test.value.toAsciiLower()
    } else {
        test.value
    }
    let matched = match (test.operation) {
        case "=" => value == expected
        case "^=" => !expected.isEmpty() && value.startsWith(expected)
        case "$=" => !expected.isEmpty() && value.endsWith(expected)
        case "*=" => !expected.isEmpty() && value.contains(expected)
        case "|=" => value == expected || value.startsWith(expected + "-")
        case "~=" => mermaidCssAttributeWord(value, expected)
        case _ => false
    }
    return if (matched) {
        1
    } else {
        0
    }
}

internal func mermaidCssAttributeWord(value: String, expected: String): Bool {
    if (expected.isEmpty()) {
        return false
    }
    for (word in value.replace("\t", " ").replace("\n", " ").replace("\r", " ").replace("\u{c}", " ").split(" ")) {
        if (word == expected) {
            return true
        }
    }
    return false
}

internal func mermaidCssSimpleState(test: MermaidCssSimpleSelector, element: MermaidStyleElement): Int64 {
    let boolean = match (test.kind) {
        case "universal" => true
        case "tag" => element.tag.toAsciiLower() == test.name
        case "id" => element.id == test.name
        case "class" => element.classes.contains(test.name)
        case _ => false
    }
    if (test.kind == "attribute") {
        return mermaidCssAttributeState(test, element)
    }
    if (test.kind == "alternatives") {
        var state: Int64 = 0
        for (alternative in test.alternatives) {
            state = mermaidCssOr(state, mermaidCssMatchComplex(alternative, alternative.parts.size - 1, element))
        }
        return if (test.name == "not" && state != 2) {
            1 - state
        } else {
            state
        }
    }
    if (test.kind == "pseudo") {
        let matched = match (test.name) {
            case "root" => element.parent.isNone() && element.tag.toAsciiLower() == "html"
            case "first-child" => element.index == 1
            case "last-child" => element.index == element.count
            case "only-child" => element.count == 1
            case "nth-child" => mermaidCssNthMatches(test.value, element.index)
            case "nth-last-child" => mermaidCssNthMatches(test.value, element.count - element.index + 1)
            case _ => false
        }
        return if (matched) {
            1
        } else {
            0
        }
    }
    return if (boolean) {
        1
    } else {
        0
    }
}

internal func mermaidCssMatchComplex(selector: MermaidCssComplexSelector, index: Int64, element: MermaidStyleElement): Int64 {
    if (index < 0) {
        return 0
    }
    let compound = selector.parts[index];
    var own: Int64 = 1
    for (test in compound.tests) {
        own = mermaidCssAnd(own, mermaidCssSimpleState(test, element))
    }
    if (index == 0 || own == 0) {
        return own
    }
    var relatives: Int64 = 0
    if (compound.combinator == ">") {
        if (let Some(parent) <- element.parent) {
            relatives = mermaidCssMatchComplex(selector, index - 1, parent)
        }
    } else if (compound.combinator == "+") {
        if (let Some(previous) <- element.previousSibling) {
            relatives = mermaidCssMatchComplex(selector, index - 1, previous)
        }
    } else {
        var candidate = if (compound.combinator == "~") {
            element.previousSibling
        } else {
            element.parent
        }
        while (let Some(current) <- candidate) {
            relatives = mermaidCssOr(relatives, mermaidCssMatchComplex(selector, index - 1, current))
            candidate = if (compound.combinator == "~") {
                current.previousSibling
            } else {
                current.parent
            }
        }
    }
    return mermaidCssAnd(own, relatives)
}

internal class MermaidCssSelectorSet {
    let selectors: Array<MermaidCssComplexSelector>
    let valid: Bool
    MermaidCssSelectorSet(source: String) {
        let result = ArrayList<MermaidCssComplexSelector>();
        var valid = true
        for (group in mermaidCssSelectorGroups(mermaidCssTokens(source))) {
            let compiled = MermaidCssSelectorReader(group).read();
            valid = valid && compiled.valid
            result.add(compiled)
        }
        selectors = result.toArray()
        this.valid = valid
    }
    func matchElement(element: MermaidStyleElement): MermaidCssMatch {
        var best = MermaidCssSpecificity(0, 0, 0);
        var bestKnown = best;
        var bestPending = best
        var hasKnown = false;
        var hasPending = false;
        var state: Int64 = 0
        for (compiled in selectors) {
            if (compiled.valid) {
                let current = mermaidCssMatchComplex(compiled, compiled.parts.size - 1, element)
                state = mermaidCssOr(state, current)
                if (current != 0 && compiled.specificity.greater(best)) {
                    best = compiled.specificity
                }
                if (current == 1 && (!hasKnown || compiled.specificity.greater(bestKnown))) {
                    bestKnown = compiled.specificity
                    hasKnown = true
                }
                if (current == 2 && (!hasPending || compiled.specificity.greater(bestPending))) {
                    bestPending = compiled.specificity
                    hasPending = true
                }
            }
        }
        return MermaidCssMatch(if (valid) {
            state
        } else {
            0
        }, best, valid: valid, uncertainSpecificity: hasPending && (!hasKnown || bestPending.greater(bestKnown)))
    }
}

internal func mermaidCssSelectorList(selector: String, element: MermaidStyleElement): MermaidCssMatch {
    return MermaidCssSelectorSet(selector).matchElement(element)
}
