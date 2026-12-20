import SwiftUI
import UIKit

/// Single artwork surface for watch thumbnails and heroes.
/// Resolves a bundled image from `Assets.xcassets` by normalized reference or
/// slug (`watch-<slug>`). Segment 2 can drop transparent collectible PNGs into
/// the catalog with no view changes. Missing assets fall back to a minimal
/// placeholder that follows `AppTheme`.
struct WatchArtworkView: View {
    var style: WatchArtworkStyle = .generic
    var reference: String? = nil
    var slug: String? = nil
    var brand: String? = nil
    var model: String? = nil
    var photoData: Data? = nil
    var size: CGFloat = 88
    var presentation: Presentation = .thumbnail

    enum Presentation {
        case thumbnail
        case hero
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
                style: style
            ) {
                Image(assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(presentation == .hero ? size * 0.06 : size * 0.08)
            } else {
                placeholder
            }
        }
        .frame(width: frameWidth, height: frameHeight)
        .frame(maxWidth: presentation == .hero ? .infinity : nil)
        .background(AppTheme.Color.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(AppTheme.Color.hairline, lineWidth: AppTheme.Stroke.hairline)
        )
        .accessibilityHidden(true)
    }

    private var resolvedPhoto: Image? {
        guard let photoData, let image = UIImage(data: photoData) else { return nil }
        return Image(uiImage: image)
    }

    private var frameWidth: CGFloat? {
        presentation == .hero ? nil : size
    }

    private var frameHeight: CGFloat {
        presentation == .hero ? max(size, 196) : size
    }

    private var cornerRadius: CGFloat {
        presentation == .hero ? AppTheme.Radius.md : AppTheme.Radius.sm
    }

    private var placeholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(AppTheme.Color.surfaceSecondary)
            Image(systemName: "watch.analog")
                .font(.system(size: placeholderGlyphSize, weight: .regular))
                .foregroundStyle(AppTheme.Color.accent)
        }
    }

    private var placeholderGlyphSize: CGFloat {
        presentation == .hero ? min(size * 0.42, 64) : size * 0.42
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
        style: WatchArtworkStyle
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
        append(Self.slug(brand: brand, model: model, reference: reference))
        append(reference)
        append(style.rawValue)

        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    static func bundledImageName(
        slug: String?,
        brand: String?,
        model: String?,
        reference: String?,
        style: WatchArtworkStyle
    ) -> String? {
        candidateAssetNames(
            slug: slug,
            brand: brand,
            model: model,
            reference: reference,
            style: style
        ).first { UIImage(named: $0) != nil }
    }
}

enum WatchArtworkStyle: String, Codable, Hashable {
    case submariner
    case speedmaster
    case blackBay
    case santos
    case skx
    case generic
}
