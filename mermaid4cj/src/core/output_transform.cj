package mermaid4cj.core

import std.collection.ArrayList
import std.math.{sin, cos, tan}

// Standard SVG/CSS2D column-vector affine facts. The family uses the same
// matrix for geometry bounds and output; the writer never estimates a bbox.
protected struct MermaidAffineTransform {
    protected MermaidAffineTransform(protected let a!: Float64 = 1.0, protected let b!: Float64 = 0.0,
        protected let c!: Float64 = 0.0, protected let d!: Float64 = 1.0, protected let e!: Float64 = 0.0,
        protected let f!: Float64 = 0.0) {}
    protected func then(right: MermaidAffineTransform): MermaidAffineTransform {
        return MermaidAffineTransform(a: a * right.a + c * right.b, b: b * right.a + d * right.b,
            c: a * right.c + c * right.d, d: b * right.c + d * right.d, e: a * right.e + c * right.f + e,
            f: b * right.e + d * right.f + f)
    }
    protected func point(x: Float64, y: Float64): (Float64, Float64) {
        return (a * x + c * y + e, b * x + d * y + f)
    }
    protected func bounds(x: Float64, y: Float64, width: Float64, height: Float64): (Float64, Float64, Float64, Float64) {
        var left = Float64.Inf;
        var top = Float64.Inf;
        var right = -Float64.Inf
        var bottom = -Float64.Inf
        for ((px, py) in [point(x, y), point(x + width, y), point(x, y + height), point(x + width, y + height)]) {
            left = min(left, px)
            top = min(top, py)
            right = max(right, px)
            bottom = max(bottom, py)
        }
        return (left, top, right - left, bottom - top)
    }
    protected func css(): String {
        return "matrix(" + mermaidJsNumberString(a) + "," + mermaidJsNumberString(b) + "," + mermaidJsNumberString(c) +
            "," + mermaidJsNumberString(d) + "," + mermaidJsNumberString(e) + "," + mermaidJsNumberString(f) + ")"
    }
}

internal func mermaidCssTransformArguments(source: String): Array<String> {
    let out = ArrayList<String>();
    var start: Int64 = 0;
    var depth: Int64 = 0
    for (token in mermaidCssTokens(source)) {
        if (token.kind == MermaidCssTokenKind.Function || (token.kind == MermaidCssTokenKind.Delimiter && token.value ==
            "(")) {
            depth++
        } else if (token.kind == MermaidCssTokenKind.Delimiter && token.value == ")") {
            depth--
        } else if (depth == 0 && (token.kind == MermaidCssTokenKind.Whitespace || (token.kind == MermaidCssTokenKind
            .Delimiter && token.value == ","))) {
            let part = source[start..token.start].trimAscii();
            if (!part.isEmpty()) {
                out.add(part)
            };
            start = token.end
        }
    }
    let tail = source[start..].trimAscii();
    if (!tail.isEmpty()) {
        out.add(tail)
    };
    return out.toArray()
}

internal func mermaidCssTransformNumber(raw: String): ?Float64 {
    if (let Some(value) <- MermaidCssTokenLengthReader(raw, 16.0, 16.0, None).read()) {
        if (value.dimension == 0) {
            return Some(value.value)
        }
    };
    return None
}

internal func mermaidCssTransformScale(raw: String): ?Float64 {
    for (token in mermaidCssTokens(raw)) {
        if (token.kind == MermaidCssTokenKind.Dimension) {
            return None
        }
    }
    if (let Some(value) <- MermaidCssTokenLengthReader(raw, 16.0, 16.0, Some(1.0)).read()) {
        if (value.dimension == 0 || value.dimension == 1) {
            return Some(value.value)
        }
    };
    return None
}

internal func mermaidCssTransformLength(raw: String, fontSize: Float64, reference: ?Float64): ?Float64 {
    if (let Some(value) <- MermaidCssTokenLengthReader(raw, fontSize, 16.0, reference).read()) {
        if (value.dimension == 1 || (value.dimension == 0 && value.value == 0.0)) {
            return Some(value.value)
        }
    };
    return None
}

internal func mermaidCssTransformAngle(raw: String): ?Float64 {
    if (let Some(value) <- MermaidCssTokenLengthReader(raw, 16.0, 16.0, None, angles: true).read()) {
        if (value.dimension == 2 || (value.dimension == 0 && value.value == 0.0)) {
            return Some(value.value)
        }
    };
    return None
}

protected func mermaidCssTransform(value: String, fontSize!: Float64 = 16.0, width!: ?Float64 = None,
    height!: ?Float64 = None): ?MermaidAffineTransform {
    if (value.trimAscii().toAsciiLower() == "none") {
        return Some(MermaidAffineTransform())
    }
    let tokens = mermaidCssTokens(value);
    var at: Int64 = 0;
    var matrix = MermaidAffineTransform();
    var any = false
    while (at < tokens.size) {
        if (tokens[at].kind == MermaidCssTokenKind.Whitespace) {
            at++;
            continue
        }
        let token = tokens[at];
        at++;
        if (token.kind != MermaidCssTokenKind.Function) {
            return None
        }
        var depth: Int64 = 1;
        let start = token.end
        while (at < tokens.size && depth > 0) {
            let next = tokens[at];
            at++
            if (next.kind == MermaidCssTokenKind.Function || (next.kind == MermaidCssTokenKind.Delimiter &&
                next.value == "(")) {
                depth++
            } else if (next.kind == MermaidCssTokenKind.Delimiter && next.value == ")") {
                depth--
            }
        }
        if (depth != 0) {
            return None
        }
        let raw = value[start..tokens[at - 1].start];
        let args = mermaidCssTransformArguments(raw);
        let name = token.value.toAsciiLower()
        if (args.size > 1 && raw.split(",").size != args.size) {
            return None
        }
        var transform = MermaidAffineTransform()
        if (name == "matrix") {
            if (args.size != 6 || raw.split(",").size != 6) {
                return None
            };
            let numbers = ArrayList<Float64>()
            for (arg in args) {
                if (let Some(n) <- mermaidCssTransformNumber(arg)) {
                    numbers.add(n)
                } else {
                    return None
                }
            }
            transform = MermaidAffineTransform(a: numbers[0], b: numbers[1], c: numbers[2], d: numbers[3], e: numbers[4],
                f: numbers[5])
        } else if (name == "translate" || name == "translatex" || name == "translatey") {
            if (args.isEmpty() || args.size > 2 || (name != "translate" && args.size != 1)) {
                return None
            }
            var x = 0.0;
            var y = 0.0
            if (name == "translatey") {
                if (let Some(n) <- mermaidCssTransformLength(args[0], fontSize, height)) {
                    y = n
                } else {
                    return None
                }
            } else {
                if (let Some(n) <- mermaidCssTransformLength(args[0], fontSize, width)) {
                    x = n
                } else {
                    return None
                }
                if (args.size == 2) {
                    if (let Some(n) <- mermaidCssTransformLength(args[1], fontSize, height)) {
                        y = n
                    } else {
                        return None
                    }
                }
            };
            transform = MermaidAffineTransform(e: x, f: y)
        } else if (name == "scale" || name == "scalex" || name == "scaley") {
            if (args.isEmpty() || args.size > 2 || (name != "scale" && args.size != 1)) {
                return None
            }
            let first = mermaidCssTransformScale(args[0]);
            if (first.isNone()) {
                return None
            };
            var x = first.getOrThrow();
            var y = x
            if (name == "scalex") {
                y = 1.0
            } else if (name == "scaley") {
                y = x
                x = 1.0
            } else if (args.size == 2) {
                if (let Some(n) <- mermaidCssTransformScale(args[1])) {
                    y = n
                } else {
                    return None
                }
            }
            transform = MermaidAffineTransform(a: x, d: y)
        } else if (name == "rotate") {
            if (args.size != 1) {
                return None
            };
            let angle = mermaidCssTransformAngle(args[0]);
            if (angle.isNone()) {
                return None
            }
            let c = cos(angle.getOrThrow());
            let s = sin(angle.getOrThrow());
            transform = MermaidAffineTransform(a: c, b: s, c: -s, d: c)
        } else if (name == "skew" || name == "skewx" || name == "skewy") {
            if (args.isEmpty() || args.size > 2 || (name != "skew" && args.size != 1)) {
                return None
            }
            let first = mermaidCssTransformAngle(args[0]);
            if (first.isNone()) {
                return None
            };
            var x = 0.0;
            var y = 0.0
            if (name == "skewy") {
                y = tan(first.getOrThrow())
            } else {
                x = tan(first.getOrThrow())
            }
            if (args.size == 2) {
                if (let Some(n) <- mermaidCssTransformAngle(args[1])) {
                    y = tan(n)
                } else {
                    return None
                }
            }
            transform = MermaidAffineTransform(b: y, c: x)
        } else {
            return None
        }
        matrix = matrix.then(transform)
        any = true
        for (n in [matrix.a, matrix.b, matrix.c, matrix.d, matrix.e, matrix.f]) {
            if (!mermaidFinite(n)) {
                return None
            }
        }
    }
    return if (any) {
        Some(matrix)
    } else {
        None
    }
}

protected func mermaidCssTransformOrigin(value: String, fontSize!: Float64 = 16.0, width!: ?Float64 = None,
    height!: ?Float64 = None): ?(Float64, Float64) {
    let args = mermaidCssTransformArguments(value)
    if (args.isEmpty() || args.size > 2) {
        return None
    }
    var x = args[0].toAsciiLower();
    var y = if (args.size == 2) {
        args[1].toAsciiLower()
    } else {
        "center"
    }
    if (args.size == 1 && (x == "top" || x == "bottom")) {
        y = x
        x = "center"
    } else if ((x == "top" || x == "bottom") && (y == "left" || y == "right" || y == "center")) {
        let old = x;
        x = y
        y = old
    }
    x = match (x) {
        case "left" => "0%";
        case "center" => "50%";
        case "right" => "100%";
        case _ => x
    }
    y = match (y) {
        case "top" => "0%";
        case "center" => "50%";
        case "bottom" => "100%";
        case _ => y
    }
    if (let Some(px) <- mermaidCssTransformLength(x, fontSize, width)) {
        if (let Some(py) <- mermaidCssTransformLength(y, fontSize, height)) {
            return Some((px, py))
        }
    };
    return None
}
