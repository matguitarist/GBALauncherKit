import Foundation
import LogKit
import ProcessKit

/// Why the game stopped, and what a bug report holds (S-007): the session log, gbarecomp's
/// `diagnostics/` and coverage report, and any crash report. Never the ROM or the generated code.
public enum GameReport {
    /// The crash files in the game folder now. Compared before and after a run.
    public static func crashFiles(in game: URL) -> Set<String> {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: game.path)) ?? []
        return Set(names.filter(isCrashFile))
    }

    static func isCrashFile(_ name: String) -> Bool {
        (name.hasPrefix("crash_report_") && name.hasSuffix(".json")) || (name.hasPrefix("crash_minidump_") && name.hasSuffix(".dmp"))
    }

    /// An exit code other than 0, or a crash file the run left, is a failure. Stop is never one:
    /// the player asked for it, whatever code the game quit with.
    public static func isFailure(status: Int32, stoppedByUser: Bool, crashFilesBefore: Set<String>, after: Set<String>) -> Bool {
        if stoppedByUser { return false }
        return status != 0 || !after.subtracting(crashFilesBefore).isEmpty
    }

    /// What goes in the report for one run: the launcher's capture of the session log, the replay files of
    /// gbarecomp writes for the run, the coverage report and crash files.
    public static func files(game: URL, sessionLog: URL?, pid: Int32) -> [URL] {
        let fm = FileManager.default
        var files: [URL] = []
        if let sessionLog, fm.fileExists(atPath: sessionLog.path) { files.append(sessionLog) }
        let diagnostics = game.appending(path: "diagnostics", directoryHint: .isDirectory)
        for name in ((try? fm.contentsOfDirectory(atPath: diagnostics.path)) ?? []).sorted() where !name.hasPrefix(".") {
            files.append(diagnostics.appending(path: name))
        }
        for name in ((try? fm.contentsOfDirectory(atPath: game.path)) ?? []).sorted()
        where name.hasPrefix("recomp_coverage_") || isCrashFile(name) {
            files.append(game.appending(path: name))
        }
        return files.filter { !isROM($0) }
    }

    /// A ROM never goes in a report, whatever it's called.
    static func isROM(_ url: URL) -> Bool {
        ["gba", "agb", "bin", "zip", "7z", "cpp", "h"].contains(url.pathExtension.lowercased())
    }

    public enum Failure: Error, Equatable, Sendable {
        case nothingToReport
        case zipFailed
    }

    /// Zips `files` with `about` as about.txt into `folder`, named "<port> report <date>.zip", off the caller's
    /// actor: zip runs while the app's window stays live.
    /// (Named apart from `makeZip` so callers of that one in async code keep compiling.)
    @concurrent
    public static func zipReport(files: [URL], about: String, in folder: URL, port: String, date: Date = .now) async throws(Failure) -> URL {
        let (zip, staging, arguments) = try prepareZip(files: files, about: about, in: folder, port: port, date: date)
        defer { try? FileManager.default.removeItem(at: staging) }
        let output: Shell.Output
        do {
            output = try await Shell.run("/usr/bin/zip", arguments, options: Shell.Options(stdout: .discard, stderr: .discard))
        } catch { throw .zipFailed }
        return try finishZip(zip, output: output)
    }

    /// `zipReport` waiting on the calling thread. On the main actor it holds the app while zip runs: prefer
    /// `zipReport`.
    public static func makeZip(files: [URL], about: String, in folder: URL, port: String, date: Date = .now) throws(Failure) -> URL {
        let (zip, staging, arguments) = try prepareZip(files: files, about: about, in: folder, port: port, date: date)
        defer { try? FileManager.default.removeItem(at: staging) }
        let output: Shell.Output
        do {
            output = try Shell.runSync("/usr/bin/zip", arguments, options: Shell.Options(stdout: .discard, stderr: .discard))
        } catch { throw .zipFailed }
        return try finishZip(zip, output: output)
    }

    /// The zip's name, a staging folder holding about.txt, and zip's arguments.
    static func prepareZip(files: [URL], about: String, in folder: URL, port: String, date: Date) throws(Failure) -> (URL, URL, [String]) {
        let fm = FileManager.default
        guard !files.isEmpty else { throw .nothingToReport }
        let stamp = date.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacingOccurrences(of: ":", with: "-")
        var zip = folder.appending(path: "\(port) report \(stamp).zip")
        var n = 2
        while fm.fileExists(atPath: zip.path) {
            zip = folder.appending(path: "\(port) report \(stamp) \(n).zip")
            n += 1
        }
        let staging = fm.temporaryDirectory.appending(path: "\(port)-report-\(UUID())", directoryHint: .isDirectory)
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            try Data(about.utf8).write(to: staging.appending(path: "about.txt"))
        } catch {
            try? fm.removeItem(at: staging)
            throw .zipFailed
        }
        // -j: the files side by side, without the player's folder names. -q quiet.
        return (zip, staging, ["-q", "-j", zip.path, staging.appending(path: "about.txt").path] + files.map(\.path))
    }

    static func finishZip(_ zip: URL, output: Shell.Output) throws(Failure) -> URL {
        guard output.succeeded else {
            try? FileManager.default.removeItem(at: zip)
            throw .zipFailed
        }
        return zip
    }

    /// Reads the game's own output: "[gbarecomp:runtime] present-in-place ON", "host_window: open display=0",
    /// or a plain line. Every line is an entry.
    /// Lines without a time take the last one seen, so the columns line up.
    public static let parser = GameLogParser()

    public static func parseLine(_ line: Substring) -> ParsedLine? {
        let text = line.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        var source = ""
        var time: String?
        var message = Substring(text)
        if text.first == "[", let close = text.firstIndex(of: "]") {
            let tag = text[text.index(after: text.startIndex)..<close]
            let parts = tag.split(separator: " ", maxSplits: 1)
            source = String(parts.first ?? "")
            if parts.count == 2, parts[1].hasPrefix("+"), parts[1].hasSuffix("s"), let seconds = Double(parts[1].dropFirst().dropLast()),
               seconds.isFinite, seconds >= 0, seconds < 1e9 {
                time = elapsed(seconds)
            } else if parts.count == 2 {
                source = String(tag)
            }
            message = text[text.index(after: close)...].drop { $0 == " " }
        }
        return ParsedLine(time: time, level: level(of: message), source: source, message: String(message))
    }

    /// "+812.410s" → "00:13:32": one width for every line. `seconds` is finite, 0 or more and under 1e9
    /// (`parseLine` leaves out any other): `Int(_:)` traps on the rest.
    static func elapsed(_ seconds: Double) -> String {
        let whole = Int(seconds)
        return String(format: "%02d:%02d:%02d", whole / 3600, whole / 60 % 60, whole % 60)
    }

    static func level(of message: Substring) -> LogLevel {
        let lower = message.lowercased()
        if ["error", "failed", "fatal", "crash", "unreadable", "cannot ", "can't "].contains(where: lower.contains) { return .error }
        if ["warning", "warn:"].contains(where: lower.contains) { return .warning }
        return .info
    }
}

/// The game's log as entries, every one with a time: lines the game wrote without one take the
/// last time seen (00:00:00 before the first).
public struct GameLogParser: LogParser {
    public func parse(_ text: String) -> LogDocument {
        var entries: [LogEntry] = []
        var last = GameReport.elapsed(0)
        LogLines.forEach(in: text) { line in
            guard let parsed = GameReport.parseLine(line) else { return }
            let time = parsed.time ?? last
            last = time
            entries.append(LogEntry(id: entries.count, time: time, level: parsed.level, source: parsed.source, message: parsed.message))
        }
        return LogDocument(entries: entries)
    }
}
