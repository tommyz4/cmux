import CmuxFoundation
import SwiftUI

/// The sidebar footer update pill for cmux Plus. Shown only when the fork's
/// GitHub releases have a newer `plus-v*` release than the running app.
struct CmuxPlusUpdatePill: View {
    let accent: Color
    @State private var coordinator = CmuxPlusUpdateCoordinator.shared

    var body: some View {
        ZStack {
            if let release = coordinator.availableRelease {
                pill(for: release)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: coordinator.availableRelease)
    }

    private func pill(for release: CmuxPlusRelease) -> some View {
        let title = String(localized: "plus.update.pill", defaultValue: "Update Available")
        let help = String(
            localized: "plus.update.pill.help",
            defaultValue: "cmux Plus \(release.version.description) is available"
        )
        return Button {
            coordinator.presentAvailableUpdate()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .cmuxFont(size: 11, weight: .medium)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(accent))
            .foregroundColor(.white)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
        .accessibilityIdentifier("CmuxPlusUpdatePill")
    }
}
