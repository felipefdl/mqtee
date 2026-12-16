//
//  ConnectionManagerView.swift
//  mqtee
//

import SwiftUI
import UniformTypeIdentifiers

struct ConnectionManagerView: View {
    @State var store = Self.makeStore()
    #if DEBUG
    @State var selectedConnectionId: Connection.ID? =
        (isScreenshotMode && !isScreenshotWelcome) ? MockData.connections.first?.id : nil
    #else
    @State var selectedConnectionId: Connection.ID?
    #endif

    private static func makeStore() -> ConnectionStore {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--screenshot-mode") {
            return MockData.makeConnectionStore()
        }
        #endif
        return ConnectionStore()
    }

    private var selectedConnection: Connection? {
        guard let id = selectedConnectionId else { return nil }
        return store.connections.first { $0.id == id }
    }

    @State var showingNewConnection = false
    @State var connectionToEdit: Connection?
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State var activeSession: SessionStore?
    @State var showDisconnectConfirmation = false
    @State var showingExportSheet = false
    @State var showingFilePicker = false
    @State private var importResult: ImportExportService.ImportResult?
    @State var exportSpecificConnections: [Connection]?
    @State private var importError: String?
    @State var showingSettings = false
    #if os(macOS)
    @State var showingResetSheet = false
    @State private var commands = ConnectionCommands()
    #endif
    @State var connectionPendingDeletion: Connection?

    @State var connectingToConnection: Connection?
    @Environment(\.scenePhase) private var scenePhase
    #if !os(macOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    /// A compact width collapses the split view to the sidebar alone (iPhone, folded iPhone Duo, narrow iPad window).
    private var isSidebarCollapsed: Bool {
        #if os(macOS)
        false
        #else
        horizontalSizeClass != .regular
        #endif
    }

    #if DEBUG
    static var isScreenshotMode: Bool {
        ProcessInfo.processInfo.arguments.contains("--screenshot-mode")
            || ProcessInfo.processInfo.arguments.contains("--screenshot-welcome")
    }

    private static var isScreenshotWelcome: Bool {
        ProcessInfo.processInfo.arguments.contains("--screenshot-welcome")
    }
    #else
    static let isScreenshotMode = false
    #endif

    var body: some View {
        deleteConfirmation(rootContent)
            .task {
                if Self.isScreenshotMode {
                    await loadScreenshotData()
                    return
                }
                FaviconService.shared.loadAllIcons(for: store.connections.map(\.id))
            }
            .onChange(of: store.connections) {
                FaviconService.shared.loadAllIcons(for: store.connections.map(\.id))
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    store.synchronize()
                }
            }
            .sheet(isPresented: $showingNewConnection) {
                ConnectionEditorView(store: store) { selectedConnectionId = $0.id }
            }
            #if !os(macOS)
            .sheet(isPresented: $showingSettings) {
                settingsSheet
            }
            #endif
            .sheet(item: $connectionToEdit) { connection in
                ConnectionEditorView(store: store, existingConnection: connection)
            }
            .sheet(isPresented: $showingExportSheet) {
                ExportSheet(store: store, specificConnections: exportSpecificConnections)
            }
            .sheet(item: $importResult) { result in
                ImportSheet(store: store, importResult: result)
            }
            #if os(macOS)
            .sheet(isPresented: $showingResetSheet) {
                ResetDataSheet(onConfirm: performReset)
            }
            #endif
            .fileImporter(
                isPresented: $showingFilePicker,
                allowedContentTypes: [.mqteeExport, .json],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    do {
                        if let parsed = try ImportExportService.parseImportFile(at: url) {
                            importResult = parsed
                        } else {
                            importError = String(localized: "The selected file is not a valid MQTee export.", comment: "Import error")
                        }
                    } catch {
                        importError = error.localizedDescription
                    }
                case .failure(let error):
                    importError = error.localizedDescription
                }
            }
            .alert("Import Error", isPresented: Binding(
                get: { importError != nil },
                set: { if !$0 { importError = nil } }
            )) {
                Button("OK") { importError = nil }
            } message: {
                Text(importError ?? "")
            }
            #if os(macOS)
            .focusedSceneValue(\.connectionCommands, commands)
            .onChange(of: commands.pending) { _, request in
                guard let request else { return }
                commands.pending = nil
                perform(request)
            }
            #endif
    }

    private var rootContent: some View {
        Group {
            if let session = activeSession {
                #if os(macOS)
                SessionView(session: session, folder: folderForSession(session), onBack: handleBack)
                    .toolbar {
                        ToolbarItem(placement: .navigation) {
                            Button(action: handleBack) {
                                Label("Disconnect", systemImage: "eject")
                            }
                            .popover(isPresented: $showDisconnectConfirmation, arrowEdge: .bottom) {
                                DisconnectPopover(connectionName: session.connection.name) {
                                    endSession(session)
                                }
                            }
                        }
                    }
                #else
                SessionView(
                    session: session,
                    folder: folderForSession(session),
                    onBack: handleBack,
                    isConfirmingDisconnect: $showDisconnectConfirmation,
                    onConfirmDisconnect: { endSession(session) }
                )
                #endif
            } else {
                connectionManagerContent
            }
        }
        .sheet(item: $connectingToConnection) { connection in
            ConnectingSheet(
                connectionName: connection.name,
                connectionId: connection.id,
                lastError: activeSession?.connectionError,
                onCancel: {
                    ActiveConnectionTracker.shared.release(connection.id)
                    activeSession?.cleanup()
                    activeSession = nil
                    connectingToConnection = nil
                }
            )
            .interactiveDismissDisabled()
        }
        .navigationTitle(activeSession?.connection.name ?? "MQTee")
        #if os(macOS)
        .focusedSceneValue(\.selectedConnection, activeSession == nil ? selectedConnection : nil)
        .focusedSceneValue(\.activeSession, activeSession)
        #endif
    }

    @ViewBuilder
    private var connectionManagerContent: some View {
        #if os(macOS)
        splitView
        #else
        if isSidebarCollapsed {
            // Collapsed to a stack: a row pushes its detail.
            splitView
        } else {
            // Side by side at every regular width. The split view lays the list over a dimmed detail below about
            // 700pt (the 669pt unfolded iPhone Duo in portrait), whatever its style, visibility, or column widths.
            HStack(spacing: 0) {
                NavigationStack { sidebarColumn }
                    // Wide enough for a full "user@host:port" subtitle beside the row icon.
                    .frame(width: 300)
                Divider()
                    .ignoresSafeArea()
                NavigationStack { detailColumn }
                    .frame(maxWidth: .infinity)
            }
        }
        #endif
    }

    private var splitView: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarColumn
                #if os(macOS)
                .navigationSplitViewColumnWidth(min: 220, ideal: 280, max: 360)
                #endif
        } detail: {
            detailColumn
        }
    }

    private var sidebarColumn: some View {
        ConnectionSidebarView(
            store: store,
            selectedConnectionId: $selectedConnectionId,
            onConnect: connectTo,
            onEdit: { connectionToEdit = $0 },
            onExportConnection: exportSingleConnection,
            onNewConnection: { showingNewConnection = true },
            onImport: importConnections,
            onExport: exportConnections,
            onShowSettings: { showingSettings = true },
            onDelete: { connectionPendingDeletion = $0 },
            isCollapsed: isSidebarCollapsed
        )
    }

    @ViewBuilder
    private var detailColumn: some View {
        if let connection = selectedConnection {
            ConnectionDetailView(
                connection: connection,
                onConnect: connectTo,
                onEdit: { connectionToEdit = $0 }
            )
        } else {
            WelcomeView(
                onNewConnection: { showingNewConnection = true },
                onImport: importConnections,
                onExport: exportConnections,
                exportDisabled: store.connections.isEmpty
            )
        }
    }

    #if !os(macOS)
    private var settingsSheet: some View {
        #if DEBUG
        SettingsSheet(onResetAllData: performReset, onLoadSampleData: resetAndAddSampleBrokers)
        #else
        SettingsSheet(onResetAllData: performReset)
        #endif
    }
    #endif
}

#Preview {
    ConnectionManagerView()
        .frame(width: 700, height: 500)
}
