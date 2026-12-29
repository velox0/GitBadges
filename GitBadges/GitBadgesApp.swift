import SwiftUI
import FinderSync

private let dashboardID = "dashboard"

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main
struct GitBadgesApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var monitor = RepositoryMonitor()

    var body: some Scene {
        Window("GitBadges", id: dashboardID) {
            Dashboard(monitor: monitor)
        }
        .defaultSize(width: 630, height: 468)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About GitBadges") { showAbout() }
            }
            CommandGroup(replacing: .newItem) {
                Button("Add Repository…") { chooseRepository(monitor) }
                    .keyboardShortcut("o")
                Button("Add Folder Recursively…") { chooseRepository(monitor, recursive: true) }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                    .disabled(monitor.discovery != nil)
                Button("Refresh Status") { monitor.refresh() }
                    .keyboardShortcut("r")
            }
        }

        Window("Check Setup", id: "setup") {
            SetupView(monitor: monitor)
        }
        .windowResizability(.contentSize)

        MenuBarExtra("GitBadges", systemImage: "point.3.connected.trianglepath.dotted") {
            StatusMenu(monitor: monitor)
        }
    }
}

@MainActor
private func showAbout() {
    NSApp.activate()
    NSApp.orderFrontStandardAboutPanel(options: [
        .applicationVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
        .version: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    ])
}

private struct StatusMenu: View {
    @Environment(\.openWindow) private var openWindow
    @ObservedObject var monitor: RepositoryMonitor

    var body: some View {
        Button("Open GitBadges") { showDashboard() }
        Button("Add Repository…") {
            showDashboard { chooseRepository(monitor) }
        }.keyboardShortcut("o")
        Button("Add Folder Recursively…") {
            showDashboard { chooseRepository(monitor, recursive: true) }
        }.keyboardShortcut("o", modifiers: [.command, .shift])
            .disabled(monitor.discovery != nil)
        Button("Refresh Status") { monitor.refresh() }
            .keyboardShortcut("r")
        Divider()
        Button("Check Setup…") {
            NSApp.activate()
            openWindow(id: "setup")
        }
        Button("About GitBadges") { showAbout() }
        Divider()
        Button("Quit GitBadges") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func showDashboard(then action: @escaping () -> Void = {}) {
        // Let the status menu finish dismissing before taking keyboard focus.
        DispatchQueue.main.async {
            openWindow(id: dashboardID)
            NSApp.activate()
            if let dashboard = NSApp.windows.first(where: { $0.identifier?.rawValue == dashboardID }) {
                if dashboard.isMiniaturized { dashboard.deminiaturize(nil) }
                dashboard.makeKeyAndOrderFront(nil)
            }
            action()
        }
    }
}

@MainActor
private func chooseRepository(_ monitor: RepositoryMonitor, recursive: Bool = false) {
    let panel = NSOpenPanel()
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.canCreateDirectories = false
    panel.prompt = recursive ? "Add Repositories" : "Add Repository"
    panel.message = recursive
        ? "Choose a trusted folder. GitBadges will scan it once and add all repositories in its subfolders."
        : "Choose a trusted local Git repository or a folder inside it."
    if panel.runModal() == .OK, let url = panel.url {
        Task {
            if recursive { await monitor.addRecursively(url) }
            else { await monitor.add(url) }
        }
    }
}

private struct Dashboard: View {
    @ObservedObject var monitor: RepositoryMonitor
    @Environment(\.openWindow) private var openWindow
    @Environment(\.scenePhase) private var phase
    @State private var appearance = BadgeAppearance.current

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("GitBadges").font(.system(size: 23, weight: .bold, design: .rounded))
                    Button { FIFinderSyncController.showExtensionManagementInterface() } label: {
                        HStack(spacing: 5) {
                            Circle().fill(monitor.enabled ? Color.mint : .orange).frame(width: 7, height: 7)
                            Text(monitor.enabled ? "Finder extension enabled" : "Enable Finder extension")
                            Image(systemName: "arrow.up.right").font(.caption2)
                        }.font(.callout).foregroundStyle(.secondary)
                    }.buttonStyle(.plain).help("Open System Settings")
                }
                Spacer()
                if let task = monitor.discovery {
                    ProgressView().controlSize(.small)
                    Button("Cancel") { task.cancel() }
                        .help("Stop searching for repositories")
                } else {
                    Button { chooseRepository(monitor, recursive: true) } label: {
                        Label("Add Folder…", systemImage: "folder.badge.plus")
                    }.controlSize(.large)
                        .accessibilityLabel("Add Folder Recursively")
                        .help("Add repositories recursively (⇧⌘O)")
                }
                Button { chooseRepository(monitor) } label: {
                    Label("Add Repository", systemImage: "plus").padding(.horizontal, 3)
                }.buttonStyle(.borderedProminent).controlSize(.large)
            }.padding(.horizontal, 22).padding(.top, 16).padding(.bottom, 22)

            HStack {
                Text("Repositories").font(.headline)
                Text("\(monitor.paths.count)").foregroundStyle(.secondary).monospacedDigit()
                Spacer()
                Button { monitor.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).help("Refresh status (⌘R)").accessibilityLabel("Refresh status")
            }.padding(.horizontal, 27).padding(.bottom, 9)

            Group {
                if monitor.paths.isEmpty {
                    ContentUnavailableView("No repositories yet", systemImage: "folder.badge.plus",
                        description: Text("Add a Git working tree to see changes in Finder."))
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(monitor.paths, id: \.self) { path in
                                repoRow(path)
                                if path != monitor.paths.last { Divider().padding(.leading, 57) }
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.background, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.quaternary))
            .padding(.horizontal, 23)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), spacing: 8) {
                ForEach(Badge.allCases, id: \.self) { badge in
                    HStack(spacing: 6) {
                        Image(nsImage: FileBadge(working: badge).image(for: appearance)).resizable().frame(width: 17, height: 17)
                        Text(badge.label)
                    }
                }
            }.font(.callout).padding(.horizontal, 27).padding(.top, 15)
            HStack(spacing: 6) {
                Image(nsImage: FileBadge(staged: .modified).image(for: appearance)).resizable().frame(width: 17, height: 17)
                Text("Underline means staged")
                Spacer()
                Image(nsImage: FileBadge(staged: .added, working: .modified).image(for: appearance))
                    .resizable().frame(width: 17, height: 17)
                Text("Staged first, working tree second")
            }.font(.callout).foregroundStyle(.secondary).padding(.horizontal, 27).padding(.vertical, 13)
            Divider()
            HStack {
                Button { openWindow(id: "setup") } label: {
                    Label("Check Setup", systemImage: "stethoscope")
                }.buttonStyle(.link)
                Spacer()
                if monitor.discovery != nil {
                    Text("Finding repositories…")
                } else if !monitor.scanning.isEmpty {
                    Text("Checking changes…")
                } else if let date = monitor.lastUpdate {
                    Text("Checked \(date.formatted(date: .omitted, time: .standard))").monospacedDigit()
                }
            }.font(.caption).foregroundStyle(.secondary).padding(.horizontal, 26).padding(.vertical, 11)
        }
        .frame(minWidth: 555, minHeight: 448)
        .onReceive(Timer.publish(every: 3, tolerance: 1, on: .main, in: .common).autoconnect()) { _ in
            appearance = .current
        }
        .onChange(of: phase) { _, new in if new == .active { monitor.checkExtension() } }
        .alert("GitBadges", isPresented: Binding(get: { monitor.message != nil },
                                                  set: { if !$0 { monitor.message = nil } })) {
            Button("OK") { monitor.message = nil }
        } message: { Text(monitor.message ?? "") }
    }

    private func repoRow(_ path: String) -> some View {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        let count = monitor.statuses[path]?.changeCount ?? 0
        return HStack(spacing: 12) {
            Image(systemName: "folder.fill").font(.system(size: 26)).foregroundStyle(.blue.gradient)
                .overlay(alignment: .bottomTrailing) {
                    Image(nsImage: FinderBadge.repository.image(for: appearance))
                        .resizable().frame(width: 16, height: 16).offset(x: 3, y: 2)
                        .accessibilityHidden(true)
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(url.lastPathComponent).fontWeight(.semibold).lineLimit(1)
                Text((path as NSString).abbreviatingWithTildeInPath)
                    .lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary).font(.caption).help(path)
                if let error = monitor.errors[path] {
                    Text(error).font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            if monitor.errors[path] == nil {
                Text(count == 0 ? "Clean" : count == 1 ? "1 change" : "\(count) changes")
                    .font(.callout).foregroundStyle(.secondary).monospacedDigit().fixedSize()
            }
            Button { NSWorkspace.shared.open(url) } label: { Image(systemName: "arrow.up.forward.square") }
                .buttonStyle(.borderless).help("Open in Finder").accessibilityLabel("Open in Finder")
            Menu {
                Button("Open in Finder") { NSWorkspace.shared.open(url) }
                Button("Remove from GitBadges") { monitor.remove(path) }
            } label: { Image(systemName: "ellipsis.circle") }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("Repository options")
        }.padding(16)
    }
}
