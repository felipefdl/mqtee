import SwiftUI

enum SidebarMode {
    case topics
    case subscriptions
}

struct TreeView: View {
    @Bindable var session: SessionStore
    var folder: ConnectionFolder? = nil
    @Binding var showPublishPanel: Bool
    @State var selectedNode: TopicNode?
    @State var showAllDescendants: Bool = true
    @State var sidebarMode: SidebarMode =
        ProcessInfo.processInfo.arguments.contains("--screenshot-subscriptions") ? .subscriptions : .topics
    @State var selectedMessage: MQTTMessage?
    @State var autoScroll: Bool = true
    #if !os(macOS)
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.displayScale) var displayScale
    @State var showSidebar: Bool = true
    @State var publishSplitRatio: CGFloat = 0.5
    @State var publishDragStartRatio: CGFloat = 0.5
    @State var publishColumnHeight: CGFloat = 0
    /// Size the session layout has: its width decides how many columns fit.
    @State var layoutSize: CGSize = .zero
    #endif

    var body: some View {
        treeContent
            .background {
                TreeVersionObserver(
                    session: session,
                    selectedNode: $selectedNode
                )
            }
            // A selected message belongs to its topic: cleared here, where every layout sees the topic change, also
            // leaving a topic pushed on a narrow screen, so reopening it never inherits an earlier selection.
            .onChange(of: selectedNode) { _, _ in
                selectedMessage = nil
            }
    }

    var messageListPanel: some View {
        MessageListPanel(
            session: session,
            selectedNode: selectedNode,
            showAllDescendants: showAllDescendants,
            selectedMessage: $selectedMessage,
            autoScroll: $autoScroll
        )
    }

    @ViewBuilder
    private var treeContent: some View {
        #if os(macOS)
        NavigationSplitView {
            topicTreeSidebar()
                .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 340)
        } detail: {
            HSplitView {
                messageListPanel
                    .frame(minWidth: 220, idealWidth: 300, maxWidth: 420)
                VSplitView {
                    payloadDetailPanel
                        .frame(minWidth: 300, idealWidth: 520)
                        .layoutPriority(1)
                    if showPublishPanel {
                        PublishPanelContent(session: session, isPinned: true) {
                            showPublishPanel = false
                        }
                        .frame(minHeight: 240, idealHeight: 325)
                    }
                }
            }
        }
        .focusedSceneValue(\.sidebarMode, $sidebarMode)
        .focusedSceneValue(\.selectedTopicNode, selectedNode)
        .focusedSceneValue(\.selectedMessage, selectedMessage)
        #else
        adaptiveContent
        #endif
    }

    func topicTreeSidebar(onCompactNavigate: ((TopicNode) -> Void)? = nil) -> some View {
        VStack(spacing: 0) {
            if sidebarMode == .topics {
                TopicListContent(
                    session: session,
                    selectedNode: $selectedNode,
                    showAllDescendants: $showAllDescendants,
                    onCompactNavigate: onCompactNavigate
                )
            } else {
                Divider()
                SubscriptionListContent(session: session)
            }

            Divider()

            SidebarSegmentBar(
                session: session,
                sidebarMode: $sidebarMode
            )

            SubscriptionBar(
                mqttVersion: session.connection.mqttVersion,
                onSubscribe: { topic, qos, noLocal, retainAsPublished, retainHandling in
                    session.subscribe(
                        to: topic,
                        qos: qos,
                        noLocal: noLocal,
                        retainAsPublished: retainAsPublished,
                        retainHandling: retainHandling
                    )
                }
            )
        }
    }

}

private struct SubscriptionListContent: View {
    @Bindable var session: SessionStore

    var body: some View {
        if session.subscriptions.isEmpty {
            ContentUnavailableView {
                Label("No Subscriptions", systemImage: "antenna.radiowaves.left.and.right")
                    .foregroundStyle(.secondary)
            } description: {
                Text("Subscribe to a topic using the bar below")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                ForEach(session.subscriptions) { subscription in
                    SubscriptionRow(subscription: subscription) {
                        session.unsubscribe(from: subscription.id)
                    }
                    .columnListRowInsets(.trailing)
                    .contextMenu {
                        Button("Copy Topic", systemImage: "doc.on.doc") {
                            MessageExportService.copyToClipboard(subscription.topic)
                        }

                        Divider()

                        Button("Clear Messages", systemImage: "trash") {
                            session.clearMessagesForSubscription(subscription)
                        }
                    }
                }
            }
            #if os(macOS)
            .listStyle(.sidebar)
            #else
            .listStyle(.plain)
            #endif
        }
    }
}

// Zero-size view isolating topicTree observation from the TreeView body.
// Prevents treeVersion/hasMessages changes from invalidating the entire view hierarchy.
private struct TreeVersionObserver: View {
    var session: SessionStore
    @Binding var selectedNode: TopicNode?

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onChange(of: session.topicTree.hasMessages) { _, hasMessages in
                if !hasMessages {
                    selectedNode = nil
                }
            }
    }
}

#Preview {
    TreeView(session: SessionStore.preview(), showPublishPanel: .constant(false))
        .frame(width: 900, height: 600)
}
