import DownloadKit
import Foundation
@_exported import LauncherKit

extension BuildRecipe {
    /// Upstream GitHub repository for the title source (`path.isEmpty`), when hosted on github.com.
    public var upstream: UpstreamRepo? {
        guard let url = titleSource?.repository,
              url.host?.lowercased().hasSuffix("github.com") == true else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        guard parts.count >= 2 else { return nil }
        let repo = parts[1].hasSuffix(".git") ? String(parts[1].dropLast(4)) : parts[1]
        return UpstreamRepo(owner: parts[0], repo: repo)
    }

    /// Pinned commit SHA of the title repository in this tested recipe.
    public var pinnedCommit: String {
        titleSource?.commit ?? ""
    }

    /// VersionChanges representation of this tested recipe for `LauncherKitUI.WhatsNewSheet`.
    public var recipeChanges: VersionChanges {
        let page = upstream?.commitURL(pinnedCommit) ?? titleSource?.repository
        return VersionChanges(tag: version, notes: notes.isEmpty ? nil : notes, page: page)
    }

    /// Returns a copy of this recipe pointing the title repository at `commit` (for optional test builds).
    public func withTitleCommit(_ commit: String) -> BuildRecipe {
        var copy = self
        copy.version = "upstream-\(commit.prefix(7))"
        copy.sources = sources.map { source in
            guard source.path.isEmpty else { return source }
            var updated = source
            updated.commit = commit
            return updated
        }
        return copy
    }
}

/// Cached result of checking a GBA title's upstream recomp repository for commits newer than its tested recipe.
public struct UpstreamCheckState: Codable, Equatable, Sendable {
    public var head: UpstreamRepo.BranchHead
    public var changes: VersionChanges?
    public var checkedAt: Date

    public init(head: UpstreamRepo.BranchHead, changes: VersionChanges?, checkedAt: Date = .now) {
        self.head = head
        self.changes = changes
        self.checkedAt = checkedAt
    }

    /// True when upstream `main` has moved past both `pinnedCommit` and the profile's built version.
    public func hasUpdate(for installedVersion: String, pinnedCommit: String) -> Bool {
        guard !head.sha.isEmpty, head.sha != pinnedCommit else { return false }
        return installedVersion != "upstream-\(head.shortSHA)"
    }
}

/// Checks a GBA title's upstream GitHub repository for commits newer than its pinned recipe commit.
public enum UpstreamCheck {
    public static func fetch(
        for recipe: BuildRecipe,
        cache: inout [String: [ChangeEntry]],
        options: DownloadOptions = DownloadOptions(),
        now: Date = .now
    ) async throws -> UpstreamCheckState? {
        guard let upstream = recipe.upstream else { return nil }
        let head = try await upstream.latestCommit(options: options)
        let changes = await UpstreamChangelog.commitChanges(
            repo: upstream,
            installedCommit: recipe.pinnedCommit,
            latestCommit: head.sha,
            latestDate: head.date,
            isPrerelease: true,
            cache: &cache
        )
        return UpstreamCheckState(head: head, changes: changes, checkedAt: now)
    }
}
