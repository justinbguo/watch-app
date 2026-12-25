import os
import SwiftUI
import UIKit

/// Single artwork surface for watch thumbnails and heroes.
/// Resolves a bundled image from `Assets.xcassets` by catalog slug
/// (`watch-<slug>`), brand/model/reference, watch name, or artwork style.
/// Missing assets fall back to a minimal placeholder that follows `AppTheme`.
/// The default background is clear: no border, box, or inner rounded tile.
struct WatchArtworkView: View {
    var style: WatchArtworkStyle = .generic
    var reference: String? = nil
    var slug: String? = nil
    var brand: String? = nil
    var model: String? = nil
    var watchName: String? = nil
    var photoData: Data? = nil
    var size: CGFloat = 88
    var presentation: Presentation = .thumbnail

    enum Presentation {
        case thumbnail
        case hero
        /// Transparent collectible PNG with no boxed tile, for list rows.
        case plain
        /// Fills a studio tile so the watch occupies most of the stage.
        case studio
    }

    var body: some View {
        Group {
            if let photo = resolvedPhoto {
                photo
                    .resizable()
                    .scaledToFill()
            } else if let assetName = WatchArtworkAsset.bundledImageName(
                slug: slug,
                brand: brand,
                model: model,
                reference: reference,
                style: style,
                watchName: watchName
            ) {
                Image(assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(artworkPadding)
                    .frame(
                        maxWidth: presentation == .studio ? .infinity : nil,
                        maxHeight: presentation == .studio ? .infinity : nil
                    )
            } else {
                placeholder
            }
        }
        .frame(width: frameWidth, height: frameHeight)
        .frame(
            maxWidth: presentation == .hero || presentation == .studio ? .infinity : nil,
            maxHeight: presentation == .studio ? .infinity : nil
        )
        .background(Color.clear)
        .accessibilityHidden(true)
    }

    private var resolvedPhoto: Image? {
        guard let photoData, let image = PhotoCache.image(from: photoData) else { return nil }
        return Image(uiImage: image)
    }

    private var frameWidth: CGFloat? {
        switch presentation {
        case .hero, .studio: return nil
        case .thumbnail, .plain: return size
        }
    }

    private var frameHeight: CGFloat? {
        // Honor the caller's size. Watch Detail and Wishlist Detail pass
        // `watchDetailHero`; onboarding heroes pass a compact size so the
        // welcome watch stays below the status bar. Studio tiles fill the stage.
        presentation == .studio ? nil : size
    }

    private var placeholder: some View {
        Image(systemName: "watch.analog")
            .font(.system(size: placeholderGlyphSize, weight: .regular))
            .foregroundStyle(AppTheme.Color.textTertiary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
    }

    private var placeholderGlyphSize: CGFloat {
        presentation == .hero || presentation == .studio ? min(size * 0.42, 64) : size * 0.42
    }

    private var artworkPadding: CGFloat {
        switch presentation {
        case .hero:
            return max(2, size * 0.02)
        case .studio:
            return 0
        case .thumbnail, .plain:
            return max(1, size * 0.01)
        }
    }
}

extension WatchArtworkView {
    init(watch: Watch, size: CGFloat = 88, presentation: Presentation = .thumbnail, photoData: Data? = nil) {
        self.init(
            style: watch.artworkStyle,
            reference: watch.reference,
            slug: WatchArtworkAsset.slug(brand: watch.brand, model: watch.model, reference: watch.reference),
            brand: watch.brand,
            model: watch.model,
            watchName: watch.displayName,
            photoData: photoData,
            size: size,
            presentation: presentation
        )
    }

    init(item: WishlistItem, size: CGFloat = 56, presentation: Presentation = .thumbnail) {
        self.init(
            style: item.artworkStyle,
            reference: item.reference,
            slug: WatchArtworkAsset.slug(brand: item.brand, model: item.model, reference: item.reference),
            brand: item.brand,
            model: item.model,
            watchName: [item.brand, item.model].compactMap { $0 }.joined(separator: " "),
            size: size,
            presentation: presentation
        )
    }

    init(sample: SampleWatchReference, size: CGFloat = 72, presentation: Presentation = .thumbnail) {
        self.init(
            style: sample.artworkStyle,
            reference: sample.referenceNumber,
            slug: sample.id,
            brand: sample.brand,
            model: sample.model,
            size: size,
            presentation: presentation
        )
    }
}

enum WatchArtworkAsset {
    static let catalogPrefix = "watch-"

    static func normalizedSlug(_ raw: String) -> String {
        let scalars = raw.lowercased().unicodeScalars.map { scalar -> Character in
            if CharacterSet.alphanumerics.contains(scalar) {
                return Character(scalar)
            }
            return "-"
        }
        return String(scalars)
            .split(separator: "-", omittingEmptySubsequences: true)
            .joined(separator: "-")
    }

    static func slug(brand: String?, model: String?, reference: String?) -> String? {
        let parts = [brand, model, reference]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }
        return normalizedSlug(parts.joined(separator: "-"))
    }

    static func candidateAssetNames(
        slug: String?,
        brand: String?,
        model: String?,
        reference: String?,
        style: WatchArtworkStyle,
        watchName: String? = nil
    ) -> [String] {
        var names: [String] = []
        func append(_ raw: String?) {
            guard let raw else { return }
            let normalized = normalizedSlug(raw)
            guard !normalized.isEmpty else { return }
            names.append(catalogPrefix + normalized)
            names.append(normalized)
        }

        append(slug)
        if let catalog = catalogMatch(
            slug: slug,
            brand: brand,
            model: model,
            reference: reference,
            style: style,
            watchName: watchName
        ) {
            append(catalog.id)
        }
        append(Self.slug(brand: brand, model: model, reference: reference))
        append(Self.slug(brand: brand, model: model, reference: nil))
        append(watchName)
        append(reference)
        append(style.rawValue)

        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    static func catalogMatch(
        slug: String?,
        brand: String?,
        model: String?,
        reference: String?,
        style: WatchArtworkStyle,
        watchName: String? = nil
    ) -> SampleWatchReference? {
        if let slug {
            let normalized = normalizedSlug(slug)
            if let match = WatchCatalog.reference(id: slug) ?? WatchCatalog.reference(id: normalized) {
                return match
            }
        }

        let brandValue = brand?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let modelValue = model?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !brandValue.isEmpty, !modelValue.isEmpty,
           let match = WatchCatalog.references.first(where: {
               $0.brand.compare(brandValue, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                   && $0.model.compare(modelValue, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
           }) {
            return match
        }

        if let reference, !reference.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let normalizedReference = normalizedSlug(reference)
            if let match = WatchCatalog.references.first(where: {
                $0.referenceNumber.compare(reference, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                    || normalizedSlug($0.referenceNumber) == normalizedReference
            }) {
                return match
            }
        }

        if let watchName {
            let trimmed = watchName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty,
               let match = WatchCatalog.references.first(where: {
                   $0.displayName.compare(trimmed, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
               }) {
                return match
            }
        }

        if style != .generic {
            let styleMatches = SampleWatchCatalog.all.filter { $0.artworkStyle == style }
            if styleMatches.count == 1 {
                return styleMatches[0]
            }
        }

        return nil
    }

    private struct LookupKey: Hashable {
        var slug: String?
        var brand: String?
        var model: String?
        var reference: String?
        var style: WatchArtworkStyle
        var watchName: String?
    }

    /// Views resolve artwork on every render, and `UIImage(named:)` does not cache misses.
    /// Bundled assets never change while the app runs, so entries never go stale.
    private static let resolvedNames = OSAllocatedUnfairLock(initialState: [LookupKey: String?]())

    static func bundledImageName(
        slug: String?,
        brand: String?,
        model: String?,
        reference: String?,
        style: WatchArtworkStyle,
        watchName: String? = nil
    ) -> String? {
        let key = LookupKey(
            slug: slug, brand: brand, model: model, reference: reference, style: style, watchName: watchName
        )
        if let cached = resolvedNames.withLock({ $0[key] }) {
            return cached
        }
        let name = resolveBundledImageName(
            slug: slug, brand: brand, model: model, reference: reference, style: style, watchName: watchName
        )
        resolvedNames.withLock { $0[key] = .some(name) }
        return name
    }

    private static func resolveBundledImageName(
        slug: String?,
        brand: String?,
        model: String?,
        reference: String?,
        style: WatchArtworkStyle,
        watchName: String?
    ) -> String? {
        if let named = candidateAssetNames(
            slug: slug,
            brand: brand,
            model: model,
            reference: reference,
            style: style,
            watchName: watchName
        ).first(where: { UIImage(named: $0) != nil }) {
            return named
        }

        if let match = catalogMatch(
            slug: slug,
            brand: brand,
            model: model,
            reference: reference,
            style: style,
            watchName: watchName
        ), let artworkID = WatchCatalog.bundledArtworkID(for: match) {
            let assetName = catalogPrefix + artworkID
            if UIImage(named: assetName) != nil {
                return assetName
            }
        }
        return nil
    }

    static var bundledCatalogAssetNames: [String] {
        WatchCatalog.renderedReferences.map { catalogPrefix + $0.id }
    }
}

enum WatchArtworkStyle: String, Codable, Hashable {
    case submariner
    case speedmaster
    case blackBay
    case santos
    case skx
    case royalOak
    case navitimer
    case gshock
    case portugieser
    case reverso
    case luminor
    case nautilus
    case monaco
    case generic
}
