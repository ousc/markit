package mermaid4cj.core

import std.collection.{ArrayList, HashMap}
import std.convert.*
import std.math.{floor, pow, sin, cos, atan2}

// Consume09's one shared shortest JS formatter; it must pass its own native bit-domain gate before this slice.
internal func mermaidOutputNumber(value: Float64): String {
    return mermaidJsNumberString(value)
}

internal func mermaidColorClamp(value: Float64, lower: Float64, upper: Float64): Float64 {
    return min(upper, max(lower, value))
}

internal enum MermaidColorChannels {
    Rgb(Float64, Float64, Float64) | Hsl(Float64, Float64, Float64)
}

// One canonical coordinate domain. HSL hue/saturation survive achromatic RGB
// projection, including white/black, exactly as the fixed Khroma channel model.
internal class MermaidOutputColor {
    private let channels: MermaidColorChannels
    let alpha: Float64
    init(red: Float64, green: Float64, blue: Float64, alpha!: Float64 = 1.0, clip!: Bool = true) {
        channels = MermaidColorChannels.Rgb(if (clip) {
            mermaidColorClamp(red, 0.0, 255.0)
        } else {
            red
        }, if (clip) {
            mermaidColorClamp(green, 0.0, 255.0)
        } else {
            green
        }, if (clip) {
            mermaidColorClamp(blue, 0.0, 255.0)
        } else {
            blue
        })
        this.alpha = mermaidColorClamp(alpha, 0.0, 1.0)
    }
    private init(channels: MermaidColorChannels, alpha: Float64) {
        this.channels = channels
        this.alpha = mermaidColorClamp(alpha, 0.0, 1.0)
    }
    prop red: Float64 {
        get() {
            return rgb()[0]
        }
    }
    prop green: Float64 {
        get() {
            return rgb()[1]
        }
    }
    prop blue: Float64 {
        get() {
            return rgb()[2]
        }
    }
    private func rgb(): (Float64, Float64, Float64) {
        match (channels) {
            case MermaidColorChannels.Rgb(r, g, b) => return (r, g, b)
            case MermaidColorChannels.Hsl(hue, saturation, lightness) =>
                let h = hue - floor(hue / 360.0) * 360.0
                let s = saturation / 100.0;
                let l = lightness / 100.0
                let absolute = if (2.0 * l - 1.0 < 0.0) {
                    1.0 - 2.0 * l
                } else {
                    2.0 * l - 1.0
                }
                let c = (1.0 - absolute) * s;
                let segment = h / 60.0
                let remainder = segment - floor(segment / 2.0) * 2.0
                let distance = if (remainder - 1.0 < 0.0) {
                    1.0 - remainder
                } else {
                    remainder - 1.0
                }
                let x = c * (1.0 - distance);
                let m = l - c / 2.0
                var r = 0.0;
                var g = 0.0;
                var b = 0.0
                if (h < 60.0) {
                    r = c
                    g = x
                } else if (h < 120.0) {
                    r = x
                    g = c
                } else if (h < 180.0) {
                    g = c
                    b = x
                } else if (h < 240.0) {
                    g = x
                    b = c
                } else if (h < 300.0) {
                    r = x
                    b = c
                } else {
                    r = c
                    b = x
                }
                return ((r + m) * 255.0, (g + m) * 255.0, (b + m) * 255.0)
        }
    }
    func rgba(): String {
        return "rgba(${mermaidOutputNumber(mermaidColorClamp(red, 0.0, 255.0))},${mermaidOutputNumber(mermaidColorClamp(green, 0.0, 255.0))},${mermaidOutputNumber(mermaidColorClamp(blue, 0.0, 255.0))},${mermaidOutputNumber(alpha)})"
    }
    static func fromHsl(hue: Float64, saturation: Float64, lightness: Float64, alpha!: Float64 = 1.0): MermaidOutputColor {
        return MermaidOutputColor(
            MermaidColorChannels.Hsl(mermaidColorRemainder(hue, 360.0), mermaidColorClamp(saturation, 0.0, 100.0),
                mermaidColorClamp(lightness, 0.0, 100.0)), alpha)
    }
}

internal func mermaidColorHex(text: String): ?MermaidOutputColor {
    if (!text.startsWith("#") || !(text.size == 4 || text.size == 5 || text.size == 7 || text.size == 9)) {
        return None
    }
    let digits = ArrayList<Float64>()
    for (ch in text[1..].toArray()) {
        let value: Int64 = if (ch >= b'0' && ch <= b'9') {
            Int64(ch - b'0')
        } else if (ch >= b'a' && ch <= b'f') {
            Int64(ch - b'a') + 10
        } else if (ch >= b'A' && ch <= b'F') {
            Int64(ch - b'A') + 10
        } else {
            -1
        }
        if (value < 0) {
            return None
        };
        digits.add(Float64(value))
    }
    if (digits.size < 5) {
        return Some(
            MermaidOutputColor(digits[0] * 17.0, digits[1] * 17.0, digits[2] * 17.0,
                alpha: if (digits.size == 4) {
                    digits[3] / 15.0
                } else {
                    1.0
                }))
    }
    return Some(
        MermaidOutputColor(digits[0] * 16.0 + digits[1], digits[2] * 16.0 + digits[3], digits[4] * 16.0 + digits[5],
            alpha: if (digits.size == 8) {
                (digits[6] * 16.0 + digits[7]) / 255.0
            } else {
                1.0
            }))
}

internal func mermaidColorNumeric(text: String): ?Float64 {
    if (text.isEmpty()) {
        return None
    }
    var at: Int64 = 0
    if (text[at] == b'+' || text[at] == b'-') {
        at++
    }
    var digits: Int64 = 0
    while (at < text.size && text[at] >= b'0' && text[at] <= b'9') {
        at++;
        digits++
    }
    if (at < text.size && text[at] == b'.') {
        at++
        while (at < text.size && text[at] >= b'0' && text[at] <= b'9') {
            at++;
            digits++
        }
    }
    if (digits == 0) {
        return None
    }
    if (at < text.size && (text[at] == b'e' || text[at] == b'E')) {
        at++
        if (at < text.size && (text[at] == b'+' || text[at] == b'-')) {
            at++
        }
        let start = at
        while (at < text.size && text[at] >= b'0' && text[at] <= b'9') {
            at++
        }
        if (at == start) {
            return None
        }
    }
    if (at != text.size) {
        return None
    }
    if (let Some(number) <- Float64.tryParse(text)) {
        if (!number.isNaN()) {
            return Some(number)
        }
    }
    return None
}

internal func mermaidColorComponent(text: String, percent: Float64): ?Float64 {
    let value = text.trimAscii();
    let isPercent = value.endsWith("%")
    let raw = if (isPercent) {
        value[..value.size - 1]
    } else {
        value
    }
    return mermaidColorNumeric(raw).map({
        number => if (isPercent) {
            number * percent / 100.0
        } else {
            number
        }
    })
}

internal func mermaidColorHue(text: String): ?Float64 {
    let units = ["turn", "grad", "deg", "rad"]
    let factors = [360.0, 0.9, 1.0, 180.0 / 3.141592653589793]
    for (i in 0..units.size) {
        if (text.endsWith(units[i])) {
            return mermaidColorNumeric(text[..text.size - units[i].size]).map({value => value * factors[i]})
        }
    }
    return mermaidColorNumeric(text)
}
// The same canonical CSS token stream serves syntax and scalar color math.
// There is no independent string/component lexer or variable resolver here.
internal func mermaidParseOutputColor(value: String): ?MermaidOutputColor {
    let parser = MermaidStaticColorParser(value, MermaidStaticColorFacts())
    let parsed = parser.color(false)
    if (parser.done() && parsed.valid && !parsed.requiresFacts) {
        return parsed.color
    }
    return None<MermaidOutputColor>
}

internal func mermaidColorRemainder(left: Float64, right: Float64): Float64 {
    if (left.isNaN() || right.isNaN() || left.isInf() || right == 0.0) {
        return Float64.NaN
    }
    if (right.isInf()) {
        return left
    }
    let quotient = left / right
    let truncated = if (quotient < 0.0) {
        -floor(-quotient)
    } else {
        floor(quotient)
    }
    return left - truncated * right
}

internal class MermaidColorScalar {
    let number: Float64
    let unit: String
    let missing: Bool
    MermaidColorScalar(number: Float64, unit!: String = "", missing!: Bool = false) {
        this.missing = missing
        this.number = number
        this.unit = unit
    }
    func percentage(scale: Float64): ?Float64 {
        if (unit == "%") {
            return Some(number * scale / 100.0)
        }
        if (unit.isEmpty()) {
            return Some(number)
        }
        return None<Float64>
    }
    func angle(): ?Float64 {
        let factor = match (unit) {
            case "" | "deg" => 1.0
            case "rad" => 180.0 / 3.141592653589793
            case "grad" => 0.9
            case "turn" => 360.0
            case _ => return None<Float64>
        }
        let value = number * factor
        return Some(if (value.isInf() || value.isNaN()) {
            0.0
        } else {
            mermaidColorRemainder(value, 360.0)
        })
    }
}

internal class MermaidParsedColor {
    let color: ?MermaidOutputColor
    let valid: Bool
    let requiresFacts: Bool
    let reason: String
    MermaidParsedColor(color: ?MermaidOutputColor, valid!: Bool = true, requiresFacts!: Bool = false,
        reason!: String = "") {
        this.color = color
        this.valid = valid
        this.requiresFacts = requiresFacts
        this.reason = reason
    }
}

// Adapted color-space equations from W3C CSS Color4 section19,2026-11-03.
// Copyright2026 World Wide Web Consortium; W3C Software and Document License2023.
// Native scalar translation, no JS/matrix runtime. Matrix values retain source precision.
internal func mermaidColorMatrix(m: Array<Float64>, v: Array<Float64>): Array<Float64> {
    return [m[0] * v[0] + m[1] * v[1] + m[2] * v[2], m[3] * v[0] + m[4] * v[1] + m[5] * v[2],
        m[6] * v[0] + m[7] * v[1] + m[8] * v[2]]
}

internal func mermaidColorLinear(v: Float64): Float64 {
    let absolute = if (v < 0.0) {
        -v
    } else {
        v
    }
    let sign = if (v < 0.0) {
        -1.0
    } else {
        1.0
    }
    return if (absolute <= 0.04045) {
        v / 12.92
    } else {
        sign * pow((absolute + 0.055) / 1.055, 2.4)
    }
}

internal func mermaidColorGamma(v: Float64): Float64 {
    let absolute = if (v < 0.0) {
        -v
    } else {
        v
    }
    let sign = if (v < 0.0) {
        -1.0
    } else {
        1.0
    }
    return if (absolute <= 0.0031308) {
        v * 12.92
    } else {
        sign * (1.055 * pow(absolute, 1.0 / 2.4) - 0.055)
    }
}

internal func mermaidColorXyzToSrgb(xyz: Array<Float64>, alpha: Float64): MermaidOutputColor {
    let rgb = mermaidColorMatrix(
        [12831.0 / 3959.0, -329.0 / 214.0, -1974.0 / 3959.0, -851781.0 / 878810.0, 1648619.0 / 878810.0,
            36519.0 / 878810.0, 705.0 / 12673.0, -2585.0 / 12673.0, 705.0 / 667.0], xyz)
    // The selected static SVG/PDF sRGB paint boundary clips only after conversion.
    return MermaidOutputColor(mermaidColorGamma(rgb[0]) * 255.0, mermaidColorGamma(rgb[1]) * 255.0,
        mermaidColorGamma(rgb[2]) * 255.0, alpha: alpha, clip: false)
}

internal func mermaidColorP3ToSrgb(v: Array<Float64>, alpha: Float64): MermaidOutputColor {
    let linear = Array<Float64>(3, {i => mermaidColorLinear(v[i])})
    return mermaidColorXyzToSrgb(
        mermaidColorMatrix(
            [608311.0 / 1250200.0, 189793.0 / 714400.0, 198249.0 / 1000160.0, 35783.0 / 156275.0, 247089.0 / 357200.0,
                198249.0 / 2500400.0, 0.0, 32229.0 / 714400.0, 5220557.0 / 5000800.0], linear), alpha)
}

internal func mermaidColorLabToSrgb(v: Array<Float64>, alpha: Float64): MermaidOutputColor {
    let k = 24389.0 / 27.0;
    let e = 216.0 / 24389.0
    let light = v[0] / 116.0;
    let a = v[1] / 500.0;
    let b = v[2] / 200.0
    let fx = light + 16.0 / 116.0 + a;
    let fy = (v[0] + 16.0) / 116.0;
    let fz = light + 16.0 / 116.0 - b
    let xyz = [(if (fx * fx * fx > e) {
        fx * fx * fx
    } else {
        (light + a) * (116.0 / k)
    }) * (0.3457 / 0.3585), if (v[0] > k * e) {
        fy * fy * fy
    } else {
        v[0] / k
    }, (if (fz * fz * fz > e) {
        fz * fz * fz
    } else {
        (light - b) * (116.0 / k)
    }) * ((1.0 - 0.3457 - 0.3585) / 0.3585)]
    return mermaidColorXyzToSrgb(
        mermaidColorMatrix(
            [0.955473421488075, -0.02309845494876471, 0.06325924320057072, -0.0283697093338637, 1.0099953980813041,
                0.021041441191917323, 0.012314014864481998, -0.020507649298898964, 1.330365926242124], xyz), alpha)
}

internal func mermaidColorOklabToSrgb(v: Array<Float64>, alpha: Float64): MermaidOutputColor {
    let lms = mermaidColorMatrix(
        [1.0, 0.3963377773761749, 0.2158037573099136, 1.0, -0.1055613458156586, -0.0638541728258133, 1.0,
            -0.0894841775298119, -1.2914855480194092], v)
    let cubed = Array<Float64>(3, {i => lms[i] * lms[i] * lms[i]})
    return mermaidColorXyzToSrgb(
        mermaidColorMatrix(
            [1.2268798758459243, -0.5578149944602171, 0.2813910456659647, -0.0405757452148008, 1.1122868032803170,
                -0.0717110580655164, -0.0763729366746601, -0.4214933324022432, 1.5869240198367816], cubed), alpha)
}

internal class MermaidStaticColorParser {
    private let tokens: Array<MermaidCssToken>
    private let facts: MermaidStaticColorFacts
    private let factStack: Array<String>
    private var at: Int64 = 0
    private var checkingSyntax: Bool = false
    // Syntax acceptance is distinct from a finite static paint conversion.
    // Both paths use this same grammar and component reader.
    func syntax(): Bool {
        checkingSyntax = true
        let result = color(false)
        return result.valid && done()
    }
    MermaidStaticColorParser(source: String, facts: MermaidStaticColorFacts, factStack!: Array<String> = []) {
        tokens = mermaidCssTokens(source)
        this.facts = facts
        this.factStack = factStack
    }
    private func space(): Unit {
        while (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Whitespace) {
            at++
        }
    }
    func done(): Bool {
        space();
        return at == tokens.size
    }
    private func take(value: String): Bool {
        space()
        if (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Delimiter && tokens[at].value == value) {
            at++;
            return true
        }
        return false
    }
    private func word(): ?String {
        space()
        if (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Identifier) {
            let value = tokens[at].value.toAsciiLower();
            at++;
            return Some(value)
        }
        return None<String>
    }
    private func invalid(reason: String): MermaidParsedColor {
        return MermaidParsedColor(None<MermaidOutputColor>, valid: false, reason: reason)
    }
    private func unresolved(reason: String): MermaidParsedColor {
        return MermaidParsedColor(None<MermaidOutputColor>, requiresFacts: true, reason: reason)
    }
    private func fact(value: String, key: String): MermaidParsedColor {
        for (visited in factStack) {
            if (visited == key) {
                return unresolved("Cyclic explicit color fact: " + key)
            }
        }
        let stack = Array<String>(factStack.size + 1, {
            i => if (i == factStack.size) {
                key
            } else {
                factStack[i]
            }
        })
        let parser = MermaidStaticColorParser(value, facts, factStack: stack);
        let result = parser.color(false)
        return if (parser.done()) {
            result
        } else {
            invalid("Malformed explicit color fact: " + key)
        }
    }
    private func scalar(): ?MermaidColorScalar {
        space();
        if (at >= tokens.size) {
            return None<MermaidColorScalar>
        }
        let token = tokens[at]
        if (token.kind == MermaidCssTokenKind.Function && token.value.toAsciiLower() == "calc") {
            at++;
            let value = sum();
            if (!take(")")) {
                return None<MermaidColorScalar>
            };
            return value
        }
        if (take("(")) {
            let value = sum();
            if (!take(")")) {
                return None<MermaidColorScalar>
            };
            return value
        }
        let kind = token.kind
        if (!(kind == MermaidCssTokenKind.Number || kind == MermaidCssTokenKind.Percentage || kind == MermaidCssTokenKind
            .Dimension)) {
            return None<MermaidColorScalar>
        }
        let end = mermaidCssNumberEnd(token.value, 0)
        if (end <= 0) {
            return None<MermaidColorScalar>
        }
        if (let Some(number) <- Float64.tryParse(token.value[..end])) {
            at++;
            return Some(MermaidColorScalar(number, unit: token.value[end..].toAsciiLower()))
        }
        return None<MermaidColorScalar>
    }
    private func product(): ?MermaidColorScalar {
        var value = scalar();
        if (value.isNone()) {
            return value
        }
        while (true) {
            space();
            var operation = ""
            if (take("*")) {
                operation = "*"
            } else if (take("/")) {
                operation = "/"
            } else {
                break
            }
            let other = scalar();
            if (other.isNone()) {
                return None<MermaidColorScalar>
            }
            let left = value.getOrThrow();
            let right = other.getOrThrow()
            if (operation == "*") {
                if (!left.unit.isEmpty() && !right.unit.isEmpty()) {
                    return None<MermaidColorScalar>
                }
                value = Some(MermaidColorScalar(left.number * right.number, unit: if (left.unit.isEmpty()) {
                    right.unit
                } else {
                    left.unit
                }))
            } else {
                if (!right.unit.isEmpty() || right.number == 0.0) {
                    return None<MermaidColorScalar>
                }
                value = Some(MermaidColorScalar(left.number / right.number, unit: left.unit))
            }
        }
        return value
    }
    private func sum(): ?MermaidColorScalar {
        var value = product();
        if (value.isNone()) {
            return value
        }
        while (true) {
            space();
            var operation = ""
            if (take("+")) {
                operation = "+"
            } else if (take("-")) {
                operation = "-"
            } else {
                break
            }
            let other = product();
            if (other.isNone()) {
                return None<MermaidColorScalar>
            }
            let left = value.getOrThrow();
            let right = other.getOrThrow()
            if (left.unit != right.unit) {
                return None<MermaidColorScalar>
            }
            value = Some(MermaidColorScalar(if (operation == "+") {
                left.number + right.number
            } else {
                left.number - right.number
            }, unit: left.unit))
        }
        return value
    }
    private func component(): ?MermaidColorScalar {
        space()
        if (checkingSyntax && at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Identifier &&
            tokens[at].value.toAsciiLower() == "none") {
            at++
            return MermaidColorScalar(0.0, missing: true)
        }
        return scalar()
    }
    private func channels(name: String, spaceName!: String = ""): MermaidParsedColor {
        let one = component();
        if (one.isNone()) {
            return invalid("Missing first color component")
        }
        let legacy = take(",")
        if (legacy && !(name == "rgb" || name == "rgba" || name == "hsl" || name == "hsla")) {
            return invalid("Comma syntax is not valid for this color function")
        }
        let two = component();
        if (two.isNone()) {
            return invalid("Missing second color component")
        }
        if (legacy && !take(",")) {
            return invalid("Missing legacy component comma")
        }
        let three = component();
        if (three.isNone()) {
            return invalid("Missing third color component")
        }
        var alpha = 1.0
        if (if (legacy) {
            take(",")
        } else {
            take("/")
        }) {
            let parsedAlpha = component();
            if (parsedAlpha.isNone()) {
                return invalid("Missing alpha component")
            }
            if (legacy && parsedAlpha.getOrThrow().missing) {
                return invalid("Missing components require modern color syntax")
            }
            let value = parsedAlpha.getOrThrow().percentage(1.0)
            if (value.isNone()) {
                return invalid("Invalid alpha unit")
            };
            alpha = value.getOrThrow()
        }
        if (!take(")")) {
            return invalid("Color function has extra or unclosed components")
        }
        let a = one.getOrThrow();
        let b = two.getOrThrow();
        let c = three.getOrThrow()
        if (legacy && (a.missing || b.missing || c.missing)) {
            return invalid("Missing components require modern color syntax")
        }
        if (name == "rgb" || name == "rgba") {
            if ((legacy || checkingSyntax) && ((!a.missing && !b.missing && (a.unit == "%") != (b.unit == "%")) || (!a
                .missing && !c.missing && (a.unit == "%") != (c.unit == "%")) || (!b.missing && !c.missing &&
                (b.unit == "%") != (c.unit == "%")))) {
                return invalid("Legacy rgb components must use matching domains")
            }
            let r = a.percentage(255.0);
            let g = b.percentage(255.0);
            let blue = c.percentage(255.0)
            if (r.isNone() || g.isNone() || blue.isNone()) {
                return invalid("Invalid rgb component unit")
            }
            return MermaidParsedColor(
                Some(MermaidOutputColor(r.getOrThrow(), g.getOrThrow(), blue.getOrThrow(), alpha: alpha)))
        }
        if (name == "hsl" || name == "hsla" || name == "hwb") {
            let hue = a.angle()
            if (hue.isNone() ||
                !(b.unit == "%" || (checkingSyntax && !legacy && (b.missing || (name != "hwb" && b.unit.isEmpty())))) ||
                !(c.unit == "%" || (checkingSyntax && !legacy && (c.missing || (name != "hwb" && c.unit.isEmpty()))))) {
                return invalid("Invalid hue or percentage component")
            }
            if (name != "hwb") {
                return MermaidParsedColor(
                    Some(MermaidOutputColor.fromHsl(hue.getOrThrow(), b.number, c.number, alpha: alpha)))
            }
            let white = mermaidColorClamp(b.number / 100.0, 0.0, 1.0);
            let black = mermaidColorClamp(c.number / 100.0, 0.0, 1.0)
            if (white + black >= 1.0) {
                let gray = white / (white + black) * 255.0
                return MermaidParsedColor(Some(MermaidOutputColor(gray, gray, gray, alpha: alpha)))
            }
            let rgb = MermaidOutputColor.fromHsl(hue.getOrThrow(), 100.0, 50.0)
            return MermaidParsedColor(
                Some(
                    MermaidOutputColor(rgb.red * (1.0 - white - black) + white * 255.0,
                        rgb.green * (1.0 - white - black) + white * 255.0, rgb.blue * (1.0 - white - black) + white *
                            255.0, alpha: alpha)))
        }
        if (name == "color") {
            let r = a.percentage(1.0);
            let g = b.percentage(1.0);
            let blue = c.percentage(1.0)
            if (r.isNone() || g.isNone() || blue.isNone()) {
                return invalid("Invalid predefined-space component unit")
            }
            let v = [r.getOrThrow(), g.getOrThrow(), blue.getOrThrow()]
            if (spaceName == "display-p3") {
                return MermaidParsedColor(Some(mermaidColorP3ToSrgb(v, alpha)))
            }
            if (spaceName == "srgb-linear") {
                return MermaidParsedColor(
                    Some(
                        MermaidOutputColor(mermaidColorGamma(v[0]) * 255.0, mermaidColorGamma(v[1]) * 255.0,
                            mermaidColorGamma(v[2]) * 255.0, alpha: alpha, clip: false)))
            }
            if (spaceName == "srgb") {
                return MermaidParsedColor(
                    Some(MermaidOutputColor(v[0] * 255.0, v[1] * 255.0, v[2] * 255.0, alpha: alpha, clip: false)))
            }
            if (spaceName == "xyz" || spaceName == "xyz-d65") {
                return MermaidParsedColor(Some(mermaidColorXyzToSrgb(v, alpha)))
            }
            if (spaceName == "a98-rgb" || spaceName == "prophoto-rgb" || spaceName == "rec2020" || spaceName == "xyz-d50" ||
                spaceName == "display-p3-linear") {
                return MermaidParsedColor(None<MermaidOutputColor>,
                    reason: "Registered color space is valid but not yet converted by this candidate")
            }
            return invalid("Unrecognized predefined color space")
        }
        let ok = name == "oklab" || name == "oklch"
        let polar = name == "lch" || name == "oklch"
        let light = a.percentage(if (ok) {
            1.0
        } else {
            100.0
        })
        let second = b.percentage(if (ok) {
            0.4
        } else if (polar) {
            150.0
        } else {
            125.0
        })
        let third = if (polar) {
            c.angle()
        } else {
            c.percentage(if (ok) {
                0.4
            } else {
                125.0
            })
        }
        if (light.isNone() || second.isNone() || third.isNone()) {
            return invalid("Invalid Lab/Oklab component unit")
        }
        var x = second.getOrThrow();
        var y = third.getOrThrow()
        if (polar) {
            let chroma = max(0.0, x);
            let angle = y * 3.141592653589793 / 180.0
            x = chroma * cos(angle)
            y = chroma * sin(angle)
        }
        let v = [mermaidColorClamp(light.getOrThrow(), 0.0, if (ok) {
            1.0
        } else {
            100.0
        }), x, y]
        return MermaidParsedColor(Some(if (ok) {
            mermaidColorOklabToSrgb(v, alpha)
        } else {
            mermaidColorLabToSrgb(v, alpha)
        }))
    }
    private func weight(): ?Float64 {
        space()
        if (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Percentage) {
            let parsed = scalar().getOrThrow();
            return Some(parsed.number / 100.0)
        }
        return None<Float64>
    }
    private func mix(): MermaidParsedColor {
        if (word() != Some("in")) {
            return invalid("color-mix requires an explicit color space")
        }
        let spaceName = word();
        if (spaceName.isNone() || !take(",")) {
            return invalid("Invalid color-mix header")
        }
        let first = color(false);
        let firstWeight = weight()
        if (!take(",")) {
            return invalid("color-mix requires two colors")
        }
        let second = color(false);
        let secondWeight = weight()
        if (!take(")")) {
            return invalid("Invalid color-mix argument count")
        }
        if (!first.valid || !second.valid) {
            return invalid("Invalid color-mix operand")
        }
        let a = firstWeight.getOrDefault({
            => if (let Some(value) <- secondWeight) {
                1.0 - value
            } else {
                0.5
            }
        })
        let b = secondWeight.getOrDefault({
            => if (firstWeight.isSome()) {
                1.0 - a
            } else {
                0.5
            }
        })
        if (a.isNaN() || b.isNaN() || a < 0.0 || a > 1.0 || b < 0.0 || b > 1.0 || a + b == 0.0) {
            return invalid("Invalid color-mix percentages")
        }
        if (first.color.isNone() || second.color.isNone()) {
            return MermaidParsedColor(None<MermaidOutputColor>,
                requiresFacts: first.requiresFacts || second.requiresFacts,
                reason: "color-mix needs resolved operand colors")
        }
        let sum = a + b;
        let alphaMultiplier = min(1.0, sum);
        let leftWeight = a / sum;
        let rightWeight = b / sum
        let left = first.color.getOrThrow();
        let right = second.color.getOrThrow()
        let alpha = left.alpha * leftWeight + right.alpha * rightWeight
        if (alpha == 0.0) {
            return MermaidParsedColor(Some(MermaidOutputColor(0.0, 0.0, 0.0, alpha: 0.0)))
        }
        let linear = spaceName.getOrThrow() == "srgb-linear"
        if (!(linear || spaceName.getOrThrow() == "srgb")) {
            return MermaidParsedColor(None<MermaidOutputColor>,
                reason: "Selected static mixer needs a supported interpolation space")
        }
        let l = [left.red, left.green, left.blue];
        let r = [right.red, right.green, right.blue]
        let result = Array<Float64>(
            3,
            {
                i =>
                    let lv = if (linear) {
                        mermaidColorLinear(l[i] / 255.0)
                    } else {
                        l[i] / 255.0
                    }
                    let rv = if (linear) {
                        mermaidColorLinear(r[i] / 255.0)
                    } else {
                        r[i] / 255.0
                    }
                    let mixed = (lv * left.alpha * leftWeight + rv * right.alpha * rightWeight) / alpha
                    return (if (linear) {
                        mermaidColorGamma(mixed)
                    } else {
                        mixed
                    }) * 255.0
            }
        )
        return MermaidParsedColor(
            Some(MermaidOutputColor(result[0], result[1], result[2], alpha: alpha * alphaMultiplier, clip: false)))
    }
    func color(rootPaint: Bool): MermaidParsedColor {
        space();
        if (at >= tokens.size) {
            return invalid("Empty static color")
        }
        let token = tokens[at];
        at++
        if (token.kind == MermaidCssTokenKind.Hash) {
            if (let Some(value) <- mermaidColorHex("#" + token.value)) {
                return MermaidParsedColor(Some(value))
            }
            return invalid("Invalid hexadecimal color")
        }
        if (token.kind == MermaidCssTokenKind.Identifier) {
            let name = token.value.toAsciiLower()
            if (name == "none") {
                return if (rootPaint) {
                    MermaidParsedColor(None<MermaidOutputColor>, reason: "none")
                } else {
                    invalid("none is SVG paint, not a color operand")
                }
            }
            if (let Some(hex) <- mermaidOutputNamedColor(name)) {
                return MermaidParsedColor(mermaidColorHex(hex))
            }
            if (name == "currentcolor") {
                if (let Some(value) <- facts.currentColor) {
                    return fact(value, name)
                }
                return unresolved("currentColor fact is absent")
            }
            if (name == "inherit" || name == "initial" || name == "unset" || name == "revert" || name == "revert-layer") {
                return unresolved("CSS cascade keyword must be resolved by the canonical cascade: " + name)
            }
            if (mermaidOutputColorKeywordKnown(name)) {
                if (let Some(value) <- facts.systemColors.get(name)) {
                    return fact(value, name)
                }
                return unresolved("Cascade/system color fact is absent: " + name)
            }
            return invalid("Unrecognized color keyword")
        }
        if (token.kind != MermaidCssTokenKind.Function) {
            return invalid("Unexpected CSS token in color")
        }
        let name = token.value.toAsciiLower()
        if (name == "color-mix") {
            return mix()
        }
        if (name == "light-dark") {
            let light = color(false);
            if (!take(",")) {
                return invalid("light-dark requires two colors")
            }
            let dark = color(false);
            if (!take(")") || !light.valid || !dark.valid) {
                return invalid("Invalid light-dark operands")
            }
            if (let Some(value) <- facts.dark) {
                return if (value) {
                    dark
                } else {
                    light
                }
            }
            return unresolved("Used color-scheme fact is absent")
        }
        if (name == "color") {
            if (let Some(spaceName) <- word()) {
                return channels(name, spaceName: spaceName)
            }
            return invalid("Missing predefined color space")
        }
        if (name == "rgb" || name == "rgba" || name == "hsl" || name == "hsla" || name == "hwb" || name == "lab" ||
            name == "lch" || name == "oklab" || name == "oklch") {
            return channels(name)
        }
        if (name == "var") {
            // Caller canonical value pipeline resolves variables. This helper does not
            // implement another variable environment, fallback parser or host lookup.
            while (at < tokens.size) {
                at++
            }
            return unresolved("CSS variables must be resolved by the canonical value pipeline")
        }
        return invalid("Unrecognized selected static color function")
    }
}

protected func mermaidResolveStaticPaintColor(value: String, facts!: MermaidStaticColorFacts = MermaidStaticColorFacts()): MermaidStaticColorResult {
    let parser = MermaidStaticColorParser(value, facts);
    let result = parser.color(true)
    if (!parser.done()) {
        return MermaidStaticColorResult(None<String>, false, false, "Extra CSS tokens after color")
    }
    let rgba = if (let Some(color) <- result.color) {
        Some(color.rgba())
    } else if (result.valid && result.reason == "none") {
        Some("none")
    } else {
        None<String>
    }
    return MermaidStaticColorResult(rgba, result.valid, result.requiresFacts, result.reason)
}
