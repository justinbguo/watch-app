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

    @Namespace private var scanPhotoNamespace

    @State private var stage: AddWatchStage = AddWatchFlow.initialStage
    @State private var identification: WatchIdentificationResult?
    @State private var pricingStep: ScanPricingStep = .identification
    @State private var hasPresentedPricePaywall = false
    /// Cropped and upright JPEG.
    @State private var photoData: Data?
    @State private var photo: PreparedWatchPhoto?
    @State private var caseback: PreparedWatchPhoto?
    @State private var capturingCaseback = false
    @State private var preparingPhoto = false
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
    @State private var importedPhoto: UIImage?
    @State private var importReturnStage: AddWatchStage = .camera
    @State private var usesCircularFrame = false
    @State private var isManualEntry = false
    @State private var showsManualDetails = false
    @State private var manualSelection: SampleWatchReference?
    @State private var showsDiscardManual = false

    private var stageContent: some View {
        Group {
            switch stage {
            case .url:
                AddWatchLinkView(
                    onPhoto: { data in openImportedPhoto(data) },
                    onSample: selectSample,
                    onBack: { move(to: .camera) },
                    onDismiss: close
                )
            case .adjustment:
                if let importedPhoto {
                    ScanPhotoAdjustmentView(original: importedPhoto, isCaseback: false, onCancel: {
                        appState.track("scan_photo_adjustment_cancelled", properties: ["side": "front"])
                        self.importedPhoto = nil
                        move(to: importReturnStage)
                    }, onUse: { data in
                        prepare(data, nil, true)
                    })
                    .disabled(preparingPhoto)
                }
            case .camera, .caseback:
                AddWatchCaptureView(
                    isCaseback: stage == .caseback,
                    isPreparing: preparingPhoto,
                    usesCircularFrame: $usesCircularFrame,
                    frontPhoto: photoData,
                    photoNamespace: scanPhotoNamespace,
                    onRetakeFront: retakeFront,
                    onSample: { sample in
                        if stage == .caseback { selectSample(sample) }
                        else { move(to: .caseback) }
                    },
                    onPhoto: prepare,
                    onError: {
                        capturingCaseback = stage == .caseback
                        show(.failure(.unreadablePhoto))
                    },
                    onSearch: {
                        appState.track("add_watch_source_selected", properties: ["source": "search"])
                        move(to: AddWatchFlow.stageAfterOpeningSearch())
                    },
                    onURL: {
                        appState.track("add_watch_source_selected", properties: ["source": "url"])
                        move(to: .url)
                    },
                    onManual: {
                        openManualConfirm()
                    },
                    onDismiss: isManualEntry ? closeManual : close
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
            case .question:
                ScrollView {
                    ScanQuestionCard(question: question, onAnswer: answer, onType: { showsTypedAnswer = true }, onPhotoOfBack: { showsBackCamera = true })
                        .padding(AppTheme.Space.lg)
                }
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .bottom) {
                    SecondaryButton(title: "Skip questions", accessibilityID: "scan-question-skip", action: skipQuestions).padding(AppTheme.Space.lg)
                }
                .safeAreaInset(edge: .top) {
                    HStack {
                        Spacer()
                        CloseIconButton(accessibilityID: "add-watch-close", action: close)
                    }
                    .padding(.horizontal, AppTheme.Space.md)
                }
                .background(AppTheme.Color.canvas.ignoresSafeArea())
            case .building:
                BuildingCollectionView(
                    sample: sampleID.flatMap { WatchCatalog.reference(id: $0) },
                    photoData: photoData,
                    casebackData: caseback?.jpeg,
                    photoNamespace: scanPhotoNamespace,
                    outcome: outcome,
                    onFinished: {
                        identifyingFinished = true
                        finishIdentifyingIfReady()
                    },
                    onCancel: {
                        appState.track("scan_reading_cancelled")
                        close()
                    }
                )
                .overlay(alignment: .topTrailing) {
                    CloseIconButton(accessibilityID: "add-watch-close", action: close)
                        .padding(AppTheme.Space.md)
                }
            case .prompt:
                ScanPromptView(
                    prompt: prompt ?? .unknown,
                    photoData: capturingCaseback ? caseback?.jpeg : photoData,
                    isCaseback: capturingCaseback,
                    onAction: act,
                    onUseAnyway: useAnyway,
                    onManual: openManualConfirm
                )
                .modifier(StageChrome(onClose: close))
            case .choose:
                ScanChooseView(
                    options: options,
                    brand: response?.traits.brand ?? "",
                    traits: response?.traits ?? ScanTraits(),
                    photoData: photoData,
                    onPick: pick,
                    onHelp: response?.canFollowUp == true ? askForHelp : nil
                ) {
                    appState.track("scan_options_rejected")
                    move(to: .search)
                }
                .modifier(StageChrome(onClose: close))
            case .pricing:
                ScanPriceSearchView(
                    result: scanResult,
                    photoData: photoData,
                    picture: picture,
                    namespace: scanPhotoNamespace,
                    onCancel: cancelPricing,
                    onClose: close
                )
            case .result:
                WatchScanResultView(
                    result: scanResult,
                    photoData: photoData,
                    casebackData: caseback?.jpeg,
                    photoNamespace: scanPhotoNamespace,
                    picture: picture,
                    pictureState: pictureState,
                    onRetryPicture: retryArtwork,
                    isPricing: isPricing,
                    showsPrice: pricingStep == .price,
                    requiresPriceAccess: !appState.entitlementState.grantsPaidAccess,
                    continueTitle: pricingStep.offersPriceLookup ? "Find the price" : pricingStep == .saveOnly ? "Continue without a price" : "Continue",
                    onRetryPrice: canRetryPrice ? retryPricing : nil,
                    onSaveWithoutPrice: pricingStep == .paywallDismissed ? openOwnership : nil,
                    priceIssue: identification?.scan.map { appState.priceIssue(for: $0.ticket) } ?? nil,
                    onReference: identification?.scan?.modelID == nil ? nil : openReference,
                    onReport: pricingStep != .price || identification?.scan == nil ? nil : { showsReport = true },
                    onFix: identification?.scan?.modelID == nil ? nil : rejectAnswer,
                    onClose: close,
                    onInspect: { appState.track("scan_detail_opened", properties: ["section": $0]) },
                    onContinue: continueFromResult
                )
            case .confirm:
                if isManualEntry && !showsManualDetails {
                    ManualWatchEntryView(
                        brand: $brand, model: $model, reference: $reference,
                        photoData: $photoData, selection: $manualSelection,
                        onBack: { move(to: .camera) }, onClose: closeManual,
                        onContinue: continueManual
                    )
                } else {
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
                        onClose: isManualEntry ? closeManual : close,
                        onEditIdentity: isManualEntry ? { showsManualDetails = false } : nil,
                        onBack: isManualEntry ? nil : {
                            appState.track("scan_ownership_back")
                            move(to: .result)
                        },
                        onConfirm: save
                    )
                }
            case .saved:
                WatchSavedView(
                    brand: brand,
                    model: model,
                    reference: reference,
                    slug: confirmed?.catalogID,
                    picture: picture,
                    photoData: photoData,
                    collectionTotalCents: appState.valuations.isEmpty || appState.locksMarketPrices ? nil : appState.collectionValueCents,
                    watchCount: appState.watches.count,
                    namespace: scanPhotoNamespace,
                    anotherTitle: isManualEntry ? "Add another by hand" : "Scan another",
                    onDone: close,
                    onScanAnother: {
                        let wasManual = isManualEntry
                        resetForAnotherScan()
                        if wasManual { openManualConfirm() }
                    }
                )
            }
        }
    }

    var body: some View {
        stageContent
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: reduceMotion), value: stage)
        .customPopup(isPresented: $showsDiscardManual, style: .card, accessibilityID: "manual-discard-popup", showsCloseButton: false) {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                Text("Leave this watch unfinished?")
                    .font(AppTheme.Typography.title3)
                Text("Your details haven’t been saved to your collection yet.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                PrimaryButton(title: "Keep editing", accessibilityID: "manual-keep-editing") { showsDiscardManual = false }
                TextLinkButton(title: "Discard watch", tint: AppTheme.Color.negative, accessibilityID: "manual-discard") {
                    appState.track("manual_watch_discarded")
                    showsDiscardManual = false
                    close()
                }
                .frame(maxWidth: .infinity)
            }
            .padding(AppTheme.Space.lg)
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
        .onDisappear {
            work?.cancel()
            if stage == .pricing, let ticket = identification?.scan?.ticket { appState.cancelPriceRequest(ticket) }
        }
        .onChange(of: appState.paywallPlacement) { old, new in
            guard pricingStep == .paywall, old == .scanPrice, new == nil else { return }
            pricingStep = .afterPaywall(didUnlock: appState.scanPricePaywallUnlocked && appState.entitlementState.grantsPaidAccess)
            if pricingStep == .price { startPricing() }
            else { appState.track("scan_price_skipped") }
        }
        .onChange(of: foundPrice) { _, price in
            guard pricingStep == .price, identification?.scan != nil else { return }
            identification = identification?.withoutPrice().priced(price)
            if identification?.scan?.reference == nil { identification?.scan?.scanEstimate = price }
        }
        .onChange(of: isPricing) { _, pending in
            guard stage == .pricing, !pending else { return }
            finishPricing()
        }
        .onChange(of: stage) { _, newStage in
            onStageChange(newStage)
            // A fast response can finish before SwiftUI observes the pending state.
            if newStage == .pricing, stage == .pricing, !isPricing { finishPricing() }
        }
    }

    private var picked: SampleWatchReference? { sampleID.flatMap { WatchCatalog.reference(id: $0) } }

    private var scanResult: WatchScanResultModel {
        WatchScanCatalog.result(from: identification ?? .manual, sample: picked)
    }

    private var canRetryPrice: Bool {
        identification?.scan != nil && appState.entitlementState.grantsPaidAccess &&
            (pricingStep == .saveOnly || (pricingStep == .price && foundPrice == nil))
    }

    private func move(to next: AddWatchStage) {
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion)) {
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
        if let ticket = identification?.scan?.ticket, stage == .pricing { appState.cancelPriceRequest(ticket) }
        work?.cancel()
        work = nil
        sampleID = nil
        photoData = nil
        photo = nil
        caseback = nil
        capturingCaseback = false
        preparingPhoto = false
        response = nil
        prompt = nil
        question = nil
        answers = []
        backPhoto = nil
        identification = nil
        pricingStep = .identification
        hasPresentedPricePaywall = false
        identifyingFinished = false
        isManualEntry = false
        showsManualDetails = false
        manualSelection = nil
    }

    private func accept(_ result: WatchIdentificationResult) {
        identification = result.scan == nil ? result : result.identificationOnly()
        pricingStep = result.scan == nil ? .price : .identification
        brand = result.brand
        model = result.model
        reference = result.referenceNumber
        // A scan's price can still change with the version, so it is never copied into the typed value.
        estimatedValue = result.scan == nil ? result.estimatedMarketValueCents.map { String($0 / 100) } ?? "" : ""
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

    private var foundPrice: ScanEstimate? {
        pricingStep == .price ? identification?.scan.flatMap { $0.price(appState.price) } : nil
    }

    private func continueFromResult() {
        guard pictureState == .ready else { return }
        guard pricingStep.offersPriceLookup else {
            openOwnership()
            return
        }
        appState.track("scan_price_requested")
        // Reopening is explicit; a rejected cached plan must not bypass the paywall again.
        if pricingStep == .paywallDismissed {
            presentPricePaywall()
            return
        }
        pricingStep = .afterRequest(hasPaidAccess: appState.entitlementState.grantsPaidAccess)
        if pricingStep == .paywall {
            presentPricePaywall()
        } else { startPricing() }
    }

    private func openOwnership() {
        guard pictureState == .ready else { return }
        appState.track("scan_save_selected", properties: ["priced": String(pricingStep == .price)])
        move(to: AddWatchFlow.stageAfterResult())
    }

    private func presentPricePaywall() {
        pricingStep = .paywall
        hasPresentedPricePaywall = true
        identification = identification?.identificationOnly()
        move(to: .result)
        let context = identification.map { ScanPaywallContext(identification: $0, photoData: photoData) }
        appState.presentPaywall(.scanPrice, scanContext: context)
    }

    private func startPricing() {
        guard appState.entitlementState.grantsPaidAccess else { return }
        if let scan = identification?.scan {
            appState.requestPrice(scan.ticket)
            identification = identification?.withoutPrice().priced(foundPrice)
            if isPricing {
                appState.track("scan_price_search_viewed")
                move(to: .pricing)
            } else { finishPricing() }
        }
    }

    private func finishPricing() {
        guard pricingStep == .price else { return }
        // A cached or tester-only plan can disagree with the server. Offer access rather than a dead end.
        // After a fresh purchase/restore, retain the error and retry path while its webhook catches up.
        if let ticket = identification?.scan?.ticket,
           appState.priceIssue(for: ticket) == .access, !hasPresentedPricePaywall {
            appState.track("scan_price_access_paywall")
            presentPricePaywall()
            return
        }
        identification = identification?.withoutPrice().priced(foundPrice)
        if identification?.scan?.reference == nil { identification?.scan?.scanEstimate = foundPrice }
        appState.track("scan_price_result_viewed", properties: ["has_price": String(foundPrice != nil)])
        move(to: .result)
    }

    private func cancelPricing() {
        // Drop the save ticket before cancellation publishes its completion.
        pricingStep = .saveOnly
        if let ticket = identification?.scan?.ticket { appState.cancelPriceRequest(ticket) }
        identification = identification?.identificationOnly()
        appState.track("scan_price_search_cancelled")
        move(to: .result)
    }

    private func retryPricing() {
        guard appState.entitlementState.grantsPaidAccess else { return }
        pricingStep = .price
        appState.track("scan_price_retried")
        startPricing()
    }

    private var isRenamed: Bool { identification?.isRenamed(brand: brand, model: model) ?? false }

    /// The answer the Confirm page shows. A new name drops the price found for the old one.
    private var confirmed: WatchIdentificationResult? { isRenamed ? identification?.withoutPrice() : identification }

    private var isPricing: Bool {
        guard !isRenamed, let scan = identification?.scan else { return false }
        return appState.isPricing(scan.ticket)
    }

    /// `nil` when the person typed the value or changed the name, so a late price cannot replace what they meant.
    private var priceToSave: WatchPrice? {
        guard pricingStep == .price, foundPrice != nil, !isRenamed, let scan = identification?.scan else { return nil }
        if identification?.estimatedMarketValueCents == nil, CurrencyMath.cents(fromDollarString: estimatedValue) != nil { return nil }
        return WatchPrice(ticket: scan.ticket, sources: scan.sources, pricedOn: scan.pricedOn, hasOtherColors: scan.hasOtherColors)
    }

    private var picture: WatchPicture? {
        if isManualEntry {
            if photoData != nil { return .unavailable }
            guard let selected = ManualWatchEntry.selection(manualSelection, matchesBrand: brand, model: model, reference: reference) else { return .unavailable }
            return selected.picture ?? WatchCatalog.exactArtworkID(for: selected).map { WatchPicture(bundledID: $0) } ?? .unavailable
        }
        if let picked { return isRenamed ? nil : picked.picture }
        return ConfirmWatchPresentation.resolvedPicture(
            identification: identification,
            brand: brand,
            model: model,
            lookup: appState.picture(for:)
        )
    }

    private var pictureState: ScanPictureState {
        guard let scan = identification?.scan else { return .ready }
        return appState.pictureState(for: scan)
    }

    private func retryArtwork() {
        appState.track("scan_picture_retried")
        requestArtwork()
    }

    private var outcome: ScanInspectionOutcome? {
        if let sampleID, identification != nil {
            return WatchCatalog.reference(id: sampleID).map { .catalog($0) } ?? .noMatch
        }
        if let picture, identification?.scan != nil { return .scanned(picture, photo: photoData) }
        return prompt == nil && response == nil ? nil : .noMatch
    }

    private func openImportedPhoto(_ data: Data) {
        importReturnStage = stage
        work?.cancel()
        work = Task {
            let image = await Task.detached(priority: .userInitiated) {
                PhotoCache.thumbnail(from: data, maxPixels: 2048)
            }.value
            guard !Task.isCancelled else { return }
            guard let image else { return show(.failure(.unreadablePhoto)) }
            importedPhoto = image
            appState.track("scan_photo_adjustment_opened", properties: ["side": "front"])
            move(to: .adjustment)
        }
    }

    private func prepare(_ data: Data, _ reticle: ReticleFrame?, _ preservesCrop: Bool) {
        guard (stage == .camera || stage == .caseback || stage == .adjustment), !preparingPhoto else { return }
        let isBack = stage == .caseback
        if !isBack { clearScan() }
        capturingCaseback = isBack
        preparingPhoto = true
        work = Task {
            let started = ContinuousClock.now
            let prepared = await WatchPhotoPreparer.prepare(data, reticle: reticle, isCaseback: isBack, preservesCrop: preservesCrop)
            guard !Task.isCancelled else { return }
            preparingPhoto = false
            appState.notePrepareMs(Int((ContinuousClock.now - started) / .milliseconds(1)))
            guard let prepared else { return show(.failure(.unreadablePhoto)) }
            if isBack { caseback = prepared }
            else {
                photo = prepared
                photoData = prepared.jpeg
            }
            appState.track("scan_photo_captured", properties: ["side": isBack ? "caseback" : "front"])
            if let problem = prepared.problem {
                appState.track("scan_photo_warning", properties: ["problem": problem.rawValue, "side": isBack ? "caseback" : "front"])
                return show(.photo(problem))
            }
            rescan()
        }
    }

    private func retakeFront() {
        appState.track("scan_front_retaken")
        clearScan()
        move(to: .camera)
    }

    private func scan(_ photo: PreparedWatchPhoto) async {
        do {
            guard let caseback else { return move(to: .caseback) }
            var answer = try await appState.scan(photo, caseback: caseback)
            guard !Task.isCancelled else { return }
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
            if question == nil { requestArtwork() }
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
            let prepared = await WatchPhotoPreparer.prepare(data, reticle: nil, isCaseback: true)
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
        requestArtwork()
        moveToAnswer()
    }

    /// Artwork remains independent of paid pricing.
    private func requestArtwork() {
        guard let scan = identification?.scan else { return }
        appState.requestPicture(scan.picture)

    }

    private func rescan() {
        guard let photo else { return move(to: .camera) }
        work?.cancel()
        prompt = nil
        guard caseback != nil else {
            appState.track("scan_caseback_requested")
            return move(to: .caseback)
        }
        response = nil
        question = nil
        answers = []
        backPhoto = nil
        identifyingFinished = false
        move(to: AddWatchFlow.stageAfterCapture())
        work = Task { await scan(photo) }
    }

    /// Photo warnings are resolved before any upload starts.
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
            if capturingCaseback {
                caseback = nil
                prompt = nil
                move(to: .caseback)
            } else { retakeFront() }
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
        requestArtwork()
        move(to: .result)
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
        if pricingStep == .price {
            startPricing()
        }
    }

    private func openManualConfirm() {
        appState.track("add_watch_source_selected", properties: ["source": "manual"])
        if !isManualEntry {
            // Preserve a captured front, but cancel any scan that could overwrite the draft.
            let capturedPhoto = photoData
            clearScan()
            photoData = capturedPhoto
            accept(.manual)
            purchasePrice = ""
            isManualEntry = true
            appState.track("manual_watch_started")
        }
        move(to: .confirm)
    }

    private func continueManual() {
        guard ManualWatchEntry.canContinue(brand: brand, model: model) else { return }
        brand = ManualWatchEntry.trimmed(brand)
        model = ManualWatchEntry.trimmed(model)
        reference = ManualWatchEntry.trimmed(reference)
        identification = ManualWatchEntry.identification(brand: brand, model: model, reference: reference, selected: manualSelection)
        showsManualDetails = true
        let usedSuggestion = ManualWatchEntry.selection(manualSelection, matchesBrand: brand, model: model, reference: reference) != nil
        appState.track("manual_watch_details_opened", properties: ["suggested": String(usedSuggestion)])
    }

    private func closeManual() {
        if !brand.isEmpty || !model.isEmpty || !reference.isEmpty || photoData != nil || !purchasePrice.isEmpty || !notes.isEmpty {
            showsDiscardManual = true
        } else { close() }
    }

    private func finishIdentifyingIfReady() {
        guard identifyingFinished, stage == .building else { return }
        if question != nil { move(to: .question) } else { moveToAnswer() }
    }

    private func moveToAnswer() {
        if question != nil { move(to: .question) }
        else if prompt != nil {
            move(to: .prompt)
        } else if !options.isEmpty {
            move(to: .choose)
        } else if identification != nil {
            move(to: AddWatchFlow.stageAfterIdentification())
        }
    }

    private func save() {
        guard stage == .confirm else { return }
        errorMessage = nil
        if isManualEntry {
            guard ManualWatchEntry.canContinue(brand: brand, model: model) else {
                showsManualDetails = false
                return
            }
            if let issue = ManualWatchEntry.amountError(purchasePrice, label: "purchase price")
                ?? ManualWatchEntry.amountError(estimatedValue, label: "value") {
                errorMessage = issue
                return
            }
        }
        guard appState.canAddWatch else {
            close()
            appState.presentPaywall(.featureGate)
            return
        }
        var photoPath: String?
        if let photoData {
            do { photoPath = try appState.savePhoto(photoData, watchID: UUID()) }
            catch {
                errorMessage = "Your photo couldn’t be saved. Please try again."
                return
            }
        }
        let draft = WatchDraft(
            brand: brand.isEmpty ? "Unknown" : brand,
            model: model.isEmpty ? "Watch" : model,
            reference: reference,
            costCents: isManualEntry ? ManualWatchEntry.amountCents(purchasePrice) : CurrencyMath.cents(fromDollarString: purchasePrice),
            identificationStatus: identification?.confidence == 0 ? .manual : .identified,
            // A scan is sure of the model, not of a reference, so it stores no score.
            identificationConfidence: identification?.scan == nil ? identification?.confidence : nil,
            artworkStyle: identification?.artworkStyle ?? .generic,
            photoPath: photoPath,
            // A saved value is never replaced, so a version still being priced is saved without one and fills in later.
            estimatedMarketValueCents: isManualEntry ? ManualWatchEntry.amountCents(estimatedValue) : isPricing ? nil : ConfirmWatchPresentation.watchValueCents(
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
            if isManualEntry {
                appState.track("manual_watch_saved", properties: ["has_photo": String(photoData != nil), "has_value": String(draft.estimatedMarketValueCents != nil)])
            }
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


/// Bottom tray for pasting a watch listing or image URL.
private struct AddWatchLinkView: View {
    var onPhoto: (Data) -> Void
    var onSample: (SampleWatchReference) -> Void
    var onBack: () -> Void
    var onDismiss: () -> Void

    @EnvironmentObject private var appState: AppState

    @State private var urlText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var importTask: Task<Void, Never>?
    @FocusState private var fieldFocused: Bool

    private var trimmed: String {
        urlText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(spacing: 0) {
                BareHeaderIconButton(
                    systemImage: "chevron.left",
                    accessibilityID: "add-watch-url-back",
                    accessibilityLabel: "Back",
                    action: onBack
                )
                .padding(.leading, -AppTheme.Space.sm)
                Text("Paste a link")
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                CloseIconButton(accessibilityID: "add-watch-close", action: onDismiss)
                    .padding(.trailing, -AppTheme.Space.sm)
            }

            TrayBox {
                HStack(spacing: AppTheme.Space.sm) {
                    VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                        Text("Listing or photo link")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                        TextField("https://", text: $urlText)
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.go)
                            .focused($fieldFocused)
                            .onSubmit(submit)
                            .accessibilityLabel("Listing or photo link")
                            .accessibilityIdentifier("add-watch-url-field")
                    }
                    if urlText.isEmpty {
                        Button(action: paste) {
                            Text("Paste")
                                .font(AppTheme.Typography.inter(size: 15, weight: .semibold, relativeTo: .subheadline))
                                .foregroundStyle(AppTheme.Color.accent)
                                .frame(minWidth: AppTheme.TapTarget.minimum, minHeight: AppTheme.TapTarget.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(QuietButtonStyle())
                        .accessibilityIdentifier("add-watch-url-paste")
                    } else {
                        BareHeaderIconButton(
                            systemImage: "xmark",
                            accessibilityID: "add-watch-url-clear",
                            accessibilityLabel: "Clear link",
                            foreground: AppTheme.Color.textSecondary,
                            glyphSize: 13
                        ) {
                            urlText = ""
                            fieldFocused = true
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { fieldFocused = true }

            if let errorMessage {
                TrayError(message: errorMessage, accessibilityID: "add-watch-url-error")
            }

            PrimaryButton(
                title: "Find watch",
                accessibilityID: "add-watch-url-continue",
                isEnabled: !trimmed.isEmpty,
                isLoading: isLoading,
                action: submit
            )
            .padding(.vertical, AppTheme.Space.xs)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.md)
        .onChange(of: urlText) { _, _ in errorMessage = nil }
        .onAppear { fieldFocused = true }
        .onDisappear { importTask?.cancel() }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "add-watch-url-stage")
        }
    }

    private func paste() {
        Haptics.lightImpact()
        guard let pasted = UIPasteboard.general.string else { return }
        urlText = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func submit() {
        guard !isLoading else { return }
        errorMessage = nil
        guard let url = WatchLinkImporter.normalize(trimmed) else {
            errorMessage = WatchLinkImportError.invalidURL.errorDescription
            return
        }
        isLoading = true
        appState.track("add_watch_link_requested")
        importTask?.cancel()
        importTask = Task {
            defer {
                isLoading = false
                importTask = nil
            }
            do {
                let result = try await WatchLinkImporter().importLink(url)
                guard !Task.isCancelled else { return }
                switch result {
                case .photo(let data):
                    appState.track("add_watch_link_resolved", properties: ["result": "photo"])
                    onPhoto(data)
                case .catalog(let sample):
                    appState.track("add_watch_link_resolved", properties: ["result": "catalog"])
                    onSample(sample)
                }
            } catch {
                guard !Task.isCancelled else { return }
                appState.track("add_watch_link_failed")
                errorMessage = (error as? LocalizedError)?.errorDescription ?? WatchLinkImportError.noWatchFound.errorDescription
            }
        }
    }
}

/// Camera-first Add Watch stage. Option 3 Halide HUD: full-bleed preview,
/// bare close / torch, centered reticle, white shutter, and one Search glyph.
struct AddWatchCaptureView: View {
    var isCaseback = false
    var isPreparing = false
    @Binding var usesCircularFrame: Bool
    var frontPhoto: Data? = nil
    var photoNamespace: Namespace.ID? = nil
    var onRetakeFront: () -> Void = {}
    var onSample: (SampleWatchReference) -> Void
    /// Adjusted library crops bypass automatic subject cropping.
    var onPhoto: (Data, ReticleFrame?, Bool) -> Void
    var onError: () -> Void = {}
    var onSearch: () -> Void
    var onURL: () -> Void
    var onManual: () -> Void
    var onDismiss: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var appState: AppState

    private var reticleSize: CGFloat {
        AppTheme.Layout.cameraReticle * (dynamicTypeSize.isAccessibilitySize ? 2.0 / 3.0 : 1)
    }

    @State private var pickerItem: PhotosPickerItem?
    @State private var pickerTask: Task<Void, Never>?
    @State private var showPhotoPicker = false
    @State private var cameraAuthorized = false
    @State private var torchOn = false
    @State private var testPreview: UIImage?
    @State private var previewFrame: CGRect = .zero
    @State private var reticleRect: CGRect = .zero
    @State private var framing: ScanFraming = .searching
    @State private var adjustmentPhoto: UIImage?
    @State private var loadingLibrary = false
    @State private var didConfirmFraming = false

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
        Group {
            if let adjustmentPhoto {
                ScanPhotoAdjustmentView(original: adjustmentPhoto, isCaseback: isCaseback, onCancel: {
                    appState.track("scan_photo_adjustment_cancelled", properties: ["side": isCaseback ? "caseback" : "front"])
                    self.adjustmentPhoto = nil
                }, onUse: { jpeg in
                    self.adjustmentPhoto = nil
                    onPhoto(jpeg, nil, true)
                })
            } else { camera }
        }
        .preferredColorScheme(.dark)
    }

    private var camera: some View {
        ZStack {
            livePreview
                .ignoresSafeArea()

            ScanViewfinderShade(
                cutout: reticleRect.offsetBy(dx: -previewFrame.minX, dy: -previewFrame.minY),
                roundness: usesCircularFrame ? 1 : 0
            )
                .fill(.black.opacity(0.32), style: FillStyle(eoFill: true))
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .animation(reduceMotion ? nil : AppTheme.Motion.morph, value: usesCircularFrame)

            bottomScrim
                .ignoresSafeArea(edges: .bottom)

            // Frame the full camera viewport, independently of the safe-area HUD.
            GeometryReader { viewport in
                Group {
                    if cameraUnavailable { cameraDenied } else { reticle }
                }
                .position(x: viewport.size.width / 2, y: viewport.size.height / 2)
            }
            .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                if isCaseback, let frontPhoto {
                    HStack(spacing: AppTheme.Space.sm) {
                        ScanCapturedPhoto(data: frontPhoto, size: 48, namespace: photoNamespace)
                        Label("Front captured", systemImage: "checkmark")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(.white)
                            .accessibilityIdentifier("scan-front-captured")
                        Spacer()
                    }
                    .padding(.top, AppTheme.Space.sm)
                    .transition(.opacity)
                }
                if dynamicTypeSize.isAccessibilitySize && !cameraUnavailable {
                    ScrollView {
                        captureInstructions
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, AppTheme.Space.xs)
                    }
                    .scrollIndicators(.hidden)
                    .frame(maxHeight: AppTheme.Layout.cameraAccessibleGuidanceHeight)
                }
                Spacer(minLength: AppTheme.Space.md)
                if !dynamicTypeSize.isAccessibilitySize && !cameraUnavailable {
                    captureInstructions
                }
                ProgressView()
                    .tint(.white)
                    .frame(height: AppTheme.Space.lg)
                    .accessibilityLabel("Preparing photo")
                    .opacity(isPreparing || loadingLibrary ? 1 : 0)
                    .accessibilityHidden(!isPreparing && !loadingLibrary)
                captureControls
                    .disabled(isPreparing || loadingLibrary)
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
                loadingLibrary = true
                defer {
                    loadingLibrary = false
                    pickerItem = nil
                    pickerTask = nil
                }
                guard let data = try? await newItem.loadTransferable(type: Data.self) else {
                    guard !Task.isCancelled else { return }
                    onError()
                    return
                }
                await openAdjustment(data)

            }
        }
        .onChange(of: isCaseback) { _, _ in
            framing = .searching
            didConfirmFraming = false
        }
        .onChange(of: framing) { _, value in
            if value == .ready, !didConfirmFraming {
                didConfirmFraming = true
                Haptics.selection()
                appState.track("scan_framing_ready", properties: ["side": isCaseback ? "caseback" : "front"])
            }
        }
        .onDisappear { pickerTask?.cancel() }
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: isCaseback ? "add-watch-caseback-stage" : "add-watch-camera-stage")
        }
    }

    private var livePreview: some View {
        ZStack {
            Color.black
            if usesSimulatorCapture && !cameraUnavailable {
                if let testPreview {
                    GeometryReader { proxy in
                        Image(uiImage: testPreview).resizable().scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .clipped()
                    }
                } else { Color.black }
            } else if cameraAuthorized {
                CameraPreviewView(torchOn: torchOn, framingFrame: reticleFrame, onFraming: { framing = $0 }) { data in
                    if let data {
                        onPhoto(data, reticleFrame, false)
                    } else {
                        onError()
                    }
                }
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
            Text("\(Text(isCaseback ? "Caseback" : "Front of watch").font(AppTheme.Typography.callout))\n\(Text(isCaseback ? "2 of 2" : "1 of 2").font(AppTheme.Typography.caption))")
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineSpacing(AppTheme.Space.xxs)
                .accessibilityLabel(isCaseback ? "2 of 2 · Caseback" : "1 of 2 · Front")
                .accessibilityIdentifier("scan-photo-step")
            Spacer()
            CameraHUDIconButton(
                systemImage: torchOn ? "bolt.fill" : "bolt.slash",
                accessibilityID: "add-watch-torch",
                accessibilityLabel: torchOn ? "Turn flash off" : "Turn flash on",
                isActive: torchOn
            ) {
                torchOn.toggle()
            }
            .disabled(cameraUnavailable)
        }
    }

    private var reticle: some View {
        Button {
            Haptics.selection()
            usesCircularFrame.toggle()
            appState.track("scan_frame_changed", properties: [
                "shape": usesCircularFrame ? "circle" : "square",
                "side": isCaseback ? "caseback" : "front"
            ])
        } label: {
            ScanReticleShape(roundness: usesCircularFrame ? 1 : 0)
                .stroke(frameColor, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .scaleEffect(framing == .ready ? 0.97 : 1)
            .frame(width: reticleSize, height: reticleSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .disabled(isPreparing || loadingLibrary)
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.snappy, reduceMotion: reduceMotion), value: framing)
        .animation(reduceMotion ? nil : AppTheme.Motion.morph, value: usesCircularFrame)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { reticleRect = $0 }
        .accessibilityLabel("Watch framing guide")
        .accessibilityValue(usesCircularFrame ? "Circle" : "Square")
        .accessibilityHint(usesCircularFrame ? "Double-tap to use a square frame" : "Double-tap to use a circular frame")
        .accessibilityIdentifier("add-watch-reticle")
    }

    private var frameColor: Color {
        framing == .ready ? AppTheme.Color.emerald : Color.white.opacity(0.85)
    }

    private var captureInstructions: some View {
        VStack(spacing: AppTheme.Space.sm) {
            Text(framing == .searching ? (isCaseback ? "Now, the caseback" : AddWatchFlow.cameraAlignCaption) : framing.caption)
                .font(AppTheme.Typography.title3)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(isCaseback ? "Its markings help identify the reference." : "Next, we’ll photograph the caseback.")
                .font(AppTheme.Typography.caption)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var cameraDenied: some View {
        VStack(spacing: AppTheme.Space.sm) {
            Text("Camera access is off")
                .font(AppTheme.Typography.headline)
                .foregroundStyle(.white)
            Text(isCaseback ? "Use Photos below to choose the caseback, or retake the front." : "Use Photos below, or add your watch with Link, Search or Add by hand.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppTheme.Space.lg)
        }
    }

    private var cameraUnavailable: Bool {
        #if DEBUG
        if LaunchConfiguration.isUITestMode, LaunchConfiguration.arguments.contains("-UITestCameraDenied") { return true }
        #endif
        return !usesSimulatorCapture && !cameraAuthorized
    }

    private var captureControls: some View {
        VStack(spacing: AppTheme.Space.xl) {
            Button(action: fireShutter) {
                ZStack {
                    Circle()
                        .stroke(Color.white, lineWidth: 3.5)
                        .frame(width: AppTheme.Layout.cameraShutter, height: AppTheme.Layout.cameraShutter)
                    Circle()
                        .fill(Color.white)
                        .frame(width: AppTheme.Layout.cameraShutterInner, height: AppTheme.Layout.cameraShutterInner)
                }
                .frame(width: AppTheme.Layout.cameraShutter, height: AppTheme.Layout.cameraShutter)
                .contentShape(Circle())
            }
            .buttonStyle(TactileButtonStyle())
            .disabled(cameraUnavailable)
            .opacity(cameraUnavailable ? 0.4 : 1)
            .accessibilityLabel(isCaseback ? "Capture caseback" : "Capture watch")
            .accessibilityIdentifier("add-watch-shutter")

            if dynamicTypeSize.isAccessibilitySize && !isCaseback {
                LazyVGrid(columns: [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)], alignment: .center, spacing: AppTheme.Space.md) {
                    sourceActions
                }
            } else {
                HStack(alignment: .top, spacing: AppTheme.Space.xxs) {
                    sourceActions
                }
            }
        }
    }

    @ViewBuilder
    private var sourceActions: some View {
        if !isCaseback {
            sourceAction("Link", symbol: "link", id: "add-watch-source-url", action: onURL)
        }
        sourceAction("Photos", symbol: "photo", id: "add-watch-library", action: openLibrary)
        if isCaseback {
            sourceAction("Retake front", symbol: "arrow.uturn.backward", id: "scan-retake-front", action: onRetakeFront)
        } else {
            sourceAction("Search", symbol: "magnifyingglass", id: "add-watch-open-search", action: onSearch)
            sourceAction("Add by hand", symbol: "pencil", id: "add-watch-manual", action: onManual)
        }
    }

    private var sourceActionLayout: AnyLayout {
        if dynamicTypeSize.isAccessibilitySize {
            AnyLayout(HStackLayout(alignment: .center, spacing: AppTheme.Space.xs))
        } else {
            AnyLayout(VStackLayout(spacing: AppTheme.Space.xs))
        }
    }

    private func sourceAction(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.lightImpact()
            action()
        } label: {
            sourceActionLayout {
                Image(systemName: symbol)
                    .font(.system(size: AppTheme.Layout.cameraSearchGlyph, weight: .regular))
                    .offset(ButtonGlyph.opticalOffset(for: symbol))
                    .frame(width: AppTheme.Space.xl, height: AppTheme.Space.xl)
                Text(title)
                    .font(AppTheme.Typography.caption)
                    .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.minimum, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
    }

    private func openLibrary() {
        if !isCaseback { appState.track("add_watch_source_selected", properties: ["source": "gallery"]) }
        #if DEBUG
        if LaunchConfiguration.isUITestMode, LaunchConfiguration.arguments.contains("-UITestPhotoAdjustment"),
           let data = ScanFixture(name: .sure).photo {
            pickerTask = Task { await openAdjustment(data) }
            return
        }
        #endif
        showPhotoPicker = true
    }

    @MainActor
    private func openAdjustment(_ data: Data) async {
        let image = await Task.detached(priority: .userInitiated) {
            PhotoCache.thumbnail(from: data, maxPixels: 2048)
        }.value
        guard !Task.isCancelled else { return }
        guard let image else { onError(); return }
        torchOn = false
        adjustmentPhoto = image
        appState.track("scan_photo_adjustment_opened", properties: ["side": isCaseback ? "caseback" : "front"])
    }

    private func fireShutter() {
        if !isCaseback { appState.track("add_watch_source_selected", properties: ["source": "camera"]) }
        Haptics.mediumImpact()
        if usesSimulatorCapture {
            #if DEBUG
            if let fixture = ScanFixture.launched, let photo = (isCaseback ? ScanFixture(name: fixture.name == .casebackGlare ? .glare : .sure).photo : fixture.photo) {
                return onPhoto(photo, reticleFrame, false)
            }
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
        #if DEBUG
        if testPreview == nil, LaunchConfiguration.isUITestMode,
           LaunchConfiguration.arguments.contains("-UITestPhotoAdjustment"), let data = ScanFixture(name: .sure).photo {
            testPreview = PhotoCache.image(from: data)
        }
        #endif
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
struct CameraHUDIconButton: View {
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
    var framingFrame: ReticleFrame? = nil
    var onFraming: ((ScanFraming) -> Void)? = nil
    var onPhoto: ((Data?) -> Void)? = nil

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        context.coordinator.onPhoto = onPhoto
        context.coordinator.onWatchInFrame = onWatchInFrame
        context.coordinator.onFraming = onFraming
        context.coordinator.updateFramingFrame(framingFrame)
        context.coordinator.attach(to: view)
        context.coordinator.setTorch(torchOn)
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        context.coordinator.onPhoto = onPhoto
        context.coordinator.onWatchInFrame = onWatchInFrame
        context.coordinator.onFraming = onFraming
        context.coordinator.updateFramingFrame(framingFrame)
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
        var onFraming: ((ScanFraming) -> Void)?
        private var framingFrame: ReticleFrame?
        private var lastFraming: ScanFraming?
        private var candidateFraming: ScanFraming?
        private var candidateCount = 0
        private let session = AVCaptureSession()
        private let output = AVCapturePhotoOutput()
        private let videoOutput = AVCaptureVideoDataOutput()
        private let sessionQueue = DispatchQueue(label: "timebox.camera.session")
        private let visionQueue = DispatchQueue(label: "timebox.camera.vision")
        private var lastVisionAt = Date.distantPast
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

        func updateFramingFrame(_ frame: ReticleFrame?) {
            visionQueue.async { [weak self] in
                guard let self, self.framingFrame != frame else { return }
                self.framingFrame = frame
                self.lastFraming = nil
                self.candidateFraming = nil
                self.candidateCount = 0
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
            let guidance = WatchInFrame.guidance(pixelBuffer: buffer, frame: framingFrame)
            if guidance == candidateFraming { candidateCount += 1 }
            else { candidateFraming = guidance; candidateCount = 1 }
            // Preserve immediate saliency feedback for the shared wrist-shot camera.
            let requiredSamples = framingFrame == nil ? 1 : 3
            guard candidateCount >= requiredSamples, guidance != lastFraming else { return }
            lastFraming = guidance
            DispatchQueue.main.async { [weak self] in
                self?.onFraming?(guidance)
                self?.onWatchInFrame?(guidance == .ready)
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
