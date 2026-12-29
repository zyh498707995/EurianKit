import AppKit
import Darwin

enum GameLatencyGuard {
    private static let pidFile = "/tmp/awdl_guard.pid"

    static func isEnabled() -> Bool {
        guard let raw = try? String(contentsOfFile: pidFile, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
              let pid = Int32(raw), pid > 0 else {
            return false
        }
        if kill(pid, 0) == 0 || errno == EPERM {
            return true
        }
        return false
    }

    static func toggle(completion: @escaping (Bool, String?) -> Void) {
        let turnOff = isEnabled()
        DispatchQueue.global(qos: .userInitiated).async {
            let shellCommand: String
            if turnOff {
                shellCommand = "if [ -f /tmp/awdl_guard.pid ]; then kill $(cat /tmp/awdl_guard.pid) 2>/dev/null; rm -f /tmp/awdl_guard.pid; fi; /sbin/ifconfig awdl0 up 2>/dev/null"
            } else {
                shellCommand = "/sbin/ifconfig awdl0 down 2>/dev/null; /bin/sh -c 'echo $$ > /tmp/awdl_guard.pid; while true; do /sbin/ifconfig awdl0 down 2>/dev/null; sleep 2; done' </dev/null >/dev/null 2>&1 &"
            }

            let escaped = shellCommand
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
            let source = "do shell script \"\(escaped)\" with administrator privileges"

            var errorInfo: NSDictionary?
            let script = NSAppleScript(source: source)
            _ = script?.executeAndReturnError(&errorInfo)

            if let errorInfo = errorInfo {
                let code = errorInfo[NSAppleScript.errorNumber] as? Int ?? 0
                if code == -128 {
                    DispatchQueue.main.async { completion(isEnabled(), nil) }
                    return
                }
                let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "操作失败"
                DispatchQueue.main.async { completion(isEnabled(), message) }
                return
            }

            // Brief pause so the background shell writes /tmp/awdl_guard.pid before UI refresh.
            if !turnOff { usleep(150_000) }
            let enabledNow = isEnabled()
            DispatchQueue.main.async { completion(enabledNow, nil) }
        }
    }
}
