import SwiftUI

/// The welcome slides (E10, docs/ui-spec-onboarding.md). First run: four pages ending at the
/// calendar request. Replay (from Settings, Help): three pages ending at Done, no permission call.
///
/// The pager is a page-style `TabView`; each page scrolls, so nothing clips at accessibility
/// sizes. The dots and the button live in a bottom inset outside the scroll, so the button is
/// always on screen. Every string comes from `WelcomeCopy`.
struct WelcomeView: View {
    enum Mode { case firstRun, replay }

    let mode: Mode
    /// First run: runs when the last button is tapped (writes the flag, then asks for access).
    var onAllow: () async -> Void = {}
    /// Replay: closes the cover (Done, and Skip).
    var onClose: () -> Void = {}

    init(mode: Mode, onAllow: @escaping () async -> Void = {}, onClose: @escaping () -> Void = {}) {
        self.mode = mode
        self.onAllow = onAllow
        self.onClose = onClose
        #if DEBUG && targetEnvironment(simulator)
        // Clamped to this mode's pages: replay has three, and a stray argument must not blank the pager.
        let count = mode == .firstRun ? WelcomeCopy.pages.count : WelcomeCopy.replayPageCount
        _page = State(initialValue: min(max(DemoScenario.welcomePage ?? 0, 0), count - 1))
        #else
        _page = State(initialValue: 0)
        #endif
    }

    @State private var page: Int
    @State private var isRequesting = false
    @AccessibilityFocusState private var focusedPage: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var pages: [WelcomeCopy.Page] {
        mode == .firstRun ? WelcomeCopy.pages : Array(WelcomeCopy.pages.prefix(WelcomeCopy.replayPageCount))
    }
    private var lastIndex: Int { pages.count - 1 }
    private var isLast: Bool { page == lastIndex }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    pageContent(index).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .background(ColorRole.canvas.color)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .onChange(of: page) { _, new in
            // The page changed under a still-focused button, so VoiceOver would not read it.
            focusedPage = new
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            Spacer()
            Button(WelcomeCopy.skip, action: skip)
                .typeRole(.control)
                .foregroundStyle(ColorRole.inkPrimary.color)
                .frame(minWidth: Spacing.minTap, minHeight: Spacing.minTap)
                .accessibilityHint(mode == .firstRun ? WelcomeCopy.skipHintFirstRun : WelcomeCopy.skipHintReplay)
                // Hidden on the last page but keeps its space, so the layout does not jump.
                .opacity(isLast ? 0 : 1)
                .accessibilityHidden(isLast)
                .allowsHitTesting(!isLast)
        }
        .padding(.horizontal, Spacing.pageMargin)
    }

    // MARK: Page

    private func pageContent(_ index: Int) -> some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    // Top-weighted: a fixed gap under the Skip row, then the content, then a
                    // flexible gap, so the headline sits near the visual centre and not below it.
                    Color.clear.frame(height: Spacing.xl)
                    if !typeSize.isAccessibilitySize {
                        WelcomeArtwork(page: index)
                            .padding(.bottom, Spacing.lg)
                    }
                    Text(pages[index].headline)
                        .typeRole(.stateTitle)
                        .foregroundStyle(ColorRole.inkPrimary.color)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($focusedPage, equals: index)
                    Text(pages[index].body)
                        .typeRole(.paragraph)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 320)
                        .padding(.top, Spacing.xs)
                    Spacer(minLength: 0).frame(maxHeight: .infinity)
                }
                .padding(.horizontal, Spacing.pageMargin)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    // MARK: Dots and button

    private var bottomBar: some View {
        VStack(spacing: Spacing.lg) {
            dots
            primaryButton
        }
        .padding(.horizontal, Spacing.pageMargin)
        .padding(.top, Spacing.lg)
        .padding(.bottom, Spacing.md)
        .frame(maxWidth: .infinity)
        .background(ColorRole.canvas.color)
    }

    /// Our own dots: the system ones are white and grey and unreliable on the warm canvas. Filled
    /// versus ring, so the current page is never colour alone. One adjustable VoiceOver element,
    /// because hiding the system indicator removes its "page x of y" and we must supply it.
    private var dots: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(pages.indices, id: \.self) { index in
                ZStack {
                    if index == page {
                        Circle().fill(ColorRole.inkPrimary.color)
                    } else {
                        Circle().strokeBorder(ColorRole.inkTertiary.color, lineWidth: Stroke.emphasis)
                    }
                }
                .frame(width: 8, height: 8)
            }
        }
        .frame(minHeight: Spacing.minTap)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WelcomeCopy.position(page + 1, of: pages.count))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: go(to: min(page + 1, lastIndex))
            case .decrement: go(to: max(page - 1, 0))
            @unknown default: break
            }
        }
    }

    private var buttonTitle: String {
        if !isLast { return WelcomeCopy.next }
        if mode == .replay { return WelcomeCopy.done }
        return isRequesting ? WelcomeCopy.requesting : WelcomeCopy.allow
    }

    private var buttonHint: String {
        if !isLast { return WelcomeCopy.nextHint }
        return mode == .replay ? "" : WelcomeCopy.allowHint
    }

    private var primaryButton: some View {
        Button(action: primaryTapped) {
            Text(buttonTitle)
                .typeRole(.control)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: Spacing.minTap - Spacing.lg)
        }
        .buttonStyle(.primary)
        .controlSize(.large)
        .disabled(isRequesting)
        .accessibilityHint(buttonHint)
    }

    // MARK: Actions

    private func go(to index: Int) {
        if reduceMotion {
            page = index
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { page = index }
        }
    }

    private func skip() {
        mode == .firstRun ? go(to: lastIndex) : onClose()
    }

    private func primaryTapped() {
        if !isLast { go(to: page + 1); return }
        switch mode {
        case .replay:
            onClose()
        case .firstRun:
            isRequesting = true
            _Concurrency.Task {
                await onAllow()
                // Still undetermined (the request failed): let the user tap again.
                isRequesting = false
            }
        }
    }
}
