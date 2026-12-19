import SwiftUI
import FinderSync
import ServiceManagement

struct SetupView: View {
    @ObservedObject var monitor: RepositoryMonitor
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @State private var gitVersion: String?
    @State private var checkingGit = true
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?
    @State private var checkID = 0

    private var refreshing: Bool { !monitor.scanning.isEmpty || monitor.saving }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            row("Git", detail: checkingGit ? "Checking…" : gitVersion ?? "Install Xcode or the Command Line Tools.",
                ready: checkingGit ? nil : gitVersion != nil)
            Divider()
            HStack {
                row("Finder extension", detail: monitor.enabled ? "Enabled" : "Enable GitBadges in System Settings.",
                    ready: monitor.enabled)
                if !monitor.enabled {
                    Button("Settings…") { FIFinderSyncController.showExtensionManagementInterface() }
                }
            }
            Divider()
            refreshRow
            Divider()
            Toggle("Launch at Login", isOn: Binding(
                get: { loginStatus == .enabled },
                set: setLogin
            )).toggleStyle(.switch)
            if loginStatus == .requiresApproval {
                Button("Allow GitBadges in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(.link)
            }
            if let loginError {
                Text(loginError).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("Run Again") { checkID += 1 }
                    .disabled(checkingGit || refreshing)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 420)
        .task(id: checkID) {
            checkingGit = true
            updateSettings()
            let version = await Task.detached(priority: .userInitiated) { try? Git.version() }.value
            guard !Task.isCancelled else { return }
            gitVersion = version
            checkingGit = false
            if version != nil { monitor.refresh() }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .active { updateSettings() }
        }
    }

    @ViewBuilder
    private var refreshRow: some View {
        if refreshing {
            row("Repository refresh", detail: "Checking changes…", ready: nil)
        } else if let error = monitor.saveError {
            row("Repository refresh", detail: "Couldn’t update Finder. " + error, ready: false)
        } else if monitor.paths.isEmpty {
            row("Repository refresh", detail: "Add a repository to start monitoring.", ready: nil)
        } else if !monitor.errors.isEmpty {
            let count = monitor.errors.count
            let summary = count == 1 ? "1 repository failed." : "\(count) repositories failed."
            row("Repository refresh", detail: summary + " Check the repository list for details.", ready: false)
        } else if let date = monitor.lastUpdate {
            row("Repository refresh", detail: "Last checked \(date.formatted(date: .abbreviated, time: .standard))",
                ready: true)
        } else {
            row("Repository refresh", detail: "No completed refresh yet.", ready: nil)
        }
    }

    private func row(_ title: String, detail: String, ready: Bool?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: ready == nil ? "circle.dashed" : ready == true ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(ready == nil ? Color.secondary : ready == true ? Color.green : Color.orange)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private func updateSettings() {
        monitor.checkExtension()
        loginStatus = SMAppService.mainApp.status
    }

    private func setLogin(_ enabled: Bool) {
        loginError = nil
        let service = SMAppService.mainApp
        defer { loginStatus = service.status }
        do {
            if enabled {
                if service.status != .requiresApproval { try service.register() }
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            } else {
                try service.unregister()
            }
        } catch {
            loginError = "Couldn’t change Launch at Login. " + error.localizedDescription
        }
    }
}
