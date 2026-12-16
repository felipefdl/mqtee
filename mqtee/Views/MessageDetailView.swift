import SwiftUI

struct MessageDetailView: View {
    var node: TopicNode?
    var session: SessionStore
    var showAllDescendants: Bool
    var folder: ConnectionFolder? = nil
    /// Owned by the session layout, so the selected message survives a fold or resize between layouts.
    @Binding var selectedMessage: MQTTMessage?
    @State private var autoScroll: Bool = true
    @State private var messageFilter = MessageFilterState()
    #if !os(macOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showStatusSheet: Bool = false
    /// With bars on a side of the display the connection status heads the content instead of a title-only top bar.
    @State private var barsAreVertical = false
    /// The selected message's payload as a screen of its own, where the list and payload do not sit side by side.
    @State private var isPayloadPushed = false
    /// Set when the payload screen closes itself because the layout turned side by side, so the selection stays.
    @State private var isClosingForSideBySide = false
    #endif

    @State private var list = MessageListState()

    private var listSelectionID: Binding<UUID?> {
        Binding(
            get: { selectedMessage?.id },
            set: { newID in
                selectedMessage = newID.flatMap { id in list.filteredMessages.first { $0.id == id } }
            }
        )
    }

    var body: some View {
        messageDetailContent
            .onChange(of: node) { _, _ in
                updateMessages()
            }
            .onChange(of: showAllDescendants) { _, _ in
                updateMessages()
            }
            .onChange(of: messageFilter) { _, _ in
                applyFilter()
            }
            .onAppear {
                updateMessages()
            }
            #if os(macOS)
            .focusedSceneValue(\.selectedMessage, selectedMessage)
            #else
            .toolbar {
                if horizontalSizeClass == .compact {
                    if !barsAreVertical {
                        ToolbarItem(placement: .principal) {
                            SessionToolbarContent(session: session, folder: folder, showStatusPopover: $showStatusSheet)
                        }
                    }

                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            session.showPublishPopover = true
                        } label: {
                            Label("Publish", systemImage: "paperplane")
                        }
                    }
                }
            }
            .onVerticalBarsChange { barsAreVertical = $0 != nil }
            .sheet(isPresented: $showStatusSheet) {
                ConnectionStatusSheet(session: session, folder: folder)
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
            #endif
    }

    @ViewBuilder
    private var messageDetailContent: some View {
        VStack(spacing: 0) {
            #if !os(macOS)
            if horizontalSizeClass == .compact && barsAreVertical {
                SessionToolbarContent(session: session, folder: folder, showStatusPopover: $showStatusSheet)
                    .padding(.vertical, 6)
                Divider()
            }
            #endif

            headerView

            Divider()

            #if os(macOS)
            HSplitView {
                messageListView
                    .frame(minWidth: 180, idealWidth: 250)

                payloadView
                    .frame(minWidth: 250)
            }
            #else
            // A plain stack sized by its frame keeps the safe area: a `Color` host extends under a vertical bar,
            // and the rows and payload laid out on it then run under the bar's buttons.
            // At a compact height (iPhone or folded iPhone Duo in landscape) the list and payload sit side by side.
            // Otherwise the narrow screen gives the list its whole height and a selected message's payload opens as a
            // screen of its own: stacked under the list, the payload left room for about one row.
            let sideBySide = isSideBySide
            HStack(spacing: 0) {
                messageListView
                    .frame(maxWidth: .infinity)
                if sideBySide {
                    Divider()
                    payloadView
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
            .navigationDestination(isPresented: $isPayloadPushed) {
                // The pushed screen closes itself on turning to a compact height: it is the visible view and always
                // sees the size class change, where the list it covers may not.
                PushedPayloadView(message: selectedMessage) {
                    isClosingForSideBySide = true
                }
            }
            .onChange(of: sideBySide, initial: true) { _, newValue in
                // Entering the list-only layout with a message selected (folded with one selected side by side, or
                // turned back from a compact height) opens its payload as its own screen, as a tap would.
                if !newValue && selectedMessage != nil { isPayloadPushed = true }
            }
            .onChange(of: isPayloadPushed) { _, newValue in
                // Back from the payload screen deselects, so tapping the same row opens it again. Closed by rotating to
                // side by side, the selection stays and its payload shows beside the list.
                guard !newValue else { return }
                if isClosingForSideBySide {
                    isClosingForSideBySide = false
                } else {
                    selectedMessage = nil
                }
            }

            if horizontalSizeClass == .compact {
                LogStatusBarView(logStore: LogStore.shared, connectionId: session.connection.id) {
                    session.showLogSheet = true
                }
            }
            #endif
        }
    }

    private var headerView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                if let node = node {
                    Text(node.fullPath)
                        #if os(macOS)
                        .font(.headline)
                        #else
                        .font(.subheadline)
                        #endif
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Group {
                        if messageFilter.isActive {
                            Label("\(list.filteredMessages.count) / \(list.currentMessages.count) messages", systemImage: "envelope")
                        } else {
                            Label("\(list.currentMessages.count) messages", systemImage: "envelope")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            #if os(macOS)
            Button {
                session.showPublishPopover.toggle()
            } label: {
                Label("Publish Message", systemImage: "paperplane")
            }
            .buttonStyle(.glassProminent)
            .fixedSize()
            .popover(isPresented: Bindable(session).showPublishPopover, arrowEdge: .bottom) {
                PublishPanelContent(session: session)
                    .frame(width: 500, height: 380)
            }
            #endif
        }
        #if os(macOS)
        .padding()
        #else
        .padding(.horizontal)
        .padding(.vertical, 8)
        #endif
    }

    private var messageListView: some View {
        VStack(spacing: 0) {
            MessageFilterBar(filter: $messageFilter)
            Divider()
            ScrollViewReader { proxy in
                List(selection: listSelection) {
                    ForEach(list.filteredMessages) { message in
                        messageRow(message)
                            .tag(message.id)
                            .columnListRowInsets(.horizontal)
                            .contextMenu { MessageContextMenu(message: message, session: session) }
                    }
                    Color.clear
                        .frame(height: 1)
                        .id("bottom-anchor")
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets())
                    }
                .listStyle(.plain)
                #if !os(macOS)
                // Lets the 1pt bottom anchor stay 1pt: at the default minimum row height it leaves an empty band below
                // the newest message, which the list scrolls to.
                .environment(\.defaultMinListRowHeight, 0)
                #endif
                // A List that first renders empty and is then populated keeps stale (single-line) row heights on macOS;
                // recreating it when it flips between empty and populated makes rows measure at full height.
                .id(list.filteredMessages.isEmpty)
                .defaultScrollAnchor(.bottom)
                .onChange(of: node) { _, _ in
                    selectedMessage = nil
                    autoScroll = true
                }
                .background {
                    MessageVersionObserver(
                        session: session,
                        autoScroll: $autoScroll,
                        onUpdate: { updateMessages() },
                        onScroll: { proxy.scrollTo("bottom-anchor", anchor: .bottom) }
                    )
                }
                .onChange(of: selectedMessage) { _, newValue in
                    if newValue != nil { autoScroll = false }
                }
                .onChange(of: autoScroll) { oldValue, newValue in
                    if !oldValue && newValue {
                        updateMessages()
                        if !list.filteredMessages.isEmpty {
                            Task { @MainActor in
                                proxy.scrollTo("bottom-anchor", anchor: .bottom)
                            }
                        }
                    }
                }
                .pendingMessagesBar {
                    PendingCountOverlay(
                        selectedNode: node,
                        showAllDescendants: showAllDescendants,
                        shownReceivedCount: list.shownReceivedCount,
                        autoScroll: autoScroll,
                        onShowNew: { updateMessages() },
                        onAutoScroll: {
                            selectedMessage = nil
                            autoScroll = true
                        }
                    )
                }
                #if os(macOS)
                .onExitCommand {
                    selectedMessage = nil
                    autoScroll = true
                }
                #endif
            }
        }
    }

    /// List selection marks the message whose payload shows beside the list. In the list-only layout the rows are
    /// buttons instead: a tap always opens the payload, also on a row selected before this screen appeared.
    private var listSelection: Binding<UUID?>? {
        #if os(macOS)
        listSelectionID
        #else
        isSideBySide ? listSelectionID : nil
        #endif
    }

    @ViewBuilder
    private func messageRow(_ message: MQTTMessage) -> some View {
        let row = MessageRowView(message: message, color: list.topicColors[message.topic] ?? .secondary)
            .transaction { $0.animation = nil }
        #if os(macOS)
        row
        #else
        if isSideBySide {
            row
        } else {
            Button {
                selectedMessage = message
                isPayloadPushed = true
            } label: {
                // The row's own colors, not the button tint.
                row.foregroundStyle(.primary)
            }
        }
        #endif
    }

    #if !os(macOS)
    /// At a compact height (iPhone or folded iPhone Duo in landscape) the list and payload sit side by side.
    private var isSideBySide: Bool {
        verticalSizeClass == .compact
    }
    #endif

    private var payloadView: some View {
        PayloadDisplayView(message: selectedMessage)
    }

    private func updateMessages() {
        list.refresh(node: node, includeDescendants: showAllDescendants, filter: messageFilter, session: session)
    }

    private func applyFilter() {
        list.applyFilter(messageFilter, session: session)
    }
}

#if !os(macOS)
/// A message's payload pushed as its own screen in the list-only layout. Turned to a compact height, where the list
/// and payload sit side by side, it closes itself.
private struct PushedPayloadView: View {
    let message: MQTTMessage?
    let onClosingForSideBySide: () -> Void
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PayloadDisplayView(message: message)
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: verticalSizeClass) { _, newValue in
                guard newValue == .compact else { return }
                onClosingForSideBySide()
                dismiss()
            }
    }
}
#endif
