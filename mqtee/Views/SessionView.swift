import SwiftUI

struct SessionView: View {
    @Bindable var session: SessionStore
    var folder: ConnectionFolder?
    var onBack: (() -> Void)? = nil
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    @State private var showPublishPanel: Bool = true
    #else
    @State private var showPublishPanel: Bool = false
    #endif
    @State private var showStatusPopover: Bool = false
    #if !os(macOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Shown from the eject button so the confirmation points at it rather than at the bottom of the screen.
    var isConfirmingDisconnect: Binding<Bool> = .constant(false)
    var onConfirmDisconnect: (() -> Void)? = nil
    /// The side of the display holding the bars (iPhone Duo), or nil with bars along the top. A top bar holding only
    /// the title would spend a band of height on it; the connection status then heads the content instead.
    @State private var barEdge: HorizontalEdge?
    private var barsAreVertical: Bool { barEdge != nil }
    /// Opens a popover from a side bar toward the content: left to its own default, it hangs below the button and
    /// runs off the screen's edge.
    private var popoverArrowEdge: Edge? {
        barEdge.map { $0 == .trailing ? .leading : .trailing }
    }
    #endif

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            mainContent

            LogStatusBarView(logStore: LogStore.shared, connectionId: session.connection.id) {
                openWindow(
                    id: "event-log",
                    value: EventLogWindowValue(
                        connectionId: session.connection.id,
                        connectionName: session.connection.name
                    )
                )
            }
        }
        .toolbar(removing: .title)
        .toolbar {
            ToolbarItem(placement: .principal) {
                principalToolbarContent
            }
            ToolbarItem(placement: .primaryAction) {
                if !showPublishPanel {
                    Button {
                        session.showPublishPopover.toggle()
                    } label: {
                        Label("Publish Message", systemImage: "paperplane")
                    }
                    .popover(isPresented: Bindable(session).showPublishPopover, arrowEdge: .bottom) {
                        PublishPanelContent(session: session, isPinned: false) {
                            showPublishPanel = true
                            session.showPublishPopover = false
                        }
                        .frame(width: 500, height: 380)
                    }
                }
            }
        }
        .focusedSceneValue(\.showPublishPanel, $showPublishPanel)
        .onChange(of: session.showPublishPopover) { _, newValue in
            if newValue && showPublishPanel {
                session.showPublishPopover = false
            }
        }
        #else
        NavigationStack {
            VStack(spacing: 0) {
                if barsAreVertical {
                    principalToolbarContent
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                    Divider()
                }

                mainContent

                LogStatusBarView(logStore: LogStore.shared, connectionId: session.connection.id) {
                    session.showLogSheet = true
                }
            }
            .onVerticalBarsChange { barEdge = $0 }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onBack {
                    ToolbarItem(placement: .navigation) {
                        Button(action: onBack) {
                            Label("Disconnect", systemImage: "eject")
                        }
                        // A popover, also at compact widths: it points at this button wherever the system
                        // places the bar, where a confirmation dialog anchors to the bar's default corner.
                        .popover(isPresented: isConfirmingDisconnect) {
                            DisconnectPopover(connectionName: session.connection.name) {
                                onConfirmDisconnect?()
                            }
                            .presentationCompactAdaptation(.popover)
                        }
                    }
                }
                if !barsAreVertical {
                    ToolbarItem(placement: .principal) {
                        principalToolbarContent
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    if horizontalSizeClass == .regular && !showPublishPanel {
                        Button {
                            session.showPublishPopover.toggle()
                        } label: {
                            Label("Publish Message", systemImage: "paperplane")
                        }
                        .popover(isPresented: Bindable(session).showPublishPopover, arrowEdge: popoverArrowEdge) {
                            PublishPanelContent(session: session, isPinned: false) {
                                showPublishPanel = true
                                session.showPublishPopover = false
                            }
                            // Ideal, not fixed: where the screen leaves less room the system narrows the popover,
                            // and a fixed frame would then overflow it and lose both edges.
                            .frame(minWidth: 320, idealWidth: 500, maxWidth: 500)
                            .frame(minHeight: 280, idealHeight: 380, maxHeight: 380)
                        }
                    } else if horizontalSizeClass == .compact {
                        Button {
                            session.showPublishPopover = true
                        } label: {
                            Label("Publish", systemImage: "paperplane")
                        }
                    }
                }
            }
            .sheet(isPresented: horizontalSizeClass == .compact ? Bindable(session).showPublishPopover : .constant(false)) {
                NavigationStack {
                    PublishPanelContent(session: session)
                        .navigationTitle("Publish Message")
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { session.showPublishPopover = false }
                            }
                        }
                }
            }
            .sheet(isPresented: Bindable(session).showLogSheet) {
                NavigationStack {
                    LogView(logStore: LogStore.shared, connectionId: session.connection.id)
                        .navigationTitle("Event Log")
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { session.showLogSheet = false }
                            }
                        }
                }
            }
            .sheet(isPresented: $showStatusPopover) {
                ConnectionStatusSheet(session: session, folder: folder)
                    .presentationDetents([.medium, .large])
                    .presentationSizing(.form)
                    .presentationDragIndicator(.visible)
            }
            .onChange(of: session.showPublishPopover) { _, newValue in
                // The pinned panel only shows in regular width; a compact width publishes through the sheet.
                if newValue && showPublishPanel && horizontalSizeClass == .regular {
                    session.showPublishPopover = false
                }
            }
            .onChange(of: horizontalSizeClass) { _, newValue in
                // Widening with the panel pinned shows it in place of the compact publish sheet.
                if newValue == .regular && showPublishPanel {
                    session.showPublishPopover = false
                }
            }
        }
        #endif
    }

    private var mainContent: some View {
        TreeView(session: session, folder: folder, showPublishPanel: $showPublishPanel)
    }

    private var principalToolbarContent: some View {
        SessionToolbarContent(session: session, folder: folder, showStatusPopover: $showStatusPopover)
    }
}

#Preview("Session View") {
    SessionView(
        session: SessionStore.preview(),
        folder: ConnectionFolder(name: "Production", color: .green)
    )
    .frame(width: 1000, height: 700)
}
