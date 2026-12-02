package mermaid4cj.core

import std.collection.ArrayList

// Decimal specialization of ECMA262ed14 6.1.6.1.20, including its recommended
// shortest/closest/even choice. Exact integer intervals select the shortest
// decimal that round-trips to the same Float64; midpoint ties select even.
protected func mermaidJsNumberString(value: Float64): String {
    let bits = value.toBits();
    let exponent = Int64((bits >> 52) & 0x7FF)
    let mantissa = bits & 0x000FFFFFFFFFFFFF;
    let negative = (bits & 0x8000000000000000) != 0
    if (exponent == 2047) {
        if (mantissa != 0) {
            return "NaN"
        };
        return if (negative) {
            "-Infinity"
        } else {
            "Infinity"
        }
    }
    if (exponent == 0 && mantissa == 0) {
        return "0"
    }
    // ECMA decimal form is an ordinary integer throughout this exact range.
    // Keep nonintegers and larger magnitudes on the original shortest path.
    if (value >= -9007199254740991.0 && value <= 9007199254740991.0) {
        let integer = Int64(value)
        if (Float64(integer) == value) {
            return integer.toString()
        }
    }
    let m2 = if (exponent == 0) {
        mantissa
    } else {
        mantissa | 0x0010000000000000
    }
    let e2 = if (exponent == 0) {
        1 - 1023 - 52 - 2
    } else {
        exponent - 1023 - 52 - 2
    }
    let center = m2 * 4;
    let above = center + 2
    let below = center - 1 - (if (mantissa != 0 || exponent <= 1) {
        UInt64(1)
    } else {
        UInt64(0)
    })
    var numerator = JsDecimalUInt.fromNumber(center).timesPower2(max(0, e2))
    var lower = JsDecimalUInt.fromNumber(below).timesPower2(max(0, e2))
    var upper = JsDecimalUInt.fromNumber(above).timesPower2(max(0, e2))
    var denominator = JsDecimalUInt.fromNumber(1).timesPower2(max(0, -e2))
    var decimalExponent = numerator.decimalDigits() - denominator.decimalDigits()
    let scaledComparison = if (decimalExponent >= 0) {
        numerator.compare(denominator.timesPower10(decimalExponent))
    } else {
        numerator.timesPower10(-decimalExponent).compare(denominator)
    }
    if (scaledComparison < 0) {
        decimalExponent--
    }
    if (decimalExponent >= 0) {
        denominator = denominator.timesPower10(decimalExponent)
    } else {
        numerator = numerator.timesPower10(-decimalExponent)
        lower = lower.timesPower10(-decimalExponent)
        upper = upper.timesPower10(-decimalExponent)
    }
    var remainder = numerator;
    var coefficient: UInt64 = 0;
    var precision: Int64 = 1;
    let inclusive = (m2 & 1) == 0
    while (precision <= 17) {
        var digit: UInt64 = 0
        while (remainder.compare(denominator) >= 0) {
            remainder = remainder.minus(denominator)
            digit++
        }
        coefficient = coefficient * 10 + digit
        let floorValid = jsDecimalInside(denominator.timesInteger(coefficient), lower, upper, inclusive)
        let ceilValid = jsDecimalInside(denominator.timesInteger(coefficient + 1), lower, upper, inclusive)
        if (floorValid || ceilValid) {
            let closeness = remainder.timesSmall(2).compare(denominator)
            if (!floorValid || (ceilValid && (closeness > 0 || (closeness == 0 && (coefficient & 1) != 0)))) {
                coefficient++
            }
            return jsDecimalRepresentation(coefficient, decimalExponent - precision + 1, negative)
        }
        remainder = remainder.timesSmall(10)
        lower = lower.timesSmall(10)
        upper = upper.timesSmall(10)
        precision++
    }
    throw IllegalStateException("Float64 decimal interval has no shortest17digit representation")
}

private func jsDecimalInside(value: JsDecimalUInt, lower: JsDecimalUInt, upper: JsDecimalUInt, inclusive: Bool): Bool {
    let lo = value.compare(lower);
    let hi = value.compare(upper)
    return (lo > 0 || (inclusive && lo == 0)) && (hi < 0 || (inclusive && hi == 0))
}

private func jsDecimalRepresentation(input: UInt64, exponent: Int64, negative: Bool): String {
    var coefficient = input;
    var scale = exponent
    while (coefficient % 10 == 0) {
        coefficient /= 10
        scale++
    }
    let digits = coefficient.toString();
    let position = digits.size + scale;
    let sign = if (negative) {
        "-"
    } else {
        ""
    }
    if (position > 0 && position <= 21) {
        if (position >= digits.size) {
            var result = sign + digits;
            for (_ in 0..position - digits.size) {
                result += "0"
            };
            return result
        }
        return sign + digits[0..position] + "." + digits[position..]
    }
    if (position <= 0 && position > -6) {
        var result = sign + "0.";
        for (_ in 0..-position) {
            result += "0"
        };
        return result + digits
    }
    let power = position - 1
    return sign + digits[0..1] + (if (digits.size > 1) {
        "." + digits[1..]
    } else {
        ""
    }) + "e" + (if (power < 0) {
        "-"
    } else {
        "+"
    }) + (if (power < 0) {
        -power
    } else {
        power
    }).toString()
}
// File-private unsigned exact arithmetic for this formatter only. Base1e9 keeps
// all elementary products/carries within UInt64; no generic/public big-number API.
private class JsDecimalUInt {
    let units: ArrayList<UInt32>
    JsDecimalUInt(units: ArrayList<UInt32>) {
        this.units = units
        while (units.size > 1 && units[units.size - 1] == 0) {
            units.remove(at: units.size - 1)
        }
    }
    static func fromNumber(value: UInt64): JsDecimalUInt {
        let result = ArrayList<UInt32>();
        var number = value
        while (number > 0) {
            result.add(UInt32(number % 1000000000));
            number /= 1000000000
        }
        if (result.isEmpty()) {
            result.add(0)
        };
        return JsDecimalUInt(result)
    }
    func compare(other: JsDecimalUInt): Int64 {
        if (units.size < other.units.size) {
            return -1
        };
        if (units.size > other.units.size) {
            return 1
        }
        var point = units.size
        while (point > 0) {
            point--;
            if (units[point] < other.units[point]) {
                return -1
            };
            if (units[point] > other.units[point]) {
                return 1
            }
        }
        return 0
    }
    func minus(other: JsDecimalUInt): JsDecimalUInt {
        let result = ArrayList<UInt32>();
        var borrow: Int64 = 0
        for (i in 0..units.size) {
            var digit = Int64(units[i]) - (if (i < other.units.size) {
                Int64(other.units[i])
            } else {
                0
            }) - borrow
            if (digit < 0) {
                digit += 1000000000
                borrow = 1
            } else {
                borrow = 0
            };
            result.add(UInt32(digit))
        }
        if (borrow != 0) {
            throw IllegalStateException("Negative formatter integer")
        }
        return JsDecimalUInt(result)
    }
    func timesSmall(factor: UInt64): JsDecimalUInt {
        let result = ArrayList<UInt32>();
        var carry: UInt64 = 0
        for (digit in units) {
            let value = UInt64(digit) * factor + carry;
            result.add(UInt32(value % 1000000000));
            carry = value / 1000000000
        }
        while (carry > 0) {
            result.add(UInt32(carry % 1000000000));
            carry /= 1000000000
        }
        return JsDecimalUInt(result)
    }
    func timesInteger(value: UInt64): JsDecimalUInt {
        let other = JsDecimalUInt.fromNumber(value);
        let output = Array<UInt64>(units.size + other.units.size, repeat: 0)
        for (i in 0..units.size) {
            var carry: UInt64 = 0
            for (j in 0..other.units.size) {
                let product = UInt64(units[i]) * UInt64(other.units[j]) + output[i + j] + carry
                output[i + j] = product % 1000000000
                carry = product / 1000000000
            };
            output[i + other.units.size] = carry
        }
        let result = ArrayList<UInt32>();
        for (digit in output) {
            result.add(UInt32(digit))
        };
        return JsDecimalUInt(result)
    }
    func timesPower2(exponent: Int64): JsDecimalUInt {
        var result: JsDecimalUInt = this;
        var remaining = exponent
        while (remaining >= 29) {
            result = result.timesSmall(536870912)
            remaining -= 29
        }
        if (remaining > 0) {
            result = result.timesSmall(UInt64(1) << remaining)
        };
        return result
    }
    func timesPower10(exponent: Int64): JsDecimalUInt {
        let result = ArrayList<UInt32>();
        for (_ in 0..exponent / 9) {
            result.add(0)
        }
        for (digit in units) {
            result.add(digit)
        }
        var factor: UInt64 = 1;
        for (_ in 0..exponent % 9) {
            factor *= 10
        }
        return JsDecimalUInt(result).timesSmall(factor)
    }
    func decimalDigits(): Int64 {
        return (units.size - 1) * 9 + units[units.size - 1].toString().size
    }
}
