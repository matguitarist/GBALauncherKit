import Foundation

extension BuildRecipe.Source {
    /// The pinned commit on its project's site, for an About window.
    public var commitURL: URL { repository.appending(path: "commit").appending(path: commit) }
    public var shortCommit: String { String(commit.prefix(7)) }
}

