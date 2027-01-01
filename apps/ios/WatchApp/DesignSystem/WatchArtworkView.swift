import os
import SwiftUI
import UIKit

private struct WatchPhotoKey: EnvironmentKey {
    static let defaultValue: (String) -> Data? = { _ in nil }
}

extension EnvironmentValues {
    /// Reads a saved photo by path, so `WatchArtworkView` can fall back to the person's own shot.
    var watchPhoto: (String) -> Data? {
        get { self[WatchPhotoKey.self] }
        set { self[WatchPhotoKey.self] = newValue }
    }
}

/// The one place that decides which picture stands for a watch, in this order:
/// a bundled cutout of that exact look, the generated picture, the person's own photo, a placeholder.
/// It never guesses from a brand, model or style, because that can show a different watch.
/// The default background is clear: no border, box, or inner rounded tile.
struct WatchArtworkView: View {
    var brand: String? = nil
    var reference: String? = nil
    /// Catalog id, when the caller already knows it.
    var slug: String? = nil
    /// Feed posts carry a name and nothing else.
    var watchName: String? = nil
    /// A watch someone owns needs its exact cutout. A catalog listing may borrow one from the same line.
    var isOwned = true
    var picture: WatchPicture? = nil
    var ownPhoto: Data? = nil
    var ownPhotoPath: String? = nil
    var size: CGFloat = 88
    /// Optional smaller square used when falling back to `ownPhoto`, keeping edges clear of chrome.
    var ownPhotoSize: CGFloat? = nil
    var presentation: Presentation = .thumbnail

    @Environment(\.watchPhoto) private var watchPhoto
    @State private var loaded: (key: String, image: UIImage)?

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
            if let bundledImageName {
                cutout(Image(bundledImageName))
            } else if let generated {
                cutout(Image(uiImage: generated))
            } else if let photo = ownPhoto ?? ownPhotoPath.flatMap(watchPhoto), let image = PhotoCache.image(from: photo) {
                own(image)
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
        .task(id: picture) { await loadGenerated() }
    }

    /// A scan already compared the photo with each cutout, so its result wins over the reference.
    var bundledImageName: String? {
        if let picture { return picture.bundledID.map { WatchArtworkAsset.catalogPrefix + $0 } }
        return WatchArtworkAsset.bundledImageName(
            slug: slug, brand: brand, reference: reference, watchName: watchName, isOwned: isOwned
        )
    }

    private var generated: UIImage? {
        guard let key = picture?.key, picture?.url != nil else { return nil }
        if let loaded, loaded.key == key { return loaded.image }
        return WatchPictureStore.shared.cached(key)
    }

    func sized(_ size: CGFloat) -> WatchArtworkView {
        var copy = self
        copy.size = size
        return copy
    }

    /// The same choice as `body`, for a caller that draws the picture itself. `nil` means the placeholder.
    var stillImage: UIImage? {
        if let bundledImageName { return UIImage(named: bundledImageName) }
        return generated ?? ownPhoto.flatMap(PhotoCache.image)
    }

    var showsOwnPhoto: Bool { bundledImageName == nil && generated == nil && ownPhoto != nil }

    private func loadGenerated() async {
        guard bundledImageName == nil, let key = picture?.key, let url = picture?.url, loaded?.key != key,
              let image = await WatchPictureStore.shared.load(key: key, url: url) else { return }
        loaded = (key, image)
    }

    private func cutout(_ image: Image) -> some View {
        image
            .resizable()
            .scaledToFit()
            .padding(artworkPadding)
            .frame(
                maxWidth: presentation == .studio ? .infinity : nil,
                maxHeight: presentation == .studio ? .infinity : nil
            )
    }

    /// The overlay keeps a wide photo from stretching the tile.
    private func own(_ image: UIImage) -> some View {
        let side = ownPhotoSize ?? size
        return Color.clear
            .overlay { Image(uiImage: image).resizable().scaledToFill() }
            .frame(
                maxWidth: ownPhotoSize ?? (presentation == .hero ? size : .infinity),
                maxHeight: ownPhotoSize ?? .infinity
            )
            .clipShape(RoundedRectangle(cornerRadius: side < 100 ? AppTheme.Radius.sm : AppTheme.Radius.md, style: .continuous))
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
    init(watch: Watch, size: CGFloat = 88, presentation: Presentation = .thumbnail) {
        self.init(
            brand: watch.brand,
            reference: watch.reference,
            picture: watch.picture,
            ownPhotoPath: watch.photoPaths.first,
            size: size,
            presentation: presentation
        )
    }

    init(item: WishlistItem, size: CGFloat = 56, presentation: Presentation = .thumbnail) {
        self.init(
            brand: item.brand,
            reference: item.reference,
            isOwned: false,
            picture: WishlistDiscovery.catalogSample(for: item)?.picture,
            size: size,
            presentation: presentation
        )
    }

    init(sample: SampleWatchReference, size: CGFloat = 72, presentation: Presentation = .thumbnail) {
        self.init(slug: sample.id, isOwned: false, picture: sample.picture, size: size, presentation: presentation)
    }

    init(collectorWatch watch: CollectorWatch, size: CGFloat = 88, presentation: Presentation = .thumbnail) {
        self.init(
            brand: watch.brand,
            reference: watch.reference,
            picture: watch.picture,
            ownPhotoPath: watch.photoPath,
            size: size,
            presentation: presentation
        )
    }

    /// `watch` is the reader's own watch when the post is about one. Other posts only have a name to go on.
    init(post: FeedPost, watch: Watch?, size: CGFloat = 88) {
        if let watch {
            self.init(watch: watch, size: size)
        } else {
            self.init(watchName: post.resolvedWatchName, size: size)
        }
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

    /// A catalog id or an exact reference names one watch. A name counts only when it is all there is.
    static func catalogMatch(
        slug: String? = nil,
        brand: String? = nil,
        reference: String? = nil,
        watchName: String? = nil
    ) -> SampleWatchReference? {
        if let slug, let match = WatchCatalog.reference(id: slug) { return match }

        let referenceSlug = normalizedSlug(reference ?? "")
        if !referenceSlug.isEmpty {
            let brand = brand ?? ""
            return WatchCatalog.references.first {
                normalizedSlug($0.referenceNumber) == referenceSlug && (brand.isEmpty || isSame($0.brand, brand))
            }
        }

        let name = watchName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !name.isEmpty else { return nil }
        return WatchCatalog.references.first { isSame($0.displayName, name) }
    }

    static func bundledImageName(
        slug: String? = nil,
        brand: String? = nil,
        reference: String? = nil,
        watchName: String? = nil,
        isOwned: Bool
    ) -> String? {
        let key = LookupKey(slug: slug, brand: brand, reference: reference, watchName: watchName, isOwned: isOwned)
        if let cached = resolvedNames.withLock({ $0[key] }) { return cached }
        let name = catalogMatch(slug: slug, brand: brand, reference: reference, watchName: watchName)
            .flatMap { isOwned ? WatchCatalog.exactArtworkID(for: $0) : WatchCatalog.bundledArtworkID(for: $0) }
            .map { catalogPrefix + $0 }
        resolvedNames.withLock { $0[key] = .some(name) }
        return name
    }

    private struct LookupKey: Hashable {
        var slug: String?
        var brand: String?
        var reference: String?
        var watchName: String?
        var isOwned: Bool
    }

    /// Views resolve artwork on every render. Bundled assets never change while the app runs.
    private static let resolvedNames = OSAllocatedUnfairLock(initialState: [LookupKey: String?]())

    private static func isSame(_ lhs: String, _ rhs: String) -> Bool {
        lhs.compare(rhs, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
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
