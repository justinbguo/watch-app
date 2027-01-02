import Foundation

enum WatchLinkImportError: LocalizedError, Equatable {
    case invalidURL
    case noWatchFound

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Enter a valid web or image link."
        case .noWatchFound:
            return "Couldn't find a watch at that link. Try a direct photo link or search the catalog."
        }
    }
}

enum WatchLinkImportResult: Equatable {
    case photo(Data)
    case catalog(SampleWatchReference)
}

struct WatchLinkImporter {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    static func normalize(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let candidate: String
        if trimmed.contains("://") {
            candidate = trimmed
        } else {
            candidate = "https://\(trimmed)"
        }
        guard let url = URL(string: candidate),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host,
              !host.isEmpty,
              host.contains(".") || host == "localhost" else {
            return nil
        }
        return url
    }

    static func catalogMatch(from text: String) -> SampleWatchReference? {
        let normalized = text.lowercased()
        let compact = alphanumeric(normalized)
        guard !compact.isEmpty else { return nil }

        // Prefer an exact reference number hit first.
        for ref in WatchCatalog.listed {
            let refCode = alphanumeric(ref.referenceNumber.lowercased())
            if refCode.count >= 4, compact.contains(refCode) {
                return ref
            }
        }

        // Fall back to brand + model token match.
        let tokens = Set(normalized.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count >= 2 })
        for ref in WatchCatalog.listed {
            let brandTokens = ref.brand.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count >= 2 }
            let modelTokens = ref.model.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count >= 2 }
            guard !brandTokens.isEmpty, !modelTokens.isEmpty else { continue }
            if brandTokens.allSatisfy({ tokens.contains($0) }) && modelTokens.allSatisfy({ tokens.contains($0) }) {
                return ref
            }
        }
        return nil
    }

    static func extractImageURL(from html: String, baseURL: URL) -> URL? {
        let patterns = [
            #"<meta[^>]+(?:property|name)=["'](?:og:image|twitter:image)["'][^>]+content=["']([^"']+)["']"#,
            #"<meta[^>]+content=["']([^"']+)["'][^>]+(?:property|name)=["'](?:og:image|twitter:image)["']"#
        ]
        for pattern in patterns {
            if let raw = firstMatch(pattern: pattern, in: html),
               let resolved = URL(string: raw.replacingOccurrences(of: "&amp;", with: "&"), relativeTo: baseURL)?.absoluteURL,
               let scheme = resolved.scheme?.lowercased(),
               scheme == "http" || scheme == "https" {
                return resolved
            }
        }
        return nil
    }

    static func extractTitle(from html: String) -> String? {
        let patterns = [
            #"<meta[^>]+(?:property|name)=["']og:title["'][^>]+content=["']([^"']+)["']"#,
            #"<title[^>]*>([^<]+)</title>"#
        ]
        for pattern in patterns {
            if let raw = firstMatch(pattern: pattern, in: html) {
                let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty { return cleaned }
            }
        }
        return nil
    }

    func importLink(_ url: URL) async throws -> WatchLinkImportResult {
        if LaunchConfiguration.isUITestMode {
            if let match = Self.catalogMatch(from: url.absoluteString) {
                return .catalog(match)
            }
            throw WatchLinkImportError.noWatchFound
        }

        do {
            let (data, response) = try await fetch(url)
            let contentType = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""

            if contentType.hasPrefix("image/") || Self.looksLikeImage(data) {
                return .photo(data)
            }

            if let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
                if let imageURL = Self.extractImageURL(from: html, baseURL: url),
                   let (imageData, imageResponse) = try? await fetch(imageURL) {
                    let imageType = (imageResponse as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
                    if imageType.hasPrefix("image/") || Self.looksLikeImage(imageData) {
                        return .photo(imageData)
                    }
                }
                let title = Self.extractTitle(from: html) ?? ""
                if let match = Self.catalogMatch(from: "\(title) \(url.absoluteString)") {
                    return .catalog(match)
                }
            }
        } catch {
            // Fall through to URL-based catalog matching if the site blocks scraping or is offline.
        }

        if let match = Self.catalogMatch(from: url.absoluteString) {
            return .catalog(match)
        }
        throw WatchLinkImportError.noWatchFound
    }

    private func fetch(_ url: URL) async throws -> (Data, URLResponse) {
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw WatchLinkImportError.noWatchFound
        }
        return (data, response)
    }

    private static func looksLikeImage(_ data: Data) -> Bool {
        guard data.count >= 4 else { return false }
        let bytes = [UInt8](data.prefix(12))
        // JPEG, PNG, GIF, WebP
        if bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF { return true }
        if bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47 { return true }
        if bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46 { return true }
        if bytes.count >= 12, bytes[0] == 0x52, bytes[1] == 0x49, bytes[2] == 0x46, bytes[3] == 0x46,
           bytes[8] == 0x57, bytes[9] == 0x45, bytes[10] == 0x42, bytes[11] == 0x50 { return true }
        return false
    }

    private static func alphanumeric(_ string: String) -> String {
        String(string.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
    }

    private static func firstMatch(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let swiftRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[swiftRange])
    }
}
