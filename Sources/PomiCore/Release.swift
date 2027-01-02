import Foundation

/// Versão semântica, com a precedência do semver: `1.2.0-beta.2` < `1.2.0-beta.10` < `1.2.0`.
public struct Version: Comparable, CustomStringConvertible, Sendable {
    private let core: [Int]
    private let pre: [String]

    public init?(_ text: String) {
        let clean = (text.hasPrefix("v") ? String(text.dropFirst()) : text).split(separator: "+", omittingEmptySubsequences: false)[0]
        let parts = clean.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let numbers = parts[0].split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard numbers.count == 3, numbers.allSatisfy({ ($0 ?? -1) >= 0 }) else { return nil }
        core = numbers.compactMap { $0 }
        pre = parts.count > 1 ? parts[1].split(separator: ".").map(String.init) : []
    }

    public var description: String {
        core.map(String.init).joined(separator: ".") + (pre.isEmpty ? "" : "-" + pre.joined(separator: "."))
    }

    public static func < (a: Version, b: Version) -> Bool {
        if a.core != b.core { return a.core.lexicographicallyPrecedes(b.core) }
        if a.pre.isEmpty || b.pre.isEmpty { return !a.pre.isEmpty && b.pre.isEmpty }
        for (x, y) in zip(a.pre, b.pre) where x != y {
            switch (Int(x), Int(y)) {
            case let (m?, n?): return m < n
            case (_?, nil): return true
            case (nil, _?): return false
            default: return x < y
            }
        }
        return a.pre.count < b.pre.count
    }
}

/// A parte que interessa da resposta de `releases/latest` do GitHub.
public struct Release: Decodable, Sendable {
    public struct Asset: Decodable, Sendable {
        public let name: String
        public let url: URL
        enum CodingKeys: String, CodingKey { case name, url = "browser_download_url" }
    }
    public let tag: String
    public let assets: [Asset]
    enum CodingKeys: String, CodingKey { case tag = "tag_name", assets }

    public var version: Version? { Version(tag) }

    /// O ZIP para esta arquitetura e a lista de somas, só se vierem das releases do próprio repositório.
    public func package(repository: String, arch: String) -> (archive: Asset, sums: Asset)? {
        guard let version else { return nil }
        func find(_ name: String) -> Asset? {
            assets.first { $0.name == name && $0.url.absoluteString == "https://github.com/\(repository)/releases/download/\(tag)/\(name)" }
        }
        guard let archive = find("Pomi-\(version)-macos-\(arch).zip"), let sums = find("SHA256SUMS.txt") else { return nil }
        return (archive, sums)
    }

    /// Lê o formato do `shasum`: soma, espaços e nome do arquivo.
    public static func checksum(of name: String, in sums: String) -> String? {
        for line in sums.split(whereSeparator: \.isNewline) {
            let f = line.split(separator: " ", omittingEmptySubsequences: true)
            if f.count == 2, f[1].drop(while: { $0 == "*" }) == name, f[0].count == 64, f[0].allSatisfy(\.isHexDigit) { return f[0].lowercased() }
        }
        return nil
    }
}
