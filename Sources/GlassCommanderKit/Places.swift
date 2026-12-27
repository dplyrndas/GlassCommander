import CoreServices
import Foundation

public struct Place: Identifiable {
    public let name: String
    public let url: URL
    public var id: String { url.path }
}

/// Side panel folders: Finder's own sidebar favourites (the user's shortcuts included),
/// then any common folder or mounted volume not already listed.
public enum Places {
    public static func load() -> [Place] {
        var result: [Place] = []
        var seen: Set<String> = []
        func add(_ name: String, _ url: URL) {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
                  isDirectory.boolValue, seen.insert(url.standardizedFileURL.path).inserted else { return }
            result.append(Place(name: name, url: url.standardizedFileURL))
        }

        // Recents is a saved search, not a folder that can be listed
        for (name, url) in finderFavourites() where url.pathExtension != "cannedSearch" { add(name, url) }

        let home = FileManager.default.homeDirectoryForCurrentUser
        add(home.lastPathComponent, home)
        for name in ["Desktop", "Documents", "Downloads", "Music", "Movies", "Pictures"] {
            add(name, home.appendingPathComponent(name))
        }
        add("Applications", URL(fileURLWithPath: "/Applications"))
        add("iCloud Drive", home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs"))
        let volumes = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: [.volumeNameKey], options: [.skipHiddenVolumes]) ?? []
        for volume in volumes {
            add((try? volume.resourceValues(forKeys: [.volumeNameKey]))?.volumeName ?? volume.lastPathComponent, volume)
        }
        return result
    }

    /// The LSSharedFileList calls are deprecated, but Apple offers no replacement for reading
    /// the sidebar. If they ever stop working, the common folders above are still listed.
    private static func finderFavourites() -> [(String, URL)] {
        guard let list = LSSharedFileListCreate(nil, kLSSharedFileListFavoriteItems.takeRetainedValue(), nil)?
            .takeRetainedValue() else { return [] }
        var seed: UInt32 = 0
        let items = LSSharedFileListCopySnapshot(list, &seed)?.takeRetainedValue() as? [LSSharedFileListItem] ?? []
        let flags = UInt32(kLSSharedFileListNoUserInteraction | kLSSharedFileListDoNotMountVolumes)
        return items.compactMap { item in
            guard let url = LSSharedFileListItemCopyResolvedURL(item, flags, nil)?.takeRetainedValue() as URL? else {
                return nil
            }
            return (LSSharedFileListItemCopyDisplayName(item).takeRetainedValue() as String, url)
        }
    }
}

