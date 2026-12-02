// Time-axis choices adapted from reference gantt/axis.ts.
// Copyright (c) 2026 kepano. MIT.
package mermaid4cj.layout

import std.collection.ArrayList
import std.time.{DateTime, TimeZone}
import std.math.{floor, log10, pow, sqrt}
import std.convert.*

private let ganttAxisMonths = ["January", "February", "March", "April", "May", "June", "July", "August", "September",
    "October", "November", "December"]
private let ganttAxisDays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
private let ganttAxisAuto: Array<(String, Int64, Int64)> = [("second", 1, 1000), ("second", 5, 5000),
    ("second", 15, 15000), ("second", 30, 30000), ("minute", 1, 60000), ("minute", 5, 300000), ("minute", 15, 900000),
    ("minute", 30, 1800000), ("hour", 1, 3600000), ("hour", 3, 10800000), ("hour", 6, 21600000), ("hour", 12, 43200000),
    ("day", 1, 86400000), ("day", 2, 172800000), ("week", 1, 604800000), ("month", 1, 2592000000),
    ("month", 3, 7776000000), ("year", 1, 31536000000)]

private func ganttAxisClip(value: Int64): Bool {
    return value >= -8640000000000000 && value <= 8640000000000000
}

private func ganttAxisMod(value: Int64, step: Int64): Int64 {
    let r = value % step;
    return if (r < 0) {
        r + step
    } else {
        r
    }
}

private func ganttAxisPad(value: Int64, fill: String, width: Int64): String {
    let sign = if (value < 0) {
        "-"
    } else {
        ""
    };
    var digits = if (value < 0) {
        (-value).toString()
    } else {
        value.toString()
    }
    if (!fill.isEmpty()) {
        while (digits.size < width) {
            digits = fill + digits
        }
    };
    return sign + digits
}

// One request-local calendar. Clock sampling is deliberately outside this class.
protected class GanttTimeAxis {
    private let zone: TimeZone
    protected GanttTimeAxis(timeZone: String) {
        zone = try {
            TimeZone.load(timeZone)
        } catch (_: Exception) {
            TimeZone.load("UTC")
        }
    }
    private func date(value: Int64): DateTime {
        return DateTime.fromUnixTimeStamp(Duration.millisecond * value).inTimeZone(zone)
    }
    private func millis(value: DateTime): Int64 {
        return value.toUnixTimeStamp().toMilliseconds()
    }
    private func civil(value: DateTime): DateTime {
        return DateTime.ofUTC(year: value.year, month: value.month, dayOfMonth: value.dayOfMonth)
    }
    private func localDay(value: DateTime): Int64 {
        return millis(DateTime.of(year: value.year, month: value.month, dayOfMonth: value.dayOfMonth, timeZone: zone))
    }
    protected func dayStart(value: Int64): Int64 {
        return floorBase(value, "day", 0)
    }
    protected func addYears(value: Int64, amount: Int64): Int64 {
        return offsetBase(value, "year", amount)
    }
    protected func weekdayName(value: Int64): String {
        return ganttAxisDays[date(value).dayOfWeek.toInteger()].toAsciiLower()
    }
    protected func weekdayNumber(value: Int64): Int64 {
        return date(value).dayOfWeek.toInteger()
    }
    protected func addDays(value: Int64, amount: Int64): Int64 {
        let d = date(value);
        let next = civil(d).addDays(amount)
        return millis(
            DateTime.of(year: next.year, month: next.month, dayOfMonth: next.dayOfMonth, hour: d.hour, minute: d.minute,
                second: d.second, nanosecond: d.nanosecond, timeZone: zone))
    }
    private func floorBase(value: Int64, unit: String, weekday: Int64): Int64 {
        if (unit == "millisecond") {
            return value
        };
        let d = date(value)
        let sub = d.nanosecond / 1000000
        match (unit) {
            case "second" => return value - sub
            case "minute" => return value - sub - d.second * 1000
            case "hour" => return value - sub - d.second * 1000 - d.minute * 60000
            case "day" => return localDay(d)
            case "week" => return localDay(civil(d).addDays(-ganttAxisMod(d.dayOfWeek.toInteger() - weekday, 7)))
            case "month" => return millis(DateTime.of(year: d.year, month: d.month, dayOfMonth: 1, timeZone: zone))
            case "year" => return millis(DateTime.of(year: d.year, month: 1, dayOfMonth: 1, timeZone: zone))
            case _ => throw IllegalArgumentException("Unknown Gantt tick unit")
        }
    }
    private func offsetBase(value: Int64, unit: String, step: Int64): Int64 {
        match (unit) {
            case "millisecond" => return value + step
            case "second" => return value + step * 1000
            case "minute" => return value + step * 60000
            case "hour" => return value + step * 3600000
            case "day" => return addDays(value, step)
            case "week" => return addDays(value, step * 7)
            case "month" =>
                let d = date(value);
                let c = civil(d).addMonths(step);
                return localDay(c)
            case "year" =>
                let d = date(value);
                let c = civil(d).addYears(step);
                return localDay(c)
            case _ => throw IllegalArgumentException("Unknown Gantt tick unit")
        }
    }
    private func field(value: Int64, unit: String): Int64 {
        let d = date(value)
        return match (unit) {
            case "second" => d.second;
            case "minute" => d.minute;
            case "hour" => d.hour
            case "day" => d.dayOfMonth - 1;
            case "month" => d.month.toInteger() - 1;
            case _ => 0
        }
    }
    private func floorTick(value: Int64, unit: String, step: Int64, weekday: Int64): ?Int64 {
        if (!ganttAxisClip(value)) {
            return None<Int64>
        }
        try {
            var v = floorBase(value, unit, weekday)
            if (step > 1) {
                if (unit == "millisecond") {
                    let exact = floor(Float64(v) / Float64(step)) * Float64(step)
                    if (exact < -8640000000000000.0 || exact > 8640000000000000.0) {
                        return None<Int64>
                    };
                    v = Int64(exact)
                } else if (unit == "year") {
                    let y = Int64(floor(Float64(date(v).year) / Float64(step))) * step
                    if (y < -300000 || y > 300000) {
                        return None<Int64>
                    }
                    v = millis(DateTime.of(year: y, month: 1, dayOfMonth: 1, timeZone: zone))
                } else if (unit == "week") {
                    let epoch = floorBase(0, "week", weekday)
                    let days = millis(civil(date(v))) - millis(civil(date(epoch)))
                    let weeks = Int64(floor(Float64(days) / 604800000.0))
                    let shift = -ganttAxisMod(weeks, step)
                    // More than210million civil days cannot stay in the
                    // 200million-day JS TimeClip domain from any valid date.
                    if (shift > 30000000 || shift < -30000000) {
                        return None<Int64>
                    }
                    v = offsetBase(v, "week", shift)
                } else {
                    while (ganttAxisClip(v) && field(v, unit) % step != 0) {
                        v = floorBase(v - 1, unit, weekday)
                    }
                }
            }
            return if (ganttAxisClip(v)) {
                Some(v)
            } else {
                None<Int64>
            }
        } catch (error: Exception) {
            throw IllegalArgumentException("gantt.axis.calendar: " + error.message)
        }
    }
    private func nextTick(value: Int64, unit: String, step: Int64, weekday: Int64): ?Int64 {
        try {
            var v = value
            if (unit == "millisecond") {
                let target = Float64(value) + Float64(step)
                if (target < -8640000000000000.0 || target > 8640000000000000.0) {
                    return None<Int64>
                }
            }
            if ((unit == "week" && (step > 30000000 || step < -30000000)) || (unit == "year" && (step > 1000000 ||
                step < -1000000))) {
                return None<Int64>
            }
            if (unit == "millisecond" || unit == "week" || unit == "year") {
                v = offsetBase(v, unit, step)
            } else {
                v = offsetBase(v, unit, 1)
                while (ganttAxisClip(v) && field(v, unit) % step != 0) {
                    v = offsetBase(v, unit, 1)
                }
            }
            return floorTick(v, unit, step, weekday)
        } catch (error: Exception) {
            throw IllegalArgumentException("gantt.axis.calendar: " + error.message)
        }
    }
    private func range(start: Int64, stop: Int64, unit: String, step: Int64, weekday: Int64, limit: Int64): ?Array<Int64> {
        let values = ArrayList<Int64>();
        let initial = floorTick(start - 1, unit, step, weekday)
        if (initial.isNone()) {
            return Some(values.toArray())
        };
        var cursor = nextTick(initial.getOrThrow(), unit, step, weekday)
        var previous: ?Int64 = None<Int64>
        while (let Some(value) <- cursor) {
            if (value > stop) {
                break
            }
            if (previous.isSome() && value <= previous.getOrThrow()) {
                throw IllegalArgumentException("gantt.axis.non-progress: calendar tick failed to advance")
            }
            if (values.size >= limit) {
                return None<Array<Int64>>
            };
            values.add(value);
            previous = Some(value)
            cursor = nextTick(value, unit, step, weekday)
        }
        return Some(values.toArray())
    }
    protected func intervalTicks(raw: String, weekday: String, start: Int64, stop: Int64, limit: Int64): ?Array<Int64> {
        if (!ganttAxisClip(start) || !ganttAxisClip(stop) || stop < start) {
            throw IllegalArgumentException("gantt.axis.domain: finite ordered JS dates required")
        }
        if (limit <= 0) {
            throw IllegalArgumentException("gantt.axis.tick-budget: positive interval budget required")
        }
        var at: Int64 = 0;
        while (at < raw.size && raw[at] >= b'0' && raw[at] <= b'9') {
            at++
        }
        if (at == 0 || raw[0] == b'0' || at == raw.size) {
            return None<Array<Int64>>
        }
        let unit = raw[at..];
        if (!["millisecond", "second", "minute", "hour", "day", "week", "month"].contains(unit)) {
            return None<Array<Int64>>
        }
        // Filtered calendars only distinguish field values below their cycle.
        // For epoch/week increments a step beyond the whole TimeClip domain has
        // no next finite tick. Decimal accumulation saturates before Int64 overflow.
        let cap = match (unit) {
            case "millisecond" => 8640000000000001;
            case "week" => 30000001
            case "second" | "minute" => 60;
            case "hour" => 24;
            case "day" => 31;
            case _ => 12
        }
        var step: Int64 = 0;
        var digit: Int64 = 0
        while (digit < at) {
            if (step < cap) {
                step = min(cap, step * 10 + Int64(raw[digit] - b'0'))
            };
            digit++
        }
        let ms = match (unit) {
            case "millisecond" => 1;
            case "second" => 1000;
            case "minute" => 60000;
            case "hour" => 3600000
            case "day" => 86400000;
            case "week" => 604800000;
            case _ => 2592000000
        }
        let cycle = match (unit) {
            case "second" | "minute" => 60;
            case "hour" => 24;
            case "day" => 31;
            case "month" => 12;
            case _ => step
        }
        if (Float64(stop - start) / (Float64(min(step, cycle)) * Float64(ms)) > Float64(limit)) {
            return None<Array<Int64>>
        }
        var week: Int64 = 0
        for (i in 0..ganttAxisDays.size) {
            if (ganttAxisDays[i].toAsciiLower() == weekday) {
                week = i
                break
            }
        }
        return range(start, stop, unit, step, week, limit)
    }
    private func tickStep(start: Float64, stop: Float64, count: Int64): Int64 {
        let value = (stop - start) / Float64(count);
        if (value <= 1.0) {
            return 1
        }
        let power = pow(10.0, floor(log10(value)));
        let error = value / power
        let factor = if (error >= sqrt(50.0)) {
            10.0
        } else if (error >= sqrt(10.0)) {
            5.0
        } else if (error >= sqrt(2.0)) {
            2.0
        } else {
            1.0
        }
        return max(1, Int64(power * factor))
    }
    protected func autoTicks(start: Int64, stop: Int64, count: Int64): Array<Int64> {
        if (!ganttAxisClip(start) || !ganttAxisClip(stop) || stop < start) {
            throw IllegalArgumentException("gantt.axis.domain: finite ordered JS dates required")
        }
        if (count <= 0 || count > 2305843009213693949) {
            throw IllegalArgumentException("gantt.axis.count: positive representable tick count required")
        }
        if (start == stop) {
            return range(start, stop, "millisecond", 1, 0, 4 * count + 8).getOrThrow()
        };
        let target = Float64(stop - start) / Float64(max(1, count));
        var i: Int64 = 0
        while (i < ganttAxisAuto.size && Float64(ganttAxisAuto[i][2]) <= target) {
            i++
        }
        var unit = "millisecond";
        var step: Int64 = 1
        if (i == ganttAxisAuto.size) {
            unit = "year"
            step = tickStep(Float64(start) / 31536000000.0, Float64(stop) / 31536000000.0, count)
        } else if (i == 0) {
            step = tickStep(Float64(start), Float64(stop), count)
        } else {
            let selected = if (target / Float64(ganttAxisAuto[i - 1][2]) < Float64(ganttAxisAuto[i][2]) / target) {
                i - 1
            } else {
                i
            };
            unit = ganttAxisAuto[selected][0]
            step = ganttAxisAuto[selected][1]
        }
        let result = range(start, stop, unit, step, 0, 4 * count + 8)
        if (result.isNone()) {
            throw IllegalArgumentException("gantt.axis.tick-budget: automatic tick limit exceeded")
        }
        return result.getOrThrow()
    }
    private func isoWeek(value: DateTime): (Int64, Int64) {
        let d = civil(value);
        let day = if (value.dayOfWeek.toInteger() == 0) {
            7
        } else {
            value.dayOfWeek.toInteger()
        }
        let y = d.addDays(4 - day).year;
        let jan = DateTime.ofUTC(year: y, month: 1, dayOfMonth: 4)
        let janDay = if (jan.dayOfWeek.toInteger() == 0) {
            7
        } else {
            jan.dayOfWeek.toInteger()
        }
        let monday = jan.addDays(1 - janDay);
        return (y, (millis(d) - millis(monday)) / 604800000 + 1)
    }
    protected func format(value: Int64, specifier: String): String {
        if (!ganttAxisClip(value)) {
            throw IllegalArgumentException("gantt.axis.timeclip: formatted date is outside JS date domain")
        }
        let d = date(value);
        var out = "";
        var at: Int64 = 0
        while (at < specifier.size) {
            let found = specifier.indexOf("%", at);
            if (found.isNone()) {
                out += specifier[at..]
                break
            }
            let start = found.getOrThrow();
            out += specifier[at..start]
            at = start + 1
            if (at >= specifier.size) {
                break
            }
            var fill = "0";
            let mark = specifier[at..at + 1]
            if (mark == "-" || mark == "_" || mark == "0") {
                fill = if (mark == "-") {
                    ""
                } else if (mark == "_") {
                    " "
                } else {
                    "0"
                };
                at++
            }
            if (at >= specifier.size) {
                break
            };
            let first = specifier[at];
            let length: Int64 = if (first < 0x80) {
                1
            } else if (first < 0xe0) {
                2
            } else if (first < 0xf0) {
                3
            } else {
                4
            }
            let token = specifier[at..at + length];
            at += length
            if (token == "e" && mark != "-" && mark != "_" && mark != "0") {
                fill = " "
            }
            let dow = d.dayOfWeek.toInteger();
            let month = d.month.toInteger()
            let yday = (millis(civil(d)) - millis(DateTime.ofUTC(year: d.year, month: 1, dayOfMonth: 1))) / 86400000
            out += match (token) {
                case "a" => ganttAxisDays[dow][..3];
                case "A" => ganttAxisDays[dow]
                case "b" => ganttAxisMonths[month - 1][..3];
                case "B" => ganttAxisMonths[month - 1]
                case "c" => format(value, "%x, %X");
                case "d" | "e" => ganttAxisPad(d.dayOfMonth, fill, 2)
                case "f" => ganttAxisPad(d.nanosecond / 1000000, fill, 3) + "000"
                case "g" => ganttAxisPad(isoWeek(d)[0] % 100, fill, 2);
                case "G" => ganttAxisPad(isoWeek(d)[0] % 10000, fill, 4)
                case "H" => ganttAxisPad(d.hour, fill, 2);
                case "I" => ganttAxisPad(if (d.hour % 12 == 0) {
                    12
                } else {
                    d.hour % 12
                }, fill, 2)
                case "j" => ganttAxisPad(yday + 1, fill, 3);
                case "L" => ganttAxisPad(d.nanosecond / 1000000, fill, 3)
                case "m" => ganttAxisPad(month, fill, 2);
                case "M" => ganttAxisPad(d.minute, fill, 2)
                case "p" =>
                    if (d.hour >= 12) {
                        "PM"
                    } else {
                        "AM"
                    };
                case "q" => (1 + (month - 1) / 3).toString()
                case "Q" => value.toString();
                case "s" => Int64(floor(Float64(value) / 1000.0)).toString()
                case "S" => ganttAxisPad(d.second, fill, 2);
                case "u" => (if (dow == 0) {
                    7
                } else {
                    dow
                }).toString()
                case "U" => ganttAxisPad((yday + 7 - dow) / 7, fill, 2);
                case "V" => ganttAxisPad(isoWeek(d)[1], fill, 2)
                case "w" => dow.toString();
                case "W" => ganttAxisPad((yday + 7 - ganttAxisMod(dow - 1, 7)) / 7, fill, 2)
                case "x" => format(value, "%-m/%-d/%Y");
                case "X" => format(value, "%-I:%M:%S %p")
                case "y" => ganttAxisPad(d.year % 100, fill, 2);
                case "Y" => ganttAxisPad(d.year % 10000, fill, 4)
                case "Z" =>
                    let z = d.zoneOffset.toMilliseconds() / 60000;
                    let n = if (z < 0) {
                        -z
                    } else {
                        z
                    };
                    (if (z < 0) {
                        "-"
                    } else {
                        "+"
                    }) + ganttAxisPad(n / 60, "0", 2) + ganttAxisPad(n % 60, "0", 2)
                case "%" => "%";
                case _ => token
            }
        }
        return out
    }
}
