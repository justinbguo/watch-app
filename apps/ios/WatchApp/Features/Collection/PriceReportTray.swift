import SwiftUI

/// Every step behind one price: what the photo said, where we looked, and which listings counted.
struct PriceReportTray: View {
    @EnvironmentObject private var appState: AppState
    let ticket: PriceTicket
    var onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(AppTheme.Color.hairline)
                .frame(width: 36, height: 5)
                .padding(.top, AppTheme.Space.xs)
                .accessibilityHidden(true)
            HStack(spacing: AppTheme.Space.sm) {
                Text("How we got this price")
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("price-report-title")
                Spacer(minLength: 0)
                CloseIconButton(accessibilityID: "price-report-close", action: onClose)
                    .padding(.trailing, -AppTheme.Space.sm)
            }
            .padding(.vertical, AppTheme.Space.xs)
            HugsContentHeight {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                        if let report = appState.priceReport(for: ticket) {
                            content(report)
                        } else if appState.isPricing(ticket) {
                            caption("Looking this up. It can take a minute.")
                        } else {
                            VStack(alignment: .leading, spacing: 0) {
                                caption("We could not load the steps behind this price.")
                                TextLinkButton(title: "Try again", accessibilityID: "price-report-retry") { appState.loadPriceReport(ticket) }
                            }
                        }
                        #if DEBUG
                        row("Server", SupabaseConfiguration.current()?.serverName ?? "None", id: "price-report-server")
                        #endif
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, AppTheme.Space.lg)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .padding(.horizontal, AppTheme.Space.md)
        .onAppear {
            appState.track("price_report_opened")
            appState.loadPriceReport(ticket)
        }
    }

    @ViewBuilder
    private func content(_ report: PriceReport) -> some View {
        section("What we read") {
            row("Watch", "\(report.read.brand) \(report.read.name)", id: "price-report-watch")
            if let reference = report.read.reference { row("Reference", reference, usesMono: true) }
            row("Dial", ScanTraits.label(report.read.dialColor) ?? "Not clear", id: "price-report-dial")
            row("Case", ScanTraits.label(report.read.caseMaterial) ?? "Not clear")
            row("On our list", report.read.isListed ? "Yes" : "No")
        }
        if let note = report.note { caption(note).accessibilityIdentifier("price-report-note") }
        if !report.searches.isEmpty {
            section("Where we looked") {
                ForEach(Array(report.searches.enumerated()), id: \.offset) { _, search in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(search.siteName): \(search.query)")
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        if search.isGuess { caption("A guess at the version, used only to find close listings.") }
                        caption(search.outcome)
                        if let leftOut = search.leftOut { caption(leftOut) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        listings("Listings that counted", report.counted)
        listings("Listings left out", report.leftOut)
    }

    @ViewBuilder
    private func listings(_ title: String, _ items: [PriceReport.Listing]) -> some View {
        if !items.isEmpty {
            section(title) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    if let link = item.link {
                        Link(destination: link) { listing(item) }
                            .buttonStyle(QuietButtonStyle())
                            .accessibilityHint("Opens the listing")
                    } else {
                        listing(item)
                    }
                }
            }
        }
    }

    private func listing(_ item: PriceReport.Listing) -> some View {
        HStack(alignment: .top, spacing: AppTheme.Space.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                caption(item.dropped.map { "\(item.site), \(PriceDropReason.label($0).lowercased())" } ?? item.site)
            }
            Spacer(minLength: 0)
            Text(CurrencyMath.formatUSD(cents: item.priceCents))
                .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(item.dropped == nil ? AppTheme.Color.textPrimary : AppTheme.Color.textSecondary)
        }
        .frame(minHeight: AppTheme.TapTarget.minimum)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Text(title)
                .font(AppTheme.Typography.watchRowTitle)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func row(_ title: String, _ value: String, usesMono: Bool = false, id: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) {
            Text(title)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
            Spacer(minLength: 0)
            Text(value)
                .font(usesMono ? AppTheme.Typography.mono(size: 15, weight: .medium) : AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .multilineTextAlignment(.trailing)
                .accessibilityIdentifier(id ?? "")
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(AppTheme.Typography.caption)
            .foregroundStyle(AppTheme.Color.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// Attach it to the whole screen, so the tray covers the page and not one row.
    func priceReport(_ ticket: PriceTicket?, isPresented: Binding<Bool>) -> some View {
        customPopup(
            isPresented: isPresented,
            style: .tray,
            accessibilityID: "price-report-popup",
            closeAccessibilityID: "price-report-popup-close",
            showsCloseButton: false
        ) {
            if let ticket { PriceReportTray(ticket: ticket) { isPresented.wrappedValue = false } }
        }
    }
}
