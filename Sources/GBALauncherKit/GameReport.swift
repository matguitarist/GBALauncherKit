import Foundation
import LauncherKit
import LogKit

/// Why the game stopped, and what a bug report holds (S-007): the session log, gbarecomp's
/// `diagnostics/` and coverage report, and any crash report. Never the ROM or the generated code.
/// GBA's names for LauncherKit's `ProblemReport` and `GameLog`, kept so launchers build unchanged.
public enum GameReport {
    /// The report rules: the recomp runtimes' crash files, and ROMs, archives and generated code left out.
    static let report = ProblemReport()

    /// The crash files in the game folder now. Compared before and after a run.
    public static func crashFiles(in game: URL) -> Set<String> {
        report.crashFiles(in: game)
    }

    static func isCrashFile(_ name: String) -> Bool {
        report.isCrashFile(name)
    }

    /// An exit code other than 0, or a crash file the run left, is a failure. Stop is never one:
    /// the player asked for it, whatever code the game quit with.
    public static func isFailure(status: Int32, stoppedByUser: Bool, crashFilesBefore: Set<String>, after: Set<String>) -> Bool {
        ProblemReport.isFailure(status: status, stoppedByUser: stoppedByUser, crashFilesBefore: crashFilesBefore, after: after)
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
        return files.filter(report.mayInclude)
    }

    /// A ROM never goes in a report, whatever it's called.
    static func isROM(_ url: URL) -> Bool {
        !report.mayInclude(url)
    }

    public typealias Failure = ProblemReport.Failure

    /// Zips `files` with `about` as about.txt into `folder`, named "<port> report <date>.zip", off the caller's
    /// actor: zip runs while the app's window stays live. A ROM among `files` is left out.
    /// (Named apart from `makeZip` so callers of that one in async code keep compiling.)
    public static func zipReport(files: [URL], about: String, in folder: URL, port: String, date: Date = .now) async throws(Failure) -> URL {
        let task: Task<Result<URL, Failure>, Never> = Task.detached(priority: .userInitiated) {
            do {
                return .success(try await report.makeZip(files: files, about: about, in: folder, game: port, date: date))
            } catch let failure as Failure {
                return .failure(failure)
            } catch {
                return .failure(.zipFailed)
            }
        }
        return try await task.value.get()
    }

    /// `zipReport` waiting on the calling thread. On the main actor it holds the app while zip runs: prefer
    /// `zipReport`.
    public static func makeZip(files: [URL], about: String, in folder: URL, port: String, date: Date = .now) throws(Failure) -> URL {
        try report.makeZipSync(files: files, about: about, in: folder, game: port, date: date)
    }

    /// Reads the game's own output: "[gbarecomp:runtime] present-in-place ON", "host_window: open display=0",
    /// or a plain line. Every line is an entry. Lines without a time take the last one seen, so the columns line up.
    public static let parser = GameLogParser()

    /// LauncherKit's `GameLog.parseLine`: a time that isn't finite or in range is left out.
    public static func parseLine(_ line: Substring) -> ParsedLine? {
        GameLog.parseLine(line)
    }

    static func elapsed(_ seconds: Double) -> String {
        GameLog.elapsed(seconds)
    }

    static func level(of message: Substring) -> LogLevel {
        GameLog.level(of: message)
    }
}

/// The game's log as entries, every one with a time: LauncherKit's `GameLog.Parser`.
public typealias GameLogParser = GameLog.Parser
