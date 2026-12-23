import Foundation

public func hexString(_ bytes: [UInt8]) -> String {
    bytes.map { String(format: "%02x", $0) }.joined()
}

public func logEvent(_ event: String, _ fields: [String: Any] = [:]) {
    var line = fields
    line["event"] = event
    line["ts"] = Date().timeIntervalSince1970
    guard let data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
    FileHandle.standardError.write(data + Data("\n".utf8))
}

public func emitJSON(_ fields: [String: Any]) {
    let data = try! JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys])
    print(String(data: data, encoding: .utf8)!)
}

// launchd holds the log open for appending, so it is emptied in place, not moved.
public func rotateLog(limit: Int = 5_000_000) {
    var info = stat()
    guard fstat(STDERR_FILENO, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size > limit else { return }
    var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
    guard fcntl(STDERR_FILENO, F_GETPATH, &path) == 0 else { return }
    let log = String(cString: path)
    try? FileManager.default.removeItem(atPath: log + ".1")
    guard (try? FileManager.default.copyItem(atPath: log, toPath: log + ".1")) != nil else { return }
    ftruncate(STDERR_FILENO, 0)
}
