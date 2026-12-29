import AppKit

enum AntigravityFiles {
    static var rootDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/antigravity", isDirectory: true)
    }

    static var scratchDir: URL {
        rootDir.appendingPathComponent("scratch", isDirectory: true)
    }

    static var brainDir: URL {
        rootDir.appendingPathComponent("brain", isDirectory: true)
    }

    static func openFolderInFinder(_ url: URL) {
        let fm = FileManager.default
        if fm.fileExists(atPath: url.path) {
            NSWorkspace.shared.open(url)
        } else if fm.fileExists(atPath: rootDir.path) {
            NSWorkspace.shared.open(rootDir)
        }
    }

    static func revealInFinder(_ url: URL) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else {
            openFolderInFinder(rootDir)
            return
        }
        if isDir.boolValue {
            NSWorkspace.shared.open(url)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    private static func modDate(of url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    static func recentScratchItems(limit: Int = 8) -> [URL] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: scratchDir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        return entries
            .sorted { modDate(of: $0) > modDate(of: $1) }
            .prefix(limit)
            .map { $0 }
    }

    static func latestBrainSessionDir() -> URL? {
        let fm = FileManager.default
        guard let sessions = try? fm.contentsOfDirectory(
            at: brainDir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }
        return sessions
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .sorted { modDate(of: $0) > modDate(of: $1) }
            .first
    }

    static func recentBrainFiles(limit: Int = 6) -> [URL] {
        let fm = FileManager.default
        guard let sessions = try? fm.contentsOfDirectory(
            at: brainDir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        let recentSessions = sessions
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .sorted { modDate(of: $0) > modDate(of: $1) }
            .prefix(8)

        var candidates: [URL] = []
        for session in recentSessions {
            let scanDirs = [session, session.appendingPathComponent("scratch", isDirectory: true)]
            for dir in scanDirs {
                guard let items = try? fm.contentsOfDirectory(
                    at: dir,
                    includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
                    options: [.skipsHiddenFiles]
                ) else { continue }
                for item in items {
                    let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                    if isDir { continue }
                    let name = item.lastPathComponent
                    if name.hasSuffix(".metadata.json") || name.contains(".resolved") { continue }
                    candidates.append(item)
                }
            }
        }
        return candidates
            .sorted { modDate(of: $0) > modDate(of: $1) }
            .prefix(limit)
            .map { $0 }
    }

    static func buildSubmenu(target: AnyObject, openAction: Selector, revealAction: Selector) -> NSMenu {
        let sub = NSMenu(title: "Antigravity 生成文件")

        func addAction(_ title: String, action: Selector, url: URL) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = target
            item.representedObject = url
            sub.addItem(item)
        }

        addAction("打开项目总目录（scratch）", action: openAction, url: scratchDir)
        addAction("打开会话产物总目录（brain）", action: openAction, url: brainDir)
        if let latest = latestBrainSessionDir() {
            addAction("打开最近一次会话产物目录", action: openAction, url: latest)
        }

        let projects = recentScratchItems()
        if !projects.isEmpty {
            sub.addItem(.separator())
            let header = NSMenuItem(title: "最近生成项目（点击打开）", action: nil, keyEquivalent: "")
            header.isEnabled = false
            sub.addItem(header)
            for url in projects {
                addAction("  📁 \(url.lastPathComponent)", action: revealAction, url: url)
            }
        }

        let artifacts = recentBrainFiles()
        if !artifacts.isEmpty {
            sub.addItem(.separator())
            let header = NSMenuItem(title: "最近生成产物（点击定位）", action: nil, keyEquivalent: "")
            header.isEnabled = false
            sub.addItem(header)
            for url in artifacts {
                addAction("  📄 \(url.lastPathComponent)", action: revealAction, url: url)
            }
        }

        return sub
    }
}
