import AppKit
import CmuxFoundation
import Observation

/// Update checks for the cmux Plus fork build.
///
/// cmux Plus has no Sparkle feed: it is installed from the `tommyz4/cmux-plus`
/// Homebrew tap. This reads the fork's GitHub releases, keeps the newest
/// newer release for the sidebar update pill, and upgrades by running
/// `brew upgrade --cask` in a new workspace.
@MainActor
@Observable
final class CmuxPlusUpdateCoordinator {
    static let shared = CmuxPlusUpdateCoordinator()

    /// The newest release that is newer than the running app, if one was found.
    private(set) var availableRelease: CmuxPlusRelease?
    private(set) var isChecking = false
    /// Set when the user asks while a check is already running, so that
    /// check's result is shown instead of being dropped.
    @ObservationIgnored private var reportsInFlightCheckToUser = false

    @ObservationIgnored private var periodicTask: Task<Void, Never>?
    private static let checkInterval: Duration = .seconds(6 * 60 * 60)

    private init() {}

    /// Checks at launch and then every few hours. No-op outside cmux Plus.
    func startPeriodicChecks() {
        guard CmuxPlusBuild.isActive, periodicTask == nil else { return }
        periodicTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.check(userInitiated: false)
                try? await Task.sleep(for: Self.checkInterval)
            }
        }
    }

    /// The Check for Updates entry points. Reports the result in an alert.
    func checkForUpdatesFromMenu() {
        Task { await check(userInitiated: true) }
    }

    /// The update pill: confirm, then upgrade.
    func presentAvailableUpdate() {
        guard let availableRelease else {
            checkForUpdatesFromMenu()
            return
        }
        presentUpdateAlert(for: availableRelease)
    }

    private func check(userInitiated: Bool) async {
        guard !isChecking else {
            // A background check is running; report its result to the user.
            if userInitiated { reportsInFlightCheckToUser = true }
            return
        }
        isChecking = true
        reportsInFlightCheckToUser = userInitiated
        defer { isChecking = false }
        do {
            let latest = try await CmuxPlusReleaseFeed.fetchLatestRelease()
            let installed = CmuxPlusBuild.installedVersion
            let reportToUser = reportsInFlightCheckToUser
            if let latest, CmuxPlusReleaseFeed.isUpdate(latest, over: installed) {
                availableRelease = latest
                if reportToUser { presentUpdateAlert(for: latest) }
            } else {
                availableRelease = nil
                if reportToUser { presentUpToDateAlert(installed: installed) }
            }
        } catch {
            if reportsInFlightCheckToUser { presentCheckFailedAlert(error) }
        }
    }

    private func presentUpdateAlert(for release: CmuxPlusRelease) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = String(
            localized: "plus.update.available.title",
            defaultValue: "cmux Plus \(release.version.description) is available"
        )
        let installed = CmuxPlusBuild.installedVersion?.description
            ?? String(localized: "plus.update.unknownVersion", defaultValue: "an unknown version")
        alert.informativeText = String(
            localized: "plus.update.available.message",
            defaultValue: "You have \(installed). Upgrade opens a new workspace and runs:\n\n\(CmuxPlusBuild.upgradeCommand)\n\nRelaunch cmux Plus when Homebrew finishes."
        )
        alert.addButton(withTitle: String(localized: "plus.update.upgrade", defaultValue: "Upgrade"))
        alert.addButton(withTitle: String(localized: "plus.update.releaseNotes", defaultValue: "Release Notes"))
        alert.addButton(withTitle: String(localized: "plus.update.later", defaultValue: "Later"))
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            AppDelegate.shared?.runCmuxPlusUpgradeCommand()
        case .alertSecondButtonReturn:
            NSWorkspace.shared.open(release.pageURL)
        default:
            break
        }
    }

    private func presentUpToDateAlert(installed: CmuxPlusVersion?) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = String(localized: "plus.update.upToDate.title", defaultValue: "cmux Plus is up to date")
        alert.informativeText = String(
            localized: "plus.update.upToDate.message",
            defaultValue: "You are running \(installed?.description ?? "cmux Plus"), the newest release on GitHub."
        )
        alert.addButton(withTitle: String(localized: "common.ok", defaultValue: "OK"))
        alert.addButton(withTitle: String(localized: "plus.update.releases", defaultValue: "View Releases"))
        if alert.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.open(CmuxPlusBuild.releasesURL)
        }
    }

    private func presentCheckFailedAlert(_ error: any Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "plus.update.failed.title", defaultValue: "Could Not Check for Updates")
        alert.informativeText = String(
            localized: "plus.update.failed.message",
            defaultValue: "GitHub could not be reached (\(error.localizedDescription)). You can upgrade from a terminal with:\n\n\(CmuxPlusBuild.upgradeCommand)"
        )
        alert.addButton(withTitle: String(localized: "common.ok", defaultValue: "OK"))
        alert.addButton(withTitle: String(localized: "plus.update.releases", defaultValue: "View Releases"))
        if alert.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.open(CmuxPlusBuild.releasesURL)
        }
    }
}
