package mermaid4cj

import std.math.sqrt
import std.collection.ArrayList

// Block uses the fourteen shapes from the renderer svg/shapes.ts and the directional polygon from block/arrows.ts.
internal func blockArrowMask(directions: Array<String>): Int64 {
    var mask: Int64 = 0
    for (v in directions) {
        mask = mask | (match (v.trimAscii()) {
            case "right" => 1;
            case "left" => 2;
            case "up" => 4;
            case "down" => 8;
            case "x" => 3;
            case "y" => 12;
            case _ => 0
        })
    }
    return mask
}

internal func blockArrowAxis(mask: Int64): String {
    return if (mask != 0 && (mask & 12) == 0) {
        "x"
    } else if (mask != 0 && (mask & 3) == 0) {
        "y"
    } else {
        ""
    }
}

internal func blockShapeInset(form: String, h: Float64, side: Int64): Float64 {
    if (form == "odd" && side == 3) {
        return h / 4.0
    }
    if ((side & 1) != 0 && (form == "lean-r" || form == "lean-l" || form == "trap-b" || form == "trap-t")) {
        return h / 8.0
    }
    return 0.0
}

internal func blockShapeSize(form: String, tw: Float64, th: Float64, mask: Int64): (Float64, Float64, Float64, Float64) {
    let h = th + 24.0
    match (form) {
        case "lin-doc" => return (tw + 44.0, h + 10.0, 0.0, -5.0)
        case "block_arrow" =>
            let west = Float64((mask >> 1) & 1);
            let east = Float64(mask & 1)
            let north = Float64((mask >> 2) & 1);
            let south = Float64((mask >> 3) & 1)
            let axis = blockArrowAxis(mask)
            if (axis == "x") {
                let bh = max(th + 8.0, 14.0) + 14.0;
                let d = min(bh / 2.0, 20.0);
                return (max(tw + 12.0, 16.0) + d * (east + west), bh, (west - east) * d / 2.0, 0.0)
            }
            if (axis == "y") {
                let w = max(tw + 16.0, 14.0) + 14.0;
                let d = min(w / 2.0, 20.0);
                return (w, max(th + 8.0, 16.0) + d * (north + south), 0.0, (north - south) * d / 2.0)
            }
            return (max(tw + 16.0, 24.0) + 12.0 * (west + east), max(th + 8.0, 24.0) + 12.0 * (north + south), 6.0 * (west -
                    east), 6.0 * (north - south))
        case "stadium" => return (tw + h / 2.0 + 28.0, h, 0.0, 0.0)
        case "fr-rect" => return (tw + 52.0, h, 0.0, 0.0)
        case "cyl" =>
            let w = max(tw + 36.0, 56.0);
            let ry = min(12.0, max(6.0, w / 14.0))
            return (w, h + 2.0 * ry, 0.0, ry / 2.0)
        case "circle" | "dbl-circ" =>
            let pad = if (form == "circle") {
                16.0
            } else {
                26.0
            };
            let d = max(sqrt(tw * tw + th * th) + pad, pad + 28.0)
            return (d, d, 0.0, 0.0)
        case "diam" =>
            let a = tw + 16.0;
            let b = th + 8.0;
            return (a + 1.6 * b, a / 1.6 + b, 0.0, 0.0)
        case "odd" => return (tw + 36.0 + h / 4.0, h, 0.0, 0.0)
        case "hex" | "lean-r" | "lean-l" | "trap-b" | "trap-t" => return (tw + 36.0 + h / 2.0, h, 0.0, 0.0)
        case _ => return (max(tw + 36.0, 48.0), h, 0.0, 0.0)
    }
}

private func blockPolygon(points: Array<Float64>, attrs: String): String {
    let out = StringBuilder("<polygon points=\"")
    var i: Int64 = 0
    while (i < points.size) {
        if (i > 0) {
            out.append(" ")
        };
        out.append(chartNum(points[i]) + "," + chartNum(points[i + 1]));
        i += 2
    }
    return out.toString() + "\"" + attrs + "/>"
}

private func blockArrowPaint(mask: Int64, x: Float64, y: Float64, attrs: String): String {
    let p = ArrayList<Float64>()
    func put(a: Float64, b: Float64): Unit {
        p.add(a);
        p.add(b)
    }
    let east = (mask & 1) != 0;
    let west = (mask & 2) != 0;
    let north = (mask & 4) != 0;
    let south = (mask & 8) != 0
    match (blockArrowAxis(mask)) {
        case "x" =>
            let depth = min(y, 20.0);
            let s = y - 7.0;
            let x0 = if (west) {
                -x + depth
            } else {
                -x
            };
            let x1 = if (east) {
                x - depth
            } else {
                x
            }
            put(x0, -s);
            put(x1, -s);
            if (east) {
                put(x1, -y);
                put(x, 0.0);
                put(x1, y)
            }
            put(x1, s);
            put(x0, s);
            if (west) {
                put(x0, y);
                put(-x, 0.0);
                put(x0, -y)
            }
        case "y" =>
            let depth = min(x, 20.0);
            let s = x - 7.0;
            let y0 = if (north) {
                -y + depth
            } else {
                -y
            };
            let y1 = if (south) {
                y - depth
            } else {
                y
            }
            put(s, y0);
            put(s, y1);
            if (south) {
                put(x, y1);
                put(0.0, y);
                put(-x, y1)
            }
            put(-s, y1);
            put(-s, y0);
            if (north) {
                put(-x, y0);
                put(0.0, -y);
                put(x, y0)
            }
        case _ =>
            let x0 = if (west) {
                -x + 12.0
            } else {
                -x
            };
            let x1 = if (east) {
                x - 12.0
            } else {
                x
            }
            let y0 = if (north) {
                -y + 12.0
            } else {
                -y
            };
            let y1 = if (south) {
                y - 12.0
            } else {
                y
            }
            let cx = (x0 + x1) / 2.0;
            let cy = (y0 + y1) / 2.0;
            let kx = min(10.0, (x1 - x0) / 2.0);
            let ky = min(10.0, (y1 - y0) / 2.0)
            put(x0, y0);
            if (north) {
                put(cx - kx, y0);
                put(cx, -y);
                put(cx + kx, y0)
            }
            put(x1, y0);
            if (east) {
                put(x1, cy - ky);
                put(x, cy);
                put(x1, cy + ky)
            }
            put(x1, y1);
            if (south) {
                put(cx + kx, y1);
                put(cx, y);
                put(cx - kx, y1)
            }
            put(x0, y1);
            if (west) {
                put(x0, cy + ky);
                put(-x, cy);
                put(x0, cy - ky)
            }
    }
    return blockPolygon(p.toArray(), " stroke-linejoin=\"round\"" + attrs)
}

internal func blockShapeSvg(form: String, w: Float64, h: Float64, mask: Int64, attrs: String, line: String): String {
    let x = w / 2.0;
    let y = h / 2.0;
    let s = h / 4.0
    let rect = "<rect x=\"" + chartNum(-x) + "\" y=\"" + chartNum(-y) + "\" width=\"" + chartNum(w) + "\" height=\"" +
        chartNum(h) + "\""
    let rounded = if (attrs.contains(" style=\"")) {
        attrs.replace(" style=\"", " style=\"rx:var(--_r);")
    } else {
        attrs + " style=\"rx:var(--_r)\""
    }
    match (form) {
        case "block_arrow" => return blockArrowPaint(mask, x, y, attrs)
        case "lin-doc" =>
            return "<path d=\"M"+relPt(-x,-y)+"H"+chartNum(x)+"V"+chartNum(y-10.0)+"q"+
                chartNum(-w/4.0)+",-12 "+chartNum(-x)+",0t"+chartNum(-x)+",0Z\""+attrs+"/>"+
                "<path d=\"M"+relPt(-x+8.0,-y)+"V"+chartNum(y-6.0)+"\" fill=\"none\""+line+"/>"
        case "rounded" | "stadium" => return rect + " rx=\"" + chartNum(if (form == "stadium") {
            y
        } else {
            min(12.0, y)
        }) + "\"" + attrs + "/>"
        case "circle" | "dbl-circ" => return "<circle r=\"" + chartNum(x) + "\"" + attrs + "/>" + (if (form == "dbl-circ") {
            "<circle r=\"" + chartNum(x - 5.0) + "\" fill=\"none\"" + line + "/>"
        } else {
            ""
        })
        case "fr-rect" => return rect + rounded + "/><path d=\"M" + chartNum(8.0 - x) + "," + chartNum(-y) + "V" +
            chartNum(y) + "M" + chartNum(x - 8.0) + "," + chartNum(-y) + "V" + chartNum(y) + "\" fill=\"none\"" + line +
            "/>"
        case "cyl" =>
            let ry = min(12.0, max(6.0, w / 14.0));
            let top = chartNum(-y + ry);
            let bottom = chartNum(y - ry)
            let a = "A" + chartNum(x) + "," + chartNum(ry);
            let start = "M" + chartNum(-x) + "," + top + a
            return "<path d=\"" + start + " 0 0 1 " + chartNum(x) + "," + top + "V" + bottom + a + " 0 0 1 " + chartNum(
                -x) + "," + bottom + "Z\"" + attrs + "/><path d=\"" + start + " 0 0 0 " + chartNum(x) + "," + top +
                "\" fill=\"none\"" + line + "/>"
        case "diam" => return blockPolygon([0.0, -y, x, 0.0, 0.0, y, -x, 0.0], attrs)
        case "hex" => return blockPolygon([-x + s, -y, x - s, -y, x, 0.0, x - s, y, -x + s, y, -x, 0.0], attrs)
        case "odd" => return blockPolygon([-x, -y, x, -y, x, y, -x, y, -x + s, 0.0], attrs)
        case "lean-r" => return blockPolygon([-x + s, -y, x, -y, x - s, y, -x, y], attrs)
        case "lean-l" => return blockPolygon([-x, -y, x - s, -y, x, y, -x + s, y], attrs)
        case "trap-b" => return blockPolygon([-x + s, -y, x - s, -y, x, y, -x, y], attrs)
        case "trap-t" => return blockPolygon([-x, -y, x, -y, x - s, y, -x + s, y], attrs)
        case _ => return rect + rounded + "/>"
    }
}
