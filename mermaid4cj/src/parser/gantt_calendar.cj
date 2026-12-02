package mermaid4cj.parser

import std.collection.ArrayList
import std.time.{DateTime, TimeZone}
import std.convert.*
import std.math.floor

private let ganttMonthNames: Array<String> = ["January", "February", "March", "April", "May", "June", "July", "August",
    "September", "October", "November", "December"]
private let ganttDayNames: Array<String> = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
private let ganttDateTokens: Array<String> = ["YYYY", "GGGG", "gggg", "MMMM", "dddd", "MMM", "ddd", "zzz", "SSS", "YY",
    "MM", "DD", "Do", "HH", "hh", "mm", "ss", "SS", "ZZ", "WW", "ww", "wo", "dd", "kk", "Y", "M", "D", "H", "h", "m",
    "s", "S", "A", "a", "Z", "Q", "W", "w", "k", "X", "x", "d", "z"]

internal func ganttPadded(value: Int64, width: Int64): String {
    var result = value.toString();
    while (result.size < width) {
        result = "0" + result
    };
    return result
}

internal func ganttNumeric(text: String): ?Int64 {
    if (text.isEmpty()) {
        return None
    };
    var value: Int64 = 0
    for (byte in text.toArray()) {
        if (byte < b'0' || byte > b'9') {
            return None
        };
        if (value > 9000000000000000) {
            return None
        };
        value = value * 10 + Int64(byte - b'0')
    }
    return Some(value)
}

internal func ganttAllDigits(text: String): Bool {
    if (text.isEmpty()) {
        return false
    };
    for (byte in text.toArray()) {
        if (byte < b'0' || byte > b'9') {
            return false
        }
    };
    return true
}

internal func ganttSignedNumeric(text: String): ?Int64 {
    if (text.startsWith("-")) {
        if (let Some(value) <- ganttNumeric(text[1..])) {
            return Some(-value)
        };
        return None
    }
    return ganttNumeric(text)
}

internal func ganttTimeValid(millis: Int64): Bool {
    return millis >= -8640000000000000 && millis <= 8640000000000000
}

private func ganttLegacySpace(rune: Rune): Bool {
    let code = UInt32(rune)
    return (code >= 9 && code <= 13) || code == 32 || code == 160 || code == 5760 || (code >= 8192 && code <= 8202) ||
        code == 8232 || code == 8233 || code == 8239 || code == 8287 || code == 12288 || code == 65279
}

private func ganttLegacyWords(text: String): Array<String> {
    let words = ArrayList<String>();
    var word = ""
    for (rune in (text + " ").runes()) {
        if (ganttLegacySpace(rune) || rune == r'/' || rune == r'-' || rune == r'.' || rune == r',') {
            if (!word.isEmpty()) {
                words.add(word);
                word = ""
            }
        } else {
            word += rune.toString()
        }
    }
    return words.toArray()
}

private func ganttOrdinal(value: Int64): String {
    return value.toString() + (if (value % 100 >= 11 && value % 100 <= 13) {
        "th"
    } else {
        match (value % 10) {
            case 1 => "st";
            case 2 => "nd";
            case 3 => "rd";
            case _ => "th"
        }
    })
}

internal func ganttFormatParts(format: String): Array<String> {
    let result = ArrayList<String>();
    var position: Int64 = 0
    while (position < format.size) {
        if (format[position] == b'[') {
            if (let Some(close) <- format.indexOf("]", position + 1)) {
                result.add(format[position..close + 1]);
                position = close + 1
                continue
            }
        }
        var found = false
        for (token in ganttDateTokens) {
            if (format[position..].startsWith(token)) {
                result.add(token);
                position += token.size
                found = true
                break
            }
        }
        if (!found) {
            let byte = format[position];
            let length: Int64 = if (byte < 0x80) {
                1
            } else if (byte < 0xE0) {
                2
            } else if (byte < 0xF0) {
                3
            } else {
                4
            };
            result.add(format[position..position + length]);
            position += length
        }
    }
    return result.toArray()
}

protected class GanttCalendar {
    let zone: TimeZone
    let now: DateTime
    var strictFormatError: ?String = None
    var lastStartInvalidDate = false
    var usesRequestClock = false
    var usesRequestTimeZone = false
    protected GanttCalendar(nowMillis: Int64, timeZone: String) {
        zone = try {
            TimeZone.load(timeZone)
        } catch (_: Exception) {
            TimeZone.load("UTC")
        }
        now = DateTime.fromUnixTimeStamp(Duration.millisecond * nowMillis).inTimeZone(zone)
    }
    func date(millis: Int64): DateTime {
        usesRequestTimeZone = true
        return DateTime.fromUnixTimeStamp(Duration.millisecond * millis).inTimeZone(zone)
    }
    func millis(value: DateTime): Int64 {
        return value.toUnixTimeStamp().toMilliseconds()
    }
    func today(): Int64 {
        usesRequestTimeZone = true
        return millis(DateTime.of(year: now.year, month: now.month, dayOfMonth: now.dayOfMonth, timeZone: zone))
    }
    func isoWeekInfo(value: DateTime): (Int64, Int64) {
        let civil = DateTime.ofUTC(year: value.year, month: value.month, dayOfMonth: value.dayOfMonth)
        let weekday = if (value.dayOfWeek.toInteger() == 0) {
            7
        } else {
            value.dayOfWeek.toInteger()
        }
        let year = civil.addDays(4 - weekday).year
        let january = DateTime.ofUTC(year: year, month: 1, dayOfMonth: 4)
        let januaryWeekday = if (january.dayOfWeek.toInteger() == 0) {
            7
        } else {
            january.dayOfWeek.toInteger()
        }
        let monday = january.addDays(1 - januaryWeekday)
        return (year, (millis(civil) - millis(monday)) / 604800000 + 1)
    }
    protected func format(millis: Int64, pattern: String): String {
        // Exact epoch formats do not inspect request-local calendar fields.
        if (pattern == "x") {
            return millis.toString()
        }
        if (pattern == "X") {
            return Int64(floor(Float64(millis) / 1000.0)).toString()
        }
        let value = date(millis);
        let month = value.month.toInteger();
        let dow = value.dayOfWeek.toInteger();
        var text = ""
        for (token in ganttFormatParts(pattern)) {
            text += match (token) {
                case "YYYY" => ganttPadded(value.year, 4)
                case "YY" => ganttPadded(value.year % 100, 2)
                case "Y" => "Y"
                case "M" => month.toString()
                case "MM" => ganttPadded(month, 2)
                case "MMM" => ganttMonthNames[month - 1][0..3]
                case "MMMM" => ganttMonthNames[month - 1]
                case "D" => value.dayOfMonth.toString()
                case "DD" => ganttPadded(value.dayOfMonth, 2)
                case "Do" => ganttOrdinal(value.dayOfMonth)
                case "d" => dow.toString()
                case "dd" => ganttDayNames[dow][0..2]
                case "ddd" => ganttDayNames[dow][0..3]
                case "dddd" => ganttDayNames[dow]
                case "H" => value.hour.toString()
                case "HH" => ganttPadded(value.hour, 2)
                case "h" => (if (value.hour % 12 == 0) {
                    12
                } else {
                    value.hour % 12
                }).toString()
                case "hh" => ganttPadded(if (value.hour % 12 == 0) {
                    12
                } else {
                    value.hour % 12
                }, 2)
                case "m" => value.minute.toString()
                case "mm" => ganttPadded(value.minute, 2)
                case "s" => value.second.toString()
                case "ss" => ganttPadded(value.second, 2)
                case "S" => "S"
                case "SS" => "SS"
                case "SSS" => ganttPadded(value.nanosecond / 1000000, 3)
                case "A" =>
                    if (value.hour < 12) {
                        "AM"
                    } else {
                        "PM"
                    }
                case "a" =>
                    if (value.hour < 12) {
                        "am"
                    } else {
                        "pm"
                    }
                case "Q" => ((month - 1) / 3 + 1).toString()
                case "k" => (if (value.hour == 0) {
                    24
                } else {
                    value.hour
                }).toString()
                case "kk" => ganttPadded(if (value.hour == 0) {
                    24
                } else {
                    value.hour
                }, 2)
                case "GGGG" => isoWeekInfo(value)[0].toString()
                case "W" => isoWeekInfo(value)[1].toString()
                case "WW" => ganttPadded(isoWeekInfo(value)[1], 2)
                case "w" | "ww" | "wo" | "gggg" | "z" | "zzz" => throw IllegalArgumentException(
                    "Pinned Dayjs formatter method is unavailable for " + token)
                case "x" => millis.toString()
                case "X" => Int64(floor(Float64(millis) / 1000.0)).toString()
                case "Z" | "ZZ" => offsetText(value, token == "Z")
                case _ =>
                    if (token.size > 2 && token.startsWith("[") && token.endsWith("]")) {
                        token[1..token.size - 1]
                    } else {
                        token
                    }
            }
        };
        return text
    }
    func offsetText(value: DateTime, colon: Bool): String {
        let browserMinutes = -(value.zoneOffset.toMilliseconds() / 60000)
        // Fixed Dayjs utcOffset rounds the browser minute offset to15 minutes.
        let minutes = -Int64(floor(Float64(browserMinutes) / 15.0 + 0.5)) * 15;
        let magnitude = if (minutes < 0) {
            -minutes
        } else {
            minutes
        }
        return (if (minutes < 0) {
            "-"
        } else {
            "+"
        }) + ganttPadded(magnitude / 60, 2) + (if (colon) {
            ":"
        } else {
            ""
        }) + ganttPadded(magnitude % 60, 2)
    }
    func strict(text: String, pattern: String): ?Int64 {
        strictFormatError = None
        if (pattern.isEmpty()) {
            return None
        }
        var parserPart = false
        for (part in ganttFormatParts(pattern)) {
            if (part.startsWith("[") && part.endsWith("]")) {
                parserPart = true
                break
            }
            if (part == "Y" || part == "YY" || part == "YYYY" || part == "M" || part == "MM" || part == "MMM" || part ==
                "MMMM" || part == "D" || part == "DD" || part == "Do" || part == "H" || part == "HH" || part == "h" ||
                part == "hh" || part == "m" || part == "mm" || part == "s" || part == "ss" || part == "S" || part == "SS" ||
                part == "SSS" || part == "A" || part == "a" || part == "Q" || part == "w" || part == "ww" || part == "z" ||
                part == "zzz" || part == "Z" || part == "ZZ" || part == "x" || part == "X") {
                parserPart = true
                break
            }
        }
        if (!parserPart) {
            for (rune in pattern.runes()) {
                if (ganttLegacySpace(rune) || rune == r'-' || rune == r'_' || rune == r':' || rune == r'/' || rune ==
                    r'.' || rune == r',' || rune == r'(' || rune == r')') {
                    parserPart = true
                    break
                }
            }
        }
        if (!parserPart) {
            return None
        }
        if (pattern == "x" || pattern == "X") {
            if (let Some(number) <- ganttSignedNumeric(text)) {
                let limit = if (pattern == "X") {
                    8640000000000
                } else {
                    8640000000000000
                };
                if (number < -limit || number > limit) {
                    return None
                }
                let result = if (pattern == "X") {
                    number * 1000
                } else {
                    number
                };
                return if (format(result, pattern) == text) {
                    Some(result)
                } else {
                    None<Int64>
                }
            };
            return None
        }
        var brokenFormatter = false
        for (part in ganttFormatParts(pattern)) {
            if (part == "z" || part == "zzz" || part == "gggg") {
                brokenFormatter = true
            }
        }
        var year = now.year;
        var month = now.month.toInteger();
        var day = now.dayOfMonth
        var hour: Int64 = 0;
        var minute: Int64 = 0;
        var second: Int64 = 0;
        var ms: Int64 = 0
        var hasYear = false;
        var hasMonth = false;
        var hasDay = false;
        var hasHour = false;
        var clockShape = true;
        var meridiem = "";
        var offset: ?Int64 = None
        var position: Int64 = 0
        for (token in ganttFormatParts(pattern)) {
            if (token.startsWith("[") && token.endsWith("]")) {
                let literal = token[1..token.size - 1];
                if (token.size == 2) {
                    clockShape = false
                };
                if (!text[position..].startsWith(literal)) {
                    return None
                };
                position += literal.size
                continue
            }
            if (token == "d" || token == "dd" || token == "ddd" || token == "dddd") {
                var found = false
                for (index in 0..7) {
                    let expected = if (token == "d") {
                        index.toString()
                    } else if (token == "dd") {
                        ganttDayNames[index][0..2]
                    } else if (token == "ddd") {
                        ganttDayNames[index][0..3]
                    } else {
                        ganttDayNames[index]
                    };
                    if (text[position..].startsWith(expected)) {
                        position += expected.size
                        found = true
                        break
                    }
                }
                if (!found) {
                    return None
                };
                continue
            }
            if (token == "k" || token == "kk" || token == "W" || token == "WW" || token == "GGGG") {
                let first = position;
                let width: Int64 = if (token == "GGGG") {
                    9
                } else {
                    2
                }
                while (position < text.size && position - first < width && text[position] >= b'0' && text[position] <=
                        b'9') {
                    position++
                }
                if (first == position) {
                    return None
                };
                let number = ganttNumeric(text[first..position]).getOrThrow()
                let canonical = if (token == "kk" || token == "WW") {
                    ganttPadded(number, 2)
                } else {
                    number.toString()
                }
                if (canonical != text[first..position]) {
                    clockShape = false
                }
                if ((token == "k" || token == "kk") && number != (if (hour == 0) {
                    24
                } else {
                    hour
                })) {
                    clockShape = false
                }
                if ((token == "W" || token == "WW") && (number < 1 || number > 53)) {
                    clockShape = false
                }
                continue
            }
            if (brokenFormatter && (token == "z" || token == "zzz" || token == "gggg")) {
                position = min(text.size, position + token.size)
                continue
            }
            if (token == "MMM" || token == "MMMM") {
                var found = false
                for (i in 0..12) {
                    let name = if (token == "MMM") {
                        ganttMonthNames[i][0..3]
                    } else {
                        ganttMonthNames[i]
                    };
                    if (text[position..].startsWith(name)) {
                        month = i + 1
                        hasMonth = true
                        position += name.size
                        found = true
                        break
                    }
                }
                if (!found) {
                    return None
                };
                continue
            }
            if (token == "A" || token == "a") {
                if (position + 2 > text.size) {
                    return None
                };
                meridiem = text[position..position + 2]
                clockShape = clockShape && (if (token == "A") {
                    meridiem == "AM" || meridiem == "PM"
                } else {
                    meridiem == "am" || meridiem == "pm"
                })
                position += 2
                continue
            }
            if (token == "Z" || token == "ZZ") {
                if (position < text.size && text[position] == b'Z') {
                    offset = Some(0)
                    clockShape = false
                    position++;
                    continue
                }
                let length = if (token == "Z") {
                    6
                } else {
                    5
                };
                if (position + length > text.size) {
                    return None
                };
                let chunk = text[position..position + length]
                if (chunk[0] != b'+' && chunk[0] != b'-') {
                    return None
                }
                let a = ganttNumeric(chunk[1..3]);
                let minuteStart = if (token == "Z") {
                    4
                } else {
                    3
                };
                let b = ganttNumeric(chunk[minuteStart..]);
                if (a.isNone() || b.isNone()) {
                    return None
                };
                if (a.getOrThrow() > 23 || b.getOrThrow() > 59 || (chunk[0] == b'-' && a.getOrThrow() == 0 &&
                    b.getOrThrow() == 0)) {
                    clockShape = false
                }
                offset = Some((a.getOrThrow() * 60 + b.getOrThrow()) * (if (chunk[0] == b'-') {
                    -1
                } else {
                    1
                }))
                position += length
                continue
            }
            let numeric = token == "YYYY" || token == "YY" || token == "Y" || token == "M" || token == "MM" || token ==
                "D" || token == "DD" || token == "Do" || token == "H" || token == "HH" || token == "h" || token == "hh" ||
                token == "m" || token == "mm" || token == "s" || token == "ss" || token == "S" || token == "SS" ||
                token == "SSS" || token == "Q"
            if (numeric) {
                let maxWidth: Int64 = if (token == "YYYY") {
                    4
                } else if (token == "Y") {
                    9
                } else if (token == "S" || token == "SS" || token == "SSS") {
                    token.size
                } else if (token == "Q") {
                    1
                } else {
                    2
                }
                let start = position;
                while (position < text.size && position - start < maxWidth && text[position] >= b'0' &&
                        text[position] <= b'9') {
                    position++
                }
                if (position == start) {
                    return None
                };
                let value = ganttNumeric(text[start..position]).getOrThrow()
                match (token) {
                    case "YYYY" | "Y" =>
                        year = value
                        hasYear = true
                    case "YY" =>
                        year = value + (if (value > 68) {
                            1900
                        } else {
                            2000
                        })
                        hasYear = true
                    case "M" | "MM" =>
                        month = value
                        hasMonth = true
                    case "Q" =>
                        month = (value - 1) * 3 + 1
                        hasMonth = true
                    case "D" | "DD" | "Do" =>
                        day = value
                        hasDay = true
                    case "H" | "HH" | "h" | "hh" =>
                        hour = value
                        hasHour = true
                        if ((token == "h" || token == "hh") && (value < 1 || value > 12)) {
                            clockShape = false
                        }
                    case "m" | "mm" => minute = value
                    case "s" | "ss" => second = value
                    case "S" => ms = value * 100
                    case "SS" => ms = value * 10
                    case "SSS" => ms = value
                    case _ => ()
                }
                if (token == "Do") {
                    if (position + 2 > text.size) {
                        return None
                    };
                    position += 2
                }
                let canonical = match (token) {
                    case "YY" | "MM" | "DD" | "HH" | "hh" | "mm" | "ss" => ganttPadded(value, 2);
                    case "YYYY" => ganttPadded(value, 4);
                    case "SSS" => ganttPadded(value, 3);
                    case "Do" => ganttOrdinal(value);
                    case "S" | "SS" => token;
                    case _ => value.toString()
                }
                if (text[start..position] != canonical) {
                    clockShape = false
                }
            } else {
                if (brokenFormatter) {
                    position = min(text.size, position + token.size)
                    continue
                }
                if (!text[position..].startsWith(token)) {
                    return None
                };
                if (token == "w" || token == "ww" || token == "wo") {
                    clockShape = false
                };
                position += token.size
            }
        }
        if (brokenFormatter) {
            strictFormatError = Some("Pinned Dayjs formatter method is unavailable")
            return None
        }
        if (position != text.size || (hasYear && year >= 0 && year < 100)) {
            return None
        }
        if (hasYear && !hasMonth) {
            month = 1
        };
        if ((hasYear || hasMonth) && !hasDay) {
            day = 1
        }
        if (!hasHour && (meridiem == "PM" || meridiem == "pm")) {
            return None
        }
        if (meridiem == "PM" || meridiem == "pm") {
            if (hour < 12) {
                hour += 12
            }
        } else if (meridiem == "AM" || meridiem == "am") {
            if (hour == 12) {
                hour = 0
            }
        }
        // A complete canonical field shape may become valid with a different
        // missing civil year/month. This tracks that branch condition even when
        // this request is non-leap or its current month has fewer days.
        let possibleMonth = if (hasMonth) {
            month
        } else {
            1
        };
        let possibleDay = if (hasDay) {
            day
        } else {
            1
        }
        let possibleDays = match (possibleMonth) {
            case 2 => 29;
            case 4 | 6 | 9 | 11 => 30;
            case _ => 31
        }
        if (!hasYear && clockShape && possibleMonth >= 1 && possibleMonth <= 12 && possibleDay >= 1 && possibleDay <=
            possibleDays && hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59 && second >= 0 && second <= 59) {
            usesRequestClock = true
            usesRequestTimeZone = true
        }
        // Noncanonical lexical shapes cannot pass the strict round trip.
        // Reject them before any unnecessary local-date conversion (e.g. []).
        if (!clockShape) {
            return None
        }
        try {
            if (offset.isNone()) {
                usesRequestTimeZone = true
            }
            let tz = if (let Some(minutes) <- offset) {
                TimeZone("gantt-offset", Duration.minute * minutes)
            } else {
                zone
            }
            let result = millis(
                DateTime.of(year: year, month: month, dayOfMonth: day, hour: hour, minute: minute, second: second,
                    nanosecond: ms * 1000000, timeZone: tz))
            if (format(result, pattern) == text) {
                usesRequestClock = usesRequestClock || !hasYear
                usesRequestTimeZone = true
                return Some(result)
            }
            return None
        } catch (_: Exception) {
            return None
        }
    }
    func guardedFallback(millis: Int64): ?Int64 {
        if (!ganttTimeValid(millis)) {
            return None
        };
        let year = date(millis).year
        if (year >= -10000 && year <= 10000) {
            usesRequestTimeZone = true
            return Some(millis)
        }
        return None
    }
    // Standard ISO fallback is separate from strict Dayjs token round-tripping.
    // Field validation occurs in UTC, then the SDK resolves local gap/fold using
    // the verified DateTime.of compatible normalization. No strict rule is relaxed.
    func isoFallback(text: String): ?Int64 {
        var yearEnd: Int64 = 4;
        var negativeYear = false;
        var signedYear = false
        if (text.startsWith("+") || text.startsWith("-")) {
            yearEnd = 7
            negativeYear = text.startsWith("-")
            signedYear = true
        }
        if (text.size < yearEnd) {
            return None
        }
        let yearStart = if (signedYear) {
            1
        } else {
            0
        };
        let absoluteYear = ganttNumeric(text[yearStart..yearEnd])
        if (absoluteYear.isNone() || (negativeYear && absoluteYear.getOrThrow() == 0)) {
            return None
        }
        let year = absoluteYear.getOrThrow() * (if (negativeYear) {
            -1
        } else {
            1
        })
        var month: Int64 = 1;
        var day: Int64 = 1;
        var position = yearEnd
        if (position < text.size) {
            if (text[position] != b'-' || position + 3 > text.size) {
                return None
            };
            let number = ganttNumeric(text[position + 1..position + 3]);
            if (number.isNone()) {
                return None
            };
            month = number.getOrThrow()
            position += 3
            if (position < text.size) {
                if (text[position] != b'-' || position + 3 > text.size) {
                    return None
                };
                let number = ganttNumeric(text[position + 1..position + 3]);
                if (number.isNone()) {
                    return None
                };
                day = number.getOrThrow()
                position += 3
            }
        }
        if (month < 1 || month > 12 || day < 1 || day > 31) {
            return None
        }
        if (position == text.size) {
            try {
                return guardedFallback(millis(DateTime.ofUTC(year: year, month: month, dayOfMonth: 1).addDays(day - 1)))
            } catch (_: Exception) {
                return None
            }
        }
        if (!(text[position] == b'T' || text[position] == b't' || text[position] == b' ') || position + 6 > text.size ||
            text[position + 3] != b':') {
            return None
        }
        let h = ganttNumeric(text[position + 1..position + 3]);
        let mi = ganttNumeric(text[position + 4..position + 6]);
        if (h.isNone() || mi.isNone()) {
            return None
        };
        position += 6
        var second: Int64 = 0;
        var ms: Int64 = 0
        if (position < text.size && text[position] == b':') {
            if (position + 3 > text.size) {
                return None
            };
            let value = ganttNumeric(text[position + 1..position + 3]);
            if (value.isNone()) {
                return None
            };
            second = value.getOrThrow()
            position += 3
            if (position < text.size && text[position] == b'.') {
                position++;
                let first = position;
                while (position < text.size && text[position] >= b'0' && text[position] <= b'9') {
                    position++
                }
                if (position == first) {
                    return None
                };
                let digits = text[first..min(position, first + 3)];
                ms = ganttNumeric(digits).getOrThrow() * (if (digits.size == 1) {
                    100
                } else if (digits.size == 2) {
                    10
                } else {
                    1
                })
            }
        }
        if (mi.getOrThrow() > 59 || second > 59 || h.getOrThrow() > 24) {
            return None
        }
        if (h.getOrThrow() == 24 && (mi.getOrThrow() != 0 || second != 0 || ms != 0)) {
            return None
        }
        try {
            let civil = DateTime
                .ofUTC(year: year, month: month, dayOfMonth: 1, hour: h.getOrThrow() % 24, minute: mi.getOrThrow(),
                    second: second, nanosecond: ms * 1000000)
                .addDays(day - 1 + (if (h.getOrThrow() == 24) {
                    1
                } else {
                    0
                }))
            var result: Int64 = 0
            if (position == text.size) {
                usesRequestTimeZone = true
                result = millis(
                    DateTime.of(year: civil.year, month: civil.month, dayOfMonth: civil.dayOfMonth, hour: civil.hour,
                        minute: civil.minute, second: civil.second, nanosecond: civil.nanosecond, timeZone: zone))
            } else {
                let suffix = text[position..]
                if (suffix == "Z" || suffix == "z") {
                    result = millis(civil)
                } else {
                    if (!(suffix.size == 5 || suffix.size == 6) || !(suffix[0] == b'+' || suffix[0] == b'-')) {
                        return None
                    }
                    if (suffix.size == 6 && suffix[3] != b':') {
                        return None
                    }
                    let hours = ganttNumeric(suffix[1..3]);
                    let minuteStart = if (suffix.size == 6) {
                        4
                    } else {
                        3
                    };
                    let minutes = ganttNumeric(suffix[minuteStart..])
                    if (hours.isNone() || minutes.isNone() || hours.getOrThrow() > 23 || minutes.getOrThrow() > 59) {
                        return None
                    }
                    let offset = (hours.getOrThrow() * 60 + minutes.getOrThrow()) * 60000 * (if (suffix[0] == b'-') {
                        -1
                    } else {
                        1
                    });
                    result = millis(civil) - offset
                }
            }
            return guardedFallback(result)
        } catch (_: Exception) {
            return None
        }
    }
    func legacyLocalDate(year: Int64, month: Int64, day: Int64): ?Int64 {
        if (month < 1 || month > 12 || day < 1 || day > 31) {
            return None
        }
        let expandedYear = if (year >= 0 && year <= 49) {
            year + 2000
        } else if (year >= 50 && year <= 99) {
            year + 1900
        } else {
            year
        }
        try {
            let civil = DateTime.ofUTC(year: expandedYear, month: month, dayOfMonth: 1).addDays(day - 1)
            usesRequestTimeZone = true
            return guardedFallback(
                millis(DateTime.of(year: civil.year, month: civil.month, dayOfMonth: civil.dayOfMonth, timeZone: zone)))
        } catch (_: Exception) {
            return None
        }
    }
    // Pinned host Date fallback's common numeric and English-month calendar forms.
    // Short dates use its fixed2001 default, independent of the request clock.
    func legacyFallback(input: String): ?Int64 {
        var text = input
        if (text.startsWith("-000000-")) {
            text = text[8..]
        } else if (text.startsWith("+") || text.startsWith("-")) {
            return None
        }
        let words = ganttLegacyWords(text);
        if (words.isEmpty()) {
            return None
        }
        var first: Int64 = 0
        let leading = words[0].toAsciiLower()
        for (name in ganttDayNames) {
            if (leading.size >= 3 && leading[0..3] == name[0..3].toAsciiLower()) {
                first = 1
                break
            }
        }
        var namedMonth: ?Int64 = None;
        let numbers = ArrayList<Int64>()
        for (i in first..words.size) {
            let word = words[i].toAsciiLower();
            var month: ?Int64 = None
            for (index in 0..12) {
                if (word.size >= 3 && word[0..3] == ganttMonthNames[index][0..3].toAsciiLower()) {
                    month = Some(index + 1)
                    break
                }
            }
            if (month.isSome()) {
                if (namedMonth.isSome()) {
                    return None
                };
                namedMonth = month
            } else if (let Some(number) <- ganttNumeric(word)) {
                numbers.add(number)
            } else {
                return None
            }
        }
        if (let Some(month) <- namedMonth) {
            if (numbers.size == 1) {
                return if (numbers[0] >= 1 && numbers[0] <= 31) {
                    legacyLocalDate(2001, month, numbers[0])
                } else {
                    legacyLocalDate(numbers[0], month, 1)
                }
            }
            if (numbers.size == 2) {
                return if (numbers[0] >= 1 && numbers[0] <= 31) {
                    legacyLocalDate(numbers[1], month, numbers[0])
                } else {
                    legacyLocalDate(numbers[0], month, numbers[1])
                }
            }
            return None
        }
        if (numbers.size == 1) {
            let value = numbers[0]
            if (value == 0) {
                return legacyLocalDate(2000, 1, 1)
            }
            if (value <= 12) {
                return legacyLocalDate(2001, value, 1)
            }
            if (value < 32) {
                return None
            }
            return legacyLocalDate(value, 1, 1)
        }
        if (numbers.size == 2) {
            if (numbers[0] == 0 || numbers[0] >= 32) {
                return legacyLocalDate(numbers[0], numbers[1], 1)
            }
            return legacyLocalDate(2001, numbers[0], numbers[1])
        }
        if (numbers.size == 3) {
            if (numbers[0] == 0 || numbers[0] >= 32) {
                return legacyLocalDate(numbers[0], numbers[1], numbers[2])
            }
            return legacyLocalDate(numbers[2], numbers[0], numbers[1])
        }
        return None
    }
    func startDate(text: String, pattern: String): ?Int64 {
        lastStartInvalidDate = false
        if ((pattern == "x" || pattern == "X") && ganttAllDigits(text)) {
            if (let Some(number) <- ganttNumeric(text)) {
                if (ganttTimeValid(number)) {
                    return Some(number)
                }
            }
            // The actual unsigned timestamp early return materializes an InvalidDate;
            // it does not take the throwing strict/Date fallback path.
            lastStartInvalidDate = true
            return None
        }
        if (let Some(value) <- strict(text, pattern)) {
            return Some(value)
        }
        if (strictFormatError.isSome()) {
            return None
        }
        if (let Some(value) <- isoFallback(text)) {
            return Some(value)
        }
        return legacyFallback(text)
    }
    func addDays(start: Int64, days: Int64): Int64 {
        usesRequestTimeZone = true
        let local = date(start)
        // Move civil date in UTC to avoid treating a calendar day as24 elapsed hours.
        let civil = DateTime.ofUTC(year: local.year, month: local.month, dayOfMonth: local.dayOfMonth).addDays(days)
        return millis(
            DateTime.of(year: civil.year, month: civil.month, dayOfMonth: civil.dayOfMonth, hour: local.hour,
                minute: local.minute, second: local.second, nanosecond: local.nanosecond, timeZone: zone))
    }
    func duration(start: Int64, text: String): ?Int64 {
        if (text.isEmpty()) {
            return None
        };
        let unit = if (text.endsWith("ms")) {
            "ms"
        } else {
            text[text.size - 1..]
        }
        if (!(unit == "ms" || unit == "s" || unit == "m" || unit == "h" || unit == "d" || unit == "w" || unit == "M" ||
            unit == "y")) {
            return None
        }
        let raw = text[0..text.size - unit.size];
        var point = false;
        var digits: Int64 = 0
        for (byte in raw.toArray()) {
            if (byte == b'.' && !point && digits > 0) {
                point = true
                digits = 0
            } else if (byte >= b'0' && byte <= b'9') {
                digits++
            } else {
                return None
            }
        }
        if (digits == 0) {
            return None
        }
        try {
            let value = Float64.parse(raw);
            if (value.isInf() || value.isNaN() || value > 8640000000000000.0) {
                return Some(start)
            }
            if (unit == "d" || unit == "w") {
                usesRequestTimeZone = true
                let result = addDays(start, Int64(floor(value * (if (unit == "w") {
                    7.0
                } else {
                    1.0
                }) + 0.5)));
                return Some(if (ganttTimeValid(result)) {
                    result
                } else {
                    start
                })
            }
            if (unit == "M" || unit == "y") {
                usesRequestTimeZone = true
                let local = date(start);
                let result = if (unit == "M") {
                    local.addMonths(Int64(value))
                } else {
                    local.addYears(Int64(value))
                };
                let end = millis(result);
                return Some(if (ganttTimeValid(end)) {
                    end
                } else {
                    start
                })
            }
            let multiplier = match (unit) {
                case "ms" => 1.0;
                case "s" => 1000.0;
                case "m" => 60000.0;
                case _ => 3600000.0
            }
            let end = Float64(start) + value * multiplier;
            return Some(if (end >= -8640000000000000.0 && end <= 8640000000000000.0) {
                Int64(end)
            } else {
                start
            })
        } catch (_: Exception) {
            return Some(start)
        }
    }
}
