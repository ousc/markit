package markit_kit.workspace

import std.fs.Path
import std.env.getWorkingDirectory
import std.collection.ArrayList

public class WorkspacePaths {
    public static func filePath(uri: String): String {
        var value = uri
        if (value.startsWith("file://")) {
            value = value[7..]
            if (value.startsWith("/") && value.size > 2 && value[2] == b':') { value = value[1..] }
            else if (!value.startsWith("/")) { value = "//" + value }
            let bytes = ArrayList<Byte>(); var at: Int64 = 0
            while (at < value.size) {
                if (value[at] == b'%' && at + 2 < value.size) {
                    let a = hex(value[at + 1]); let b = hex(value[at + 2])
                    if (a < 0 || b < 0) { throw IllegalArgumentException("Invalid file URI escape") }
                    bytes.add(UInt8(a * 16 + b)); at += 3
                } else { bytes.add(value[at]); at += 1 }
            }
            value = String.fromUtf8(bytes.toArray())
        }
        let path = Path(value)
        return (if (path.isAbsolute()) { path } else { getWorkingDirectory().join(path) }).normalize().toString().replace("\\", "/")
    }
    public static func key(uri: String): String {
        let path = filePath(uri)
        return if (path.size > 1 && path[1] == b':') { path.toAsciiLower() } else { path }
    }
    public static func inside(root: String, file: String): Bool {
        let a = key(root); let b = key(file)
        return a == b || b.startsWith(if (a.endsWith("/")) { a } else { a + "/" })
    }
    private static func hex(byte: Byte): Int64 {
        if (byte >= b'0' && byte <= b'9') { return Int64(byte - b'0') }
        if (byte >= b'a' && byte <= b'f') { return Int64(byte - b'a') + 10 }
        if (byte >= b'A' && byte <= b'F') { return Int64(byte - b'A') + 10 }; return -1
    }
}
