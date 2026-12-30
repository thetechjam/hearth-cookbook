import SwiftUI

struct ActiveTimersBar: View {
    @Environment(CookingTimerManager.self) private var timerManager

    private let espressoSurface = Color(red: 0.16, green: 0.13, blue: 0.11)
    private let espressoBorder = Color(red: 0.30, green: 0.25, blue: 0.21)
    private let warmCream = Color(red: 0.98, green: 0.96, blue: 0.93)
    private let mutedCream = Color(red: 0.77, green: 0.71, blue: 0.65)

    var body: some View {
        if !timerManager.timers.isEmpty {
            Group {
                if timerManager.timers.count == 1, let onlyTimer = timerManager.timers.first {
                    timerPill(for: onlyTimer)
                        .frame(maxWidth: .infinity)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(timerManager.timers) { timer in
                                timerPill(for: timer)
                                    .frame(minWidth: 235)
                            }
                        }
                    }
                }
            }
        }
    }

    private func timerPill(for timer: ActiveCookingTimer) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: timer.isFinished ? "bell.badge.fill" : "timer")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(timer.isFinished ? Theme.sage : Theme.terracotta)

                VStack(alignment: .leading, spacing: 2) {
                    Text(timer.label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(mutedCream)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Text(timer.formattedRemaining)
                            .font(.system(size: 19, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(warmCream)

                        if timer.isFinished {
                            Text("Done")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(warmCream)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Theme.sage, in: Capsule())
                        } else if !timer.isRunning {
                            Text("Paused")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(mutedCream)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.1), in: Capsule())
                        }
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    if !timer.isFinished {
                        Button {
                            timerManager.togglePause(id: timer.id)
                        } label: {
                            Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(warmCream)
                                .frame(width: 30, height: 30)
                                .background(Theme.terracotta, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(timer.isRunning ? "Pause timer" : "Resume timer")
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            timerManager.cancelTimer(id: timer.id)
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(mutedCream)
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.12), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss timer")
                }
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.14))
                        .frame(height: 3)

                    Capsule()
                        .fill(timer.isFinished ? Theme.sage : Theme.terracotta)
                        .frame(width: max(4, proxy.size.width * timer.progress), height: 3)
                        .animation(.linear(duration: 0.35), value: timer.progress)
                }
            }
            .frame(height: 3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            espressoSurface,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(timer.isFinished ? Theme.sage.opacity(0.8) : espressoBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 10, x: 0, y: 4)
    }
}
