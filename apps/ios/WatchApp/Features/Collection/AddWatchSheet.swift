import AVFoundation
import CoreMedia
import PhotosUI
import UIKit
import SwiftUI

struct AddWatchSheet: View {
    var onStageChange: (AddWatchStage) -> Void = { _ in }

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var stage: AddWatchStage = AddWatchFlow.initialStage
    @State private var identification: WatchIdentificationResult?
    /// Cropped and upright JPEG.
    @State private var photoData: Data?
    @State private var photo: PreparedWatchPhoto?
    @State private var response: ScanResponse?
    @State private var prompt: ScanPrompt?
    @State private var question: ScanQuestion?
    @State private var answers: [ScanQuestionAnswer] = []
    /// Cropped and upright JPEG of the back.
    @State private var backPhoto: Data?
    @State private var showsTypedAnswer = false
    @State private var showsBackCamera = false
    @State private var showsReference = false
    @State private var showsReport = false
    @State private var showsDetails = false
    /// Leaving a scan must also drop its answer.
    @State private var work: Task<Void, Never>?
    @State private var sampleID: String?
    @State private var query = ""
    @State private var brand = ""
    @State private var model = ""
    @State private var reference = ""
    @State private var purchasePrice = ""
    @State private var estimatedValue = ""
    @State private var notes = ""
    @State private var condition: String?
    @State private var hasBox: Bool?
    @State private var hasPapers: Bool?
    @State private var identifyingFinished = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            switch stage {
            case .camera:
                AddWatchCaptureView(
                    onSample: selectSample,
                    onPhoto: prepare,
                    onError: { show(.failure(.unreadablePhoto)) },
                    onSearch: { move(to: AddWatchFlow.stageAfterOpeningSearch()) },
                    onDismiss: close
                )
            case .search:
                AddWatchSearchView(
                    query: $query,
                    onSelectReference: selectSample,
                    onBack: {
                        clearScan()
                        move(to: .camera)
                    },
                    onManual: openManualConfirm
                )
                .task { await appState.refreshServerWatches() }
            case .building, .question, .choose, .found, .price:
                scanScene
            case .prompt:
                ScanPromptView(
                    prompt: prompt ?? .unknown,
                    photoData: photoData,
                    onAction: act,
                    onUseAnyway: useAnyway,
                    onManual: openManualConfirm
                )
                .modifier(StageChrome(onClose: close))
            case .confirm:
                AhaMomentView(
                    identification: confirmed,
                    photoData: photoData,
                    picture: picture,
                    isPricing: isPricing,
                    brand: $brand,
                    model: $model,
                    reference: $reference,
                    purchasePrice: $purchasePrice,
                    estimatedValue: $estimatedValue,
                    notes: $notes,
                    condition: $condition,
                    hasBox: $hasBox,
                    hasPapers: $hasPapers,
                    errorMessage: errorMessage,
                    onReport: identification?.scan == nil || isRenamed ? nil : { showsReport = true },
                    onClose: close,
                    onConfirm: save
                )
            case .saved:
                WatchSavedView(
                    brand: brand,
                    model: model,
                    reference: reference,
                    slug: confirmed?.catalogID,
                    picture: picture,
                    photoData: photoData,
                    collectionTotalCents: appState.collectionValueCents,
                    watchValueCents: isPricing ? nil : ConfirmWatchPresentation.watchValueCents(
                        estimatedValue: estimatedValue,
                        identification: confirmed
                    ),
                    watchLowCents: confirmed?.scan?.lowCents,
                    watchHighCents: confirmed?.scan?.highCents,
                    purchasePriceCents: CurrencyMath.cents(fromDollarString: purchasePrice),
                    onDone: close,
                    onScanAnother: resetForAnotherScan
                )
            }
        }
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion), value: stage)
        // Every page but Search sits on the green stage or the camera, in Light mode too.
        .environment(\.colorScheme, stage == .search ? colorScheme : .dark)
        .preferredColorScheme(stage == .search ? nil : .dark)
        .customPopup(
            isPresented: $showsDetails,
            style: .tray,
            accessibilityID: "scan-details-popup",
            closeAccessibilityID: "scan-details-popup-close",
            showsCloseButton: false
        ) {
            ScanDetailsTray(
                rationale: identification?.scan?.rationale,
                hasReference: identification?.scan?.reference != nil,
                hasPrice: identification?.estimatedMarketValueCents != nil,
                onReference: canCorrect ? { afterDetails(openReference) } : nil,
                onReport: isPricing ? nil : { afterDetails { showsReport = true } },
                onFix: canCorrect ? { afterDetails(rejectAnswer) } : nil,
                onClose: { showsDetails = false }
            )
        }
        .customPopup(
            isPresented: $showsReference,
            style: .tray,
            accessibilityID: "reference-popup",
            closeAccessibilityID: "reference-popup-close",
            showsCloseButton: false
        ) {
            ReferenceTray(
                current: reference,
                suggestions: Array((identification?.scan?.traits.optionalCandidateRefs ?? []).prefix(3)),
                onSave: setReference,
                onClose: { showsReference = false }
            )
        }
        .customPopup(
            isPresented: $showsTypedAnswer,
            style: .tray,
            accessibilityID: "scan-typed-popup",
            closeAccessibilityID: "scan-typed-popup-close",
            showsCloseButton: false
        ) {
            if let question {
                ScanTypedAnswerTray(
                    question: question,
                    onSend: {
                        showsTypedAnswer = false
                        appState.track("scan_answer_typed", properties: ["is_back": "\(question.asksForBack)"])
                        answer($0)
                    },
                    onClose: { showsTypedAnswer = false }
                )
            }
        }
        .customPopup(
            isPresented: $showsBackCamera,
            style: .fullScreen,
            accessibilityID: "scan-back-popup",
            showsCloseButton: false,
            allowsDragDismiss: false
        ) {
            ScanBackCamera(onPhoto: answerWithBack, onClose: { showsBackCamera = false })
        }
        .priceReport(identification?.scan?.ticket, isPresented: $showsReport)
        .onAppear { onStageChange(stage) }
        .onDisappear { work?.cancel() }
        .onChange(of: foundPrice) { _, price in
            guard identification?.scan != nil else { return }
            identification = identification?.withoutPrice().priced(price)
        }
        .onChange(of: stage) { _, newStage in
            onStageChange(newStage)
        }
    }

    // MARK: Scan page

    private var scanScene: some View {
        ScanSceneView(
            stage: stage,
            photoData: photoData,
            // A server model has a picture, like a scan, and no bundled cutout.
            sample: picked?.picture == nil ? picked : nil,
            picture: picture,
            watchName: stage == .building ? "" : result.displayName,
            landing: landing,
            isWaitingForPerson: question != nil,
            asksForCaseback: canCorrect && result.asksForCaseback,
            onLanded: {
                identifyingFinished = true
                finishIdentifyingIfReady()
            },
            onClose: close
        ) {
            switch stage {
            case .question:
                ScanQuestionCard(
                    question: question,
                    onAnswer: answer,
                    onType: { showsTypedAnswer = true },
                    onPhotoOfBack: { showsBackCamera = true }
                )
            case .choose:
                ScanChooseCard(
                    options: options,
                    brand: response?.traits.brand ?? "",
                    traits: response?.traits ?? ScanTraits(),
                    onPick: pick
                )
            case .price:
                VStack(spacing: AppTheme.Space.md) {
                    Text(result.displayName)
                        .font(AppTheme.Typography.scanNameSmall)
                        .foregroundStyle(AppTheme.ScanPage.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("scan-price-name")
                    ScanPriceDetails(
                        result: result,
                        isPricing: isPricing,
                        onReference: canCorrect ? openReference : nil
                    )
                }
            default:
                ScanFoundDetails(result: result)
            }
        } footer: {
            scanFooter
        }
    }

    @ViewBuilder
    private var scanFooter: some View {
        switch stage {
        case .question:
            SecondaryButton(title: "Skip questions", accessibilityID: "scan-question-skip", action: skipQuestions)
        case .choose:
            if response?.canFollowUp == true {
                PrimaryButton(title: "Help me decide", accessibilityID: "scan-choose-help", action: askForHelp)
            }
            SecondaryButton(
                title: options.count == 1 ? "It’s a different watch" : "None of these",
                accessibilityID: "scan-choose-none"
            ) {
                appState.track("scan_options_rejected")
                move(to: .search)
            }
        case .found:
            PrimaryButton(title: "See what it’s worth", accessibilityID: "scan-found-continue") {
                appState.track("scan_price_opened")
                move(to: AddWatchFlow.stageAfterFound())
            }
            footerLink("Not the right watch?", id: "scan-found-fix", action: canCorrect ? rejectAnswer : nil)
        case .price:
            PrimaryButton(title: "Continue", accessibilityID: "scan-result-continue") { move(to: AddWatchFlow.stageAfterPrice()) }
            footerLink(
                "Details and corrections", id: "scan-result-details",
                action: identification?.scan == nil ? nil : { showsDetails = true }
            )
        default:
            EmptyView()
        }
    }

    /// Keeps its room when there is no link, so the main button never moves between pages.
    @ViewBuilder
    private func footerLink(_ title: String, id: String, action: (() -> Void)?) -> some View {
        if let action {
            TextLinkButton(title: title, tint: AppTheme.ScanPage.dim, accessibilityID: id, action: action)
        } else {
            Color.clear.frame(height: AppTheme.TapTarget.minimum)
        }
    }

    private var result: WatchScanResultModel {
        WatchScanCatalog.result(from: identification ?? .manual, sample: picked)
    }

    /// The watch picked by name.
    private var picked: SampleWatchReference? { sampleID.flatMap { WatchCatalog.reference(id: $0) } }

    /// Only a photo can name the wrong watch.
    private var canCorrect: Bool { identification?.scan?.modelID != nil }

    /// One tray leaves before the next one rises.
    private func afterDetails(_ action: @escaping () -> Void) {
        showsDetails = false
        Task {
            try? await Task.sleep(for: .milliseconds(LaunchConfiguration.isUITestMode ? 50 : 250))
            action()
        }
    }

    private func move(to next: AddWatchStage) {
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion) ?? AppTheme.Motion.snappy) {
            stage = next
        }
    }

    private func selectSample(_ sample: SampleWatchReference) {
        clearScan()
        sampleID = sample.id
        if !sample.isBuiltIn { appState.track("server_watch_picked", properties: ["model_id": sample.id]) }
        move(to: AddWatchFlow.stageAfterCapture())
        work = Task {
            let result = await appState.identify(sampleID: sample.id)
            guard !Task.isCancelled else { return }
            accept(result)
            finishIdentifyingIfReady()
        }
    }

    private func clearScan() {
        work?.cancel()
        work = nil
        sampleID = nil
        photoData = nil
        photo = nil
        response = nil
        prompt = nil
        question = nil
        answers = []
        backPhoto = nil
        identification = nil
        identifyingFinished = false
    }

    private func accept(_ result: WatchIdentificationResult) {
        identification = result
        brand = result.brand
        model = result.model
        reference = result.referenceNumber
        // A scan's price can still change with the version, so it is never copied into the typed value.
        estimatedValue = result.scan != nil ? "" : result.estimatedMarketValueCents.map { String($0 / 100) } ?? ""
        notes = ""
        condition = nil
        hasBox = nil
        hasPapers = nil
    }

    // MARK: Photo scan

    private var options: [CloseMatch] {
        guard case .choose(let options) = response?.match else { return [] }
        return Array(options.prefix(ScanAnswer.maxOptions))
    }

    private var foundPrice: ScanEstimate? { identification?.scan.flatMap { $0.price(appState.price) } }

    private var isRenamed: Bool { identification?.isRenamed(brand: brand, model: model) ?? false }

    /// The answer the Confirm page shows. A new name drops the price found for the old one.
    private var confirmed: WatchIdentificationResult? { isRenamed ? identification?.withoutPrice() : identification }

    private var isPricing: Bool {
        guard !isRenamed, let scan = identification?.scan else { return false }
        return appState.isPricing(scan.ticket)
    }

    /// `nil` when the person typed the value or changed the name, so a late price cannot replace what they meant.
    private var priceToSave: WatchPrice? {
        guard !isRenamed, let scan = identification?.scan else { return nil }
        if identification?.estimatedMarketValueCents == nil, CurrencyMath.cents(fromDollarString: estimatedValue) != nil { return nil }
        return WatchPrice(ticket: scan.ticket, sources: scan.sources, pricedOn: scan.pricedOn, hasOtherColors: scan.hasOtherColors)
    }

    private var picture: WatchPicture? {
        if let picked { return isRenamed ? nil : picked.picture }
        return ConfirmWatchPresentation.resolvedPicture(
            identification: identification,
            brand: brand,
            model: model,
            lookup: appState.picture(for:)
        )
    }

    private var landing: ScanLanding? {
        if prompt != nil || question != nil || !options.isEmpty { return .undecided }
        return identification == nil ? nil : .found
    }

    private func prepare(_ data: Data, _ reticle: ReticleFrame?) {
        guard stage == .camera else { return }
        clearScan()
        move(to: AddWatchFlow.stageAfterCapture())
        work = Task {
            let started = ContinuousClock.now
            let prepared = await WatchPhotoPreparer.prepare(data, reticle: reticle)
            appState.notePrepareMs(Int((ContinuousClock.now - started) / .milliseconds(1)))
            guard !Task.isCancelled else { return }
            guard let prepared else {
                return show(.failure(.unreadablePhoto))
            }
            photo = prepared
            photoData = prepared.jpeg
            if let problem = prepared.problem {
                appState.track("scan_photo_warning", properties: ["problem": problem.rawValue])
                return show(.photo(problem))
            }
            await scan(prepared)
        }
    }

    private func scan(_ photo: PreparedWatchPhoto) async {
        do {
            var answer = try await appState.scan(photo)
            guard !Task.isCancelled else { return }
            // A choice has names to pick from, so there a question waits until the person wants one.
            if answer.canFollowUp == true, !answer.match.isChoice,
               let better = await appState.followUp(photo, scanID: answer.scanID, answers: []) {
                answer = better
            }
            guard !Task.isCancelled else { return }
            take(answer)
        } catch {
            guard !Task.isCancelled else { return }
            prompt = .failure(ScanFailure(error))
        }
        finishIdentifyingIfReady()
    }

    private func take(_ answer: ScanResponse) {
        response = answer
        question = answer.question
        prompt = nil
        if let result = ScanAnswer.identification(from: answer) {
            accept(result)
            // The name may still change, so its picture and price wait for the last answer.
            if question == nil { requestExtras() }
        } else if case .unknown = answer.match {
            prompt = .unknown
        }
    }

    // MARK: Questions

    private func askForHelp() {
        appState.track("scan_help_requested")
        move(to: .question)
        ask()
    }

    private func answer(_ choice: String) {
        guard let question else { return }
        answers.append(ScanQuestionAnswer(question: question.text, answer: choice))
        ask()
    }

    private func answerWithBack(_ data: Data) {
        guard showsBackCamera, let asked = question else { return }
        showsBackCamera = false
        appState.track("scan_back_photo_taken")
        question = nil
        work?.cancel()
        work = Task {
            let prepared = await WatchPhotoPreparer.prepare(data, reticle: nil)
            guard !Task.isCancelled else { return }
            // An unreadable photo brings the question back.
            question = asked
            guard let prepared else { return }
            backPhoto = prepared.jpeg
            answer(ScanQuestionAnswer.photoOfBack)
        }
    }

    private func ask() {
        guard let photo, let scanID = response?.scanID else { return leaveQuestions() }
        question = nil
        work?.cancel()
        work = Task {
            let next = await appState.followUp(photo, scanID: scanID, answers: answers, back: backPhoto)
            guard !Task.isCancelled else { return }
            if let next { take(next) }
            if question == nil { leaveQuestions() }
        }
    }

    private func skipQuestions() {
        appState.track("scan_questions_skipped", properties: ["answers": "\(answers.count)"])
        work?.cancel()
        leaveQuestions()
    }

    private func leaveQuestions() {
        question = nil
        // One round per scan. Asking again would repeat the same questions.
        response?.canFollowUp = false
        requestExtras()
        moveToAnswer()
    }

    /// The picture and, when the scan came without one, the price.
    private func requestExtras() {
        guard let scan = identification?.scan else { return }
        appState.requestPicture(scan.picture)
        if identification?.estimatedMarketValueCents == nil { appState.requestPrice(scan.ticket) }
    }

    private func rescan() {
        guard let photo else { return move(to: .camera) }
        work?.cancel()
        prompt = nil
        response = nil
        question = nil
        answers = []
        backPhoto = nil
        identifyingFinished = false
        move(to: AddWatchFlow.stageAfterCapture())
        work = Task { await scan(photo) }
    }

    /// Leaves the scan page at once, because these are known before any scan starts.
    private func show(_ next: ScanPrompt) {
        prompt = next
        move(to: .prompt)
    }

    private func useAnyway() {
        appState.track("scan_photo_used_anyway")
        rescan()
    }

    private func act(_ action: ScanPrompt.Action) {
        switch action {
        case .retake:
            appState.track("scan_photo_retaken")
            clearScan()
            move(to: .camera)
        case .tryAgain:
            rescan()
        case .search:
            move(to: .search)
        }
    }

    private func pick(_ option: CloseMatch) {
        guard let response else { return }
        appState.track("scan_option_picked", properties: ["model_id": option.modelID])
        accept(ScanAnswer.identification(picking: option, from: response))
        requestExtras()
        move(to: AddWatchFlow.stageAfterIdentification())
    }

    private func openReference() {
        appState.track("scan_reference_opened")
        showsReference = true
    }

    private func rejectAnswer() {
        appState.track("scan_answer_rejected")
        move(to: .search)
    }

    private func setReference(_ value: String, source: ReferenceSource) {
        appState.track("scan_reference_set", properties: ["is_empty": "\(value.isEmpty)", "source": source.rawValue])
        identification = identification?.applyingReference(value, price: appState.price)
        identification?.scan?.referenceSource = value.isEmpty ? nil : source
        reference = value
        showsReference = false
        guard let scan = identification?.scan else { return }
        appState.recordReference(value, source: source, scan: scan)
        appState.requestPicture(scan.picture)
        if scan.reference != nil || scan.scanEstimate == nil {
            appState.requestPrice(scan.ticket)
        }
    }

    private func openManualConfirm() {
        // The photo stays: it is the only picture a typed-in watch has.
        accept(.manual)
        purchasePrice = ""
        move(to: .confirm)
    }

    private func finishIdentifyingIfReady() {
        guard identifyingFinished, stage == .building else { return }
        if question != nil { move(to: .question) } else { moveToAnswer() }
    }

    private func moveToAnswer() {
        if prompt != nil {
            move(to: .prompt)
        } else if !options.isEmpty {
            move(to: .choose)
        } else if let identification {
            // The name of an unlisted watch came from the photo alone, so the person checks it first.
            let isUnlisted = identification.scan != nil && identification.scan?.modelID == nil
            move(to: isUnlisted ? .confirm : AddWatchFlow.stageAfterIdentification())
        }
    }

    private func save() {
        errorMessage = nil
        guard appState.canAddWatch else {
            close()
            appState.presentPaywall(.featureGate)
            return
        }
        var photoPath: String?
        if let photoData {
            photoPath = try? appState.savePhoto(photoData, watchID: UUID())
        }
        let draft = WatchDraft(
            brand: brand.isEmpty ? "Unknown" : brand,
            model: model.isEmpty ? "Watch" : model,
            reference: reference,
            costCents: CurrencyMath.cents(fromDollarString: purchasePrice),
            identificationStatus: identification?.confidence == 0 ? .manual : .identified,
            // A scan is sure of the model, not of a reference, so it stores no score.
            identificationConfidence: identification?.scan == nil ? identification?.confidence : nil,
            artworkStyle: identification?.artworkStyle ?? .generic,
            photoPath: photoPath,
            // A saved value is never replaced, so a version still being priced is saved without one and fills in later.
            estimatedMarketValueCents: isPricing ? nil : ConfirmWatchPresentation.watchValueCents(
                estimatedValue: estimatedValue,
                identification: confirmed
            ).map {
                WatchCondition.applyOwnerMultipliers(
                    cents: $0, condition: condition, hasBox: hasBox, hasPapers: hasPapers
                )
            },
            historicalSeries: identification?.historicalSeries ?? [],
            hasBox: hasBox,
            hasPapers: hasPapers,
            condition: condition,
            personalNotes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? nil
                : notes.trimmingCharacters(in: .whitespacesAndNewlines),
            picture: picture ?? (photo == nil ? nil : .unavailable),
            price: priceToSave
        )
        do {
            try appState.addWatch(draft)
            if let scan = identification?.scan {
                appState.recordScanFeedback(
                    scanID: scan.scanID,
                    brand: brand,
                    model: model,
                    reference: reference,
                    scannedBrand: identification?.brand ?? brand,
                    scannedModel: identification?.model ?? model
                )
            }
            Haptics.success()
            move(to: AddWatchFlow.stageAfterSave())
        } catch {
            errorMessage = "This plan is at its watch limit."
            appState.presentPaywall(.featureGate)
        }
    }

    private func resetForAnotherScan() {
        clearScan()
        showsReference = false
        showsReport = false
        showsDetails = false
        query = ""
        brand = ""
        model = ""
        reference = ""
        purchasePrice = ""
        estimatedValue = ""
        notes = ""
        condition = nil
        hasBox = nil
        hasPapers = nil
        errorMessage = nil
        move(to: .camera)
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}

/// Green stage with a close button. Scrolled content stops under the button instead of covering it and the status bar.
private struct StageChrome: ViewModifier {
    var onClose: () -> Void

    func body(content: Content) -> some View {
        content
            .mask { Rectangle().ignoresSafeArea(edges: .bottom) }
            .padding(.top, AppTheme.TapTarget.minimum)
            .overlay(alignment: .topTrailing) {
                CloseIconButton(accessibilityID: "add-watch-close", action: onClose)
                    .environment(\.colorScheme, .dark)
                    .padding(.horizontal, AppTheme.Space.md)
            }
            .background { WatchDetailStage().ignoresSafeArea() }
    }
}

/// White-with-shadow search stage reached from the camera viewfinder.
struct AddWatchSearchView: View {
    @Binding var query: String
    var onSelectReference: (SampleWatchReference) -> Void
    var onBack: () -> Void
    var onManual: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
        VStack(spacing: 0) {
            HStack(spacing: AppTheme.Space.sm) {
                BareHeaderIconButton(
                    systemImage: "chevron.left",
                    accessibilityID: "add-watch-search-back",
                    accessibilityLabel: "Back to camera",
                    action: onBack
                )
                HStack(spacing: AppTheme.Space.xs) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.Color.textTertiary)
                    TextField("Search watches or ref...", text: $query)
                        .font(AppTheme.Typography.callout)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .accessibilityIdentifier("add-watch-search")
                }
                .padding(.horizontal, AppTheme.Space.sm)
                .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum)
                .watchSearchField()

                BareHeaderIconButton(
                    systemImage: "plus",
                    accessibilityID: "enter-manually",
                    accessibilityLabel: "Enter watch manually",
                    action: onManual
                )
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.sm)

            ScrollView {
                searchResults
                    .padding(.horizontal, AppTheme.Space.md)
                    .padding(.bottom, AppTheme.Space.lg)
            }
            .scrollIndicators(.hidden)
        }
            AccessibilityStageMarker(identifier: "add-watch-search-stage")
        }
        .watchScreenBackground()
    }

    private var matches: [SampleWatchReference] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return Array(WatchCatalog.references.prefix(12))
        }
        return WatchCatalog.search(trimmed)
    }

    @ViewBuilder
    private var searchResults: some View {
        if matches.isEmpty {
            Text("No catalog watches match that search.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, AppTheme.Space.md)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(Array(matches.enumerated()), id: \.element.id) { index, sample in
                    Button {
                        Haptics.selection()
                        onSelectReference(sample)
                    } label: {
                        catalogReferenceRow(sample, showsDivider: index < matches.count - 1)
                    }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityIdentifier("add-watch-catalog-\(sample.id)")
                    .accessibilityLabel(sample.displayName)
                }
            }
        }
    }

    private func catalogReferenceRow(_ sample: SampleWatchReference, showsDivider: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                WatchArtworkView(sample: sample, size: AppTheme.Layout.watchRowArtwork, presentation: .plain)
                VStack(alignment: .leading, spacing: 3) {
                    Text(WatchNameFormatting.displayTitle(brand: sample.brand, model: sample.model))
                        .font(AppTheme.Typography.watchRowTitle)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                    if !sample.referenceNumber.isEmpty {
                        Text(sample.referenceNumber)
                            .font(AppTheme.Typography.watchRowReference)
                            .monospacedDigit()
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                WatchListMoney(cents: sample.estimatedMarketValueCents, missing: WatchValueCopy.none)
            }
            .padding(.vertical, AppTheme.Layout.watchRowVerticalPadding)
            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum, alignment: .leading)
            .contentShape(Rectangle())

            if showsDivider {
                HairlineDivider()
                    .padding(.leading, AppTheme.Layout.watchRowArtwork + AppTheme.Space.sm)
            }
        }
    }
}


/// Camera-first Add Watch stage. Option 3 Halide HUD: full-bleed preview,
/// bare close / torch, centered reticle, white shutter, and one Search glyph.
struct AddWatchCaptureView: View {
    var onSample: (SampleWatchReference) -> Void
    /// The frame is `nil` for library photos, which have no reticle.
    var onPhoto: (Data, ReticleFrame?) -> Void
    var onError: () -> Void = {}
    var onSearch: () -> Void
    var onDismiss: () -> Void

    @AppStorage("hasUsedCameraSearch") private var hasUsedSearch = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var pickerTask: Task<Void, Never>?
    @State private var showPhotoPicker = false
    @State private var cameraAuthorized = false
    @State private var torchOn = false
    @State private var libraryThumbnail: UIImage?
    @State private var previewFrame: CGRect = .zero
    @State private var reticleRect: CGRect = .zero
    @State private var watchInFrame = false

    private var reticleFrame: ReticleFrame {
        ReticleFrame(
            preview: previewFrame.size,
            reticle: reticleRect.offsetBy(dx: -previewFrame.minX, dy: -previewFrame.minY)
        )
    }

    private var usesSimulatorCapture: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        !UIImagePickerController.isSourceTypeAvailable(.camera)
        #endif
    }

    var body: some View {
        ZStack {
            livePreview
                .ignoresSafeArea()

            bottomScrim
                .ignoresSafeArea(edges: .bottom)

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: AppTheme.Space.md)
                reticle
                Spacer(minLength: AppTheme.Space.md)
                shutterRow
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.top, AppTheme.Space.xs)
            .padding(.bottom, AppTheme.Space.xl)
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .onAppear(perform: prepareCamera)
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            pickerTask?.cancel()
            pickerTask = Task {
                defer {
                    pickerItem = nil
                    pickerTask = nil
                }
                guard let data = try? await newItem.loadTransferable(type: Data.self) else {
                    guard !Task.isCancelled else { return }
                    onError()
                    return
                }
                let maxPixels = Int(AppTheme.Layout.cameraLibraryThumb * 3)
                let thumb = await Task.detached(priority: .userInitiated) {
                    PhotoCache.thumbnail(from: data, maxPixels: maxPixels)
                }.value
                guard !Task.isCancelled else { return }
                libraryThumbnail = thumb
                onPhoto(data, nil)
            }
        }
        .onDisappear { pickerTask?.cancel() }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "add-watch-camera-stage")
        }
    }

    private var livePreview: some View {
        ZStack {
            Color.black
            if usesSimulatorCapture {
                Color.black
            } else if cameraAuthorized {
                CameraPreviewView(torchOn: torchOn, onWatchInFrame: { watchInFrame = $0 }) { data in
                    if let data {
                        onPhoto(data, reticleFrame)
                    } else {
                        onError()
                    }
                }
            } else {
                cameraDenied
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { previewFrame = $0 }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "add-watch-viewfinder")
        }
    }

    private var bottomScrim: some View {
        VStack {
            Spacer()
            LinearGradient(
                colors: [Color.black.opacity(0), Color.black.opacity(0.72)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: AppTheme.Layout.cameraHUDScrimHeight)
        }
        .allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack {
            CameraHUDIconButton(
                systemImage: "xmark",
                accessibilityID: "add-watch-close",
                accessibilityLabel: "Close",
                action: onDismiss
            )
            Spacer()
            CameraHUDIconButton(
                systemImage: torchOn ? "bolt.fill" : "bolt.slash",
                accessibilityID: "add-watch-torch",
                accessibilityLabel: torchOn ? "Turn flash off" : "Turn flash on",
                isActive: torchOn
            ) {
                torchOn.toggle()
            }
        }
    }

    private var reticle: some View {
        VStack(spacing: AppTheme.Space.sm) {
            RoundedRectangle(cornerRadius: AppTheme.Layout.cameraReticleRadius, style: .continuous)
                .stroke(watchInFrame ? AppTheme.Color.emerald : Color.white.opacity(0.42), lineWidth: AppTheme.Layout.cameraReticleStroke)
                .frame(width: AppTheme.Layout.cameraReticle, height: AppTheme.Layout.cameraReticle)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { reticleRect = $0 }
                .accessibilityHidden(true)
            Text(AddWatchFlow.cameraAlignCaption)
                .font(AppTheme.Typography.inter(size: 13, weight: .regular, relativeTo: .caption))
                .foregroundStyle(Color.white.opacity(0.62))
        }
    }

    private var cameraDenied: some View {
        VStack(spacing: AppTheme.Space.sm) {
            Text("Camera access is off")
                .font(AppTheme.Typography.headline)
                .foregroundStyle(.white)
            Text("Choose a photo from your library, or search the catalog.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppTheme.Space.lg)
        }
    }

    private var shutterRow: some View {
        HStack {
            Button {
                Haptics.lightImpact()
                showPhotoPicker = true
            } label: {
                libraryThumb
            }
            .buttonStyle(QuietButtonStyle())
            .accessibilityLabel("Choose from library")
            .accessibilityIdentifier("add-watch-library")

            Spacer()

            Button(action: fireShutter) {
                ZStack {
                    Circle()
                        .stroke(Color.white, lineWidth: 3.5)
                        .frame(width: AppTheme.Layout.cameraShutter, height: AppTheme.Layout.cameraShutter)
                    Circle()
                        .fill(Color.white)
                        .frame(
                            width: AppTheme.Layout.cameraShutterInner,
                            height: AppTheme.Layout.cameraShutterInner
                        )
                }
                .frame(width: AppTheme.TapTarget.button, height: AppTheme.TapTarget.button)
            }
            .buttonStyle(TactileButtonStyle())
            .accessibilityLabel("Capture watch")
            .accessibilityIdentifier("add-watch-shutter")

            Spacer()

            CameraHUDIconButton(
                systemImage: "magnifyingglass",
                accessibilityID: "add-watch-open-search",
                accessibilityLabel: "Search",
                glyphSize: AppTheme.Layout.cameraSearchGlyph
            ) {
                hasUsedSearch = true
                onSearch()
            }
            .overlay(alignment: .topTrailing) {
                if !hasUsedSearch { searchTip }
            }
        }
    }

    /// Shows until the collector opens search once.
    private var searchTip: some View {
        Text("Or search by name")
            .font(AppTheme.Typography.inter(size: 14, weight: .semibold, relativeTo: .subheadline))
            .foregroundStyle(.black)
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.vertical, AppTheme.Space.xs)
            .background(.white, in: Capsule())
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .offset(x: -16, y: 9)
            }
            .fixedSize()
            .offset(y: -48)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var libraryThumb: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.12))
            if let libraryThumbnail {
                Image(uiImage: libraryThumbnail)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
        }
        .frame(width: AppTheme.Layout.cameraLibraryThumb, height: AppTheme.Layout.cameraLibraryThumb)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(0.55), lineWidth: 1)
        }
        .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
        .contentShape(Rectangle())
    }

    private func fireShutter() {
        Haptics.mediumImpact()
        if usesSimulatorCapture {
            #if DEBUG
            if let photo = ScanFixture.launched?.photo { return onPhoto(photo, reticleFrame) }
            #endif
            // Only UI tests may stand in a catalog watch. Anyone else without a camera picks a photo.
            if LaunchConfiguration.isUITestMode {
                onSample(SampleWatchCatalog.rolexSubmariner)
            } else {
                showPhotoPicker = true
            }
            return
        }
        NotificationCenter.default.post(name: .timeboxCaptureWatchPhoto, object: nil)
    }

    private func prepareCamera() {
        guard !usesSimulatorCapture else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAuthorized = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { cameraAuthorized = granted }
            }
        default:
            cameraAuthorized = false
        }
    }
}

/// Bare white HUD glyph with a 44 pt hit target and no circular well.
private struct CameraHUDIconButton: View {
    let systemImage: String
    var accessibilityID: String
    var accessibilityLabel: String
    var glyphSize: CGFloat = AppTheme.Layout.cameraHUDGlyph
    var isActive: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: glyphSize, weight: .semibold))
                .foregroundStyle(Color.white.opacity(isActive ? 1 : 0.92))
                .offset(ButtonGlyph.opticalOffset(for: systemImage))
                .frame(width: AppTheme.TapTarget.minimum, height: AppTheme.TapTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityID)
    }
}

extension Notification.Name {
    static let timeboxCaptureWatchPhoto = Notification.Name("timeboxCaptureWatchPhoto")
}

/// Live camera preview for device capture. One session owns preview and stills.
struct CameraPreviewView: UIViewRepresentable {
    var torchOn: Bool = false
    var onWatchInFrame: ((Bool) -> Void)? = nil
    var onPhoto: ((Data?) -> Void)? = nil

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        context.coordinator.onPhoto = onPhoto
        context.coordinator.onWatchInFrame = onWatchInFrame
        context.coordinator.attach(to: view)
        context.coordinator.setTorch(torchOn)
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        context.coordinator.onPhoto = onPhoto
        context.coordinator.onWatchInFrame = onWatchInFrame
        context.coordinator.setTorch(torchOn)
    }

    static func dismantleUIView(_ uiView: PreviewView, coordinator: Coordinator) {
        coordinator.stop()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, AVCapturePhotoCaptureDelegate, AVCaptureVideoDataOutputSampleBufferDelegate {
        var onPhoto: ((Data?) -> Void)?
        var onWatchInFrame: ((Bool) -> Void)?
        private let session = AVCaptureSession()
        private let output = AVCapturePhotoOutput()
        private let videoOutput = AVCaptureVideoDataOutput()
        private let sessionQueue = DispatchQueue(label: "timebox.camera.session")
        private let visionQueue = DispatchQueue(label: "timebox.camera.vision")
        private var lastVisionAt = Date.distantPast
        private var lastInFrame: Bool?
        private var observer: NSObjectProtocol?
        private var device: AVCaptureDevice?
        private var lastTorchOn: Bool?
        private var isCapturing = false
        private var isStopped = false

        func attach(to view: PreviewView) {
            view.previewLayer.session = session
            view.previewLayer.videoGravity = .resizeAspectFill
            observer = NotificationCenter.default.addObserver(
                forName: .timeboxCaptureWatchPhoto,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.capture()
            }
            sessionQueue.async { [weak self, session, output] in
                guard let self, !self.isStopped else { return }
                session.beginConfiguration()
                session.sessionPreset = .photo
                if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                   let input = try? AVCaptureDeviceInput(device: device),
                   session.canAddInput(input) {
                    session.addInput(input)
                    self.device = device
                }
                if session.canAddOutput(output) {
                    session.addOutput(output)
                }
                videoOutput.alwaysDiscardsLateVideoFrames = true
                videoOutput.setSampleBufferDelegate(self, queue: visionQueue)
                if session.canAddOutput(videoOutput) {
                    session.addOutput(videoOutput)
                }
                session.commitConfiguration()
                if !session.isRunning {
                    session.startRunning()
                }
            }
        }

        func setTorch(_ on: Bool) {
            sessionQueue.async { [weak self] in
                guard let self, self.lastTorchOn != on, let device = self.device, device.hasTorch else { return }
                do {
                    try device.lockForConfiguration()
                    device.torchMode = on ? .on : .off
                    device.unlockForConfiguration()
                    self.lastTorchOn = on
                } catch {
                    return
                }
            }
        }

        func capture() {
            sessionQueue.async { [weak self, session, output] in
                guard let self, !self.isStopped, !self.isCapturing, session.isRunning else { return }
                self.isCapturing = true
                output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
            }
        }

        func stop() {
            onPhoto = nil
            if let observer {
                NotificationCenter.default.removeObserver(observer)
                self.observer = nil
            }
            sessionQueue.async { [weak self, session] in
                guard let self else { return }
                self.isStopped = true
                self.isCapturing = false
                if let device = self.device, device.hasTorch, self.lastTorchOn == true {
                    try? device.lockForConfiguration()
                    device.torchMode = .off
                    device.unlockForConfiguration()
                    self.lastTorchOn = false
                }
                if session.isRunning {
                    session.stopRunning()
                }
            }
        }

        func captureOutput(
            _ output: AVCaptureOutput,
            didOutput sampleBuffer: CMSampleBuffer,
            from connection: AVCaptureConnection
        ) {
            let now = Date()
            guard now.timeIntervalSince(lastVisionAt) >= 0.2 else { return }
            lastVisionAt = now
            guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let inFrame = WatchInFrame.detect(pixelBuffer: buffer)
            guard inFrame != lastInFrame else { return }
            lastInFrame = inFrame
            DispatchQueue.main.async { [weak self] in
                self?.onWatchInFrame?(inFrame)
            }
        }

        func photoOutput(
            _ output: AVCapturePhotoOutput,
            didFinishProcessingPhoto photo: AVCapturePhoto,
            error: Error?
        ) {
            let data = error == nil ? photo.fileDataRepresentation() : nil
            sessionQueue.async { [weak self] in
                guard let self, !self.isStopped else { return }
                self.isCapturing = false
                DispatchQueue.main.async {
                    self.onPhoto?(data)
                }
            }
        }
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

