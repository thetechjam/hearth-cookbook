import SwiftUI
import UIKit

struct CookingModeView: View {
    let recipe: Recipe
    let scale: Double
    let preference: MeasurementPreference

    @AppStorage(AppConfig.keepScreenAwakeKey) private var keepScreenAwake = true
    @Environment(CookingTimerManager.self) private var timerManager
    @Environment(\.dismiss) private var dismiss

    @State private var currentStep = 0
    @State private var isShowingIngredients = false
    @State private var checkedIngredientIDs: Set<UUID> = []
    @State private var recentlyStartedTimerID: String? = nil

    init(recipe: Recipe, scale: Double, preference: MeasurementPreference) {
        self.recipe = recipe
        self.scale = scale
        self.preference = preference
    }

    private var steps: [RecipeStep] {
        recipe.sortedSteps
    }

    private var stepProgress: Double {
        guard !steps.isEmpty else { return 0 }
        return Double(min(currentStep + 1, steps.count)) / Double(steps.count)
    }

    private var isOnLastStep: Bool {
        !steps.isEmpty && currentStep >= steps.count - 1
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                if steps.isEmpty {
                    emptyStepsView
                } else {
                    progressHeader

                    TabView(selection: $currentStep) {
                        ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                            stepPage(step: step, index: index)
                                .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }

                if !timerManager.timers.isEmpty {
                    ActiveTimersBar()
                        .padding(.horizontal, Theme.pagePadding)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if !steps.isEmpty {
                    bottomNavigationBar
                }
            }
            .animation(.easeInOut(duration: 0.22), value: timerManager.timers.isEmpty)
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = keepScreenAwake
            if currentStep >= steps.count && !steps.isEmpty {
                currentStep = 0
            }
        }
        .onChange(of: keepScreenAwake) { _, newValue in
            UIApplication.shared.isIdleTimerDisabled = newValue
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .sheet(isPresented: $isShowingIngredients) {
            CookingIngredientsSheet(
                recipe: recipe,
                scale: scale,
                preference: preference,
                checkedIDs: $checkedIngredientIDs
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Top Bar & Progress

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 38, height: 38)
                    .background(Theme.sand, in: Circle())
                    .overlay(
                        Circle()
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Exit Cooking Mode")

            Text(recipe.title.isEmpty ? "Cooking Mode" : recipe.title)
                .font(Theme.editorialHeadline(18))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                isShowingIngredients = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "list.bullet.clipboard")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Ingredients")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Theme.sand, in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(Theme.hairline, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    private var progressHeader: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Step \(min(currentStep + 1, steps.count)) of \(steps.count)")
                    .font(Theme.editorialCaption())
                    .tracking(0.6)
                    .foregroundStyle(Theme.mutedInk)

                Spacer()

                if keepScreenAwake {
                    Label("Screen Awake", systemImage: "sun.max")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.sage)
                }
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.hairline)
                        .frame(height: 5)

                    Capsule()
                        .fill(Theme.terracotta)
                        .frame(width: max(12, proxy.size.width * stepProgress), height: 5)
                        .animation(.easeInOut(duration: 0.25), value: currentStep)
                }
            }
            .frame(height: 5)
        }
        .padding(.horizontal, Theme.pagePadding)
        .padding(.bottom, 12)
    }

    // MARK: - Step Page

    private func stepPage(step: RecipeStep, index: Int) -> some View {
        let detectedTimers = StepTimerExtractor.extractTimers(from: step.instruction)

        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 10) {
                    Text("STEP \(step.stepNumber)")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Theme.terracotta, in: Capsule())

                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(height: 1)
                }

                Text(step.instruction)
                    .font(.system(size: 25, weight: .regular, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(8)
                    .fixedSize(horizontal: false, vertical: true)

                if !detectedTimers.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("QUICK TIMERS")
                            .font(Theme.editorialCaption())
                            .tracking(0.8)
                            .foregroundStyle(Theme.mutedInk)

                        FlowTimerWrap(timers: detectedTimers) { timer in
                            timerPillButton(timer: timer, step: step)
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .editorialCard(padding: 0)
            .padding(.horizontal, Theme.pagePadding)
            .padding(.vertical, 8)
        }
    }

    private func timerPillButton(timer: DetectedTimer, step: RecipeStep) -> some View {
        let key = "\(step.id.uuidString)_\(timer.id)"
        let justStarted = recentlyStartedTimerID == key

        return Button {
            startTimer(timer, for: step, key: key)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: justStarted ? "checkmark.circle.fill" : "timer")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(justStarted ? Theme.sage : Theme.terracotta)

                Text(justStarted ? "Started \(timer.label)" : "Start \(timer.label) Timer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                justStarted ? Theme.sage.opacity(0.14) : Theme.sand,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .stroke(justStarted ? Theme.sage : Theme.terracotta.opacity(0.45), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Empty State & Bottom Controls

    private var emptyStepsView: some View {
        VStack {
            Spacer()
            EditorialEmptyStateView(
                symbol: "list.number",
                title: "No Steps Added Yet",
                subtitle: "Add step-by-step directions to this recipe to follow along hands-free in Cooking Mode.",
                actionTitle: "Close Cooking Mode",
                action: {
                    dismiss()
                }
            )
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var bottomNavigationBar: some View {
        HStack(spacing: 12) {
            Button {
                goToPreviousStep()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Previous")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(SecondarySandButtonStyle())
            .disabled(currentStep == 0)

            Button {
                if isOnLastStep {
                    dismiss()
                } else {
                    goToNextStep()
                }
            } label: {
                HStack(spacing: 6) {
                    Text(isOnLastStep ? "Finish" : "Next Step")
                    Image(systemName: isOnLastStep ? "checkmark" : "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(TerracottaButtonStyle())
        }
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 10)
        .padding(.bottom, 16)
        .background(
            Theme.paper
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(height: 1)
                }
        )
    }

    // MARK: - Actions

    private func goToPreviousStep() {
        guard currentStep > 0 else { return }
        withAnimation(.easeInOut(duration: 0.22)) {
            currentStep -= 1
        }
    }

    private func goToNextStep() {
        guard currentStep < steps.count - 1 else { return }
        withAnimation(.easeInOut(duration: 0.22)) {
            currentStep += 1
        }
    }

    private func startTimer(_ timer: DetectedTimer, for step: RecipeStep, key: String) {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        timerManager.startTimer(
            seconds: timer.durationSeconds,
            label: "\(timer.label) · Step \(step.stepNumber)",
            recipeTitle: recipe.title
        )

        withAnimation(.easeOut(duration: 0.18)) {
            recentlyStartedTimerID = key
        }

        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if recentlyStartedTimerID == key {
                withAnimation(.easeOut(duration: 0.2)) {
                    recentlyStartedTimerID = nil
                }
            }
        }
    }
}

// MARK: - Wrapping Pill Layout for Step Timers

private struct FlowTimerWrap<Content: View>: View {
    let timers: [DetectedTimer]
    let content: (DetectedTimer) -> Content

    init(timers: [DetectedTimer], @ViewBuilder content: @escaping (DetectedTimer) -> Content) {
        self.timers = timers
        self.content = content
    }

    var body: some View {
        TimerChipFlowLayout(spacing: 10) {
            ForEach(timers) { timer in
                content(timer)
            }
        }
    }
}

private struct TimerChipFlowLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            totalWidth = max(totalWidth, currentX - spacing)
        }

        return CGSize(width: min(totalWidth, maxWidth), height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: currentX, y: currentY), proposal: ProposedViewSize(size))
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
