#if !os(macOS)
import SwiftUI

/// Columns of the regular-width session layout, chosen from the width the layout has rather than the device:
/// three columns (topics, messages, payload) only when each gets a usable width, otherwise topics beside the
/// messages stacked over the payload. The minimums are what stays readable: a message row keeps its topic, time and
/// a line of preview at 260pt, and the payload view switches to its compact header below 360pt.
nonisolated struct SessionColumnMetrics: Equatable {
    static let sidebarMinWidth: CGFloat = 220
    static let sidebarMaxWidth: CGFloat = 360
    static let listMinWidth: CGFloat = 260
    static let listMaxWidth: CGFloat = 420
    static let payloadMinWidth: CGFloat = 340

    let sidebarWidth: CGFloat

    init(width: CGFloat) {
        let preferred: CGFloat
        if width >= 1000 {
            preferred = width * 0.3
        } else {
            // A narrow width (iPhone Duo unfolded) gives the tree what the messages and payload leave beside each
            // other, less a point for the divider, up to 29%. Where they stack anyway (portrait), the tree takes up to
            // 40%, as long as the payload keeps its width. Either way three-level topic names read.
            let sideBySideRoom = width - Self.listMinWidth - Self.payloadMinWidth - 1
            preferred = sideBySideRoom >= Self.sidebarMinWidth
                ? min(width * 0.29, sideBySideRoom)
                : min(width * 0.4, width - Self.payloadMinWidth - 1)
        }
        sidebarWidth = min(max(preferred, Self.sidebarMinWidth), Self.sidebarMaxWidth)
    }

    /// Whether the message list and the payload both get a usable width side by side in `detailWidth`.
    static func fitsSideBySide(_ detailWidth: CGFloat) -> Bool {
        detailWidth >= listMinWidth + payloadMinWidth
    }

    static func listWidth(for detailWidth: CGFloat) -> CGFloat {
        min(max(detailWidth * 0.4, listMinWidth), listMaxWidth)
    }
}

/// Lengths of two panes split along one axis: `fraction` of the space goes to the first, each keeps its minimum
/// while the space allows, and the first gives way when it does not.
private nonisolated func splitLength(
    _ available: CGFloat,
    fraction: CGFloat,
    firstMin: CGFloat,
    secondMin: CGFloat
) -> CGFloat {
    max(min(max(available * fraction, firstMin), available - secondMin), 0)
}

/// Places `[first, separator, second]` top to bottom in the space proposed, the separator `separatorThickness`
/// tall. Sized from the proposal itself, so a fold, a rotation, or a resize never lays out against a stale
/// measurement.
private nonisolated func placeStacked(
    _ subviews: LayoutSubviews,
    in bounds: CGRect,
    fraction: CGFloat,
    firstMin: CGFloat,
    secondMin: CGFloat,
    separatorThickness: CGFloat
) {
    let firstHeight = splitLength(
        max(bounds.height - separatorThickness, 0),
        fraction: fraction,
        firstMin: firstMin,
        secondMin: secondMin
    )
    let secondY = bounds.minY + firstHeight + separatorThickness
    subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: firstHeight))
    subviews[1].place(
        at: CGPoint(x: bounds.minX, y: bounds.minY + firstHeight),
        proposal: ProposedViewSize(width: bounds.width, height: separatorThickness)
    )
    subviews[2].place(
        at: CGPoint(x: bounds.minX, y: secondY),
        proposal: ProposedViewSize(width: bounds.width, height: max(bounds.maxY - secondY, 0))
    )
}

/// The message list, a separator, and the payload of the regular-width session: side by side when both get a usable
/// width, otherwise the list stacked over the payload.
private struct SessionDetailLayout: Layout {
    static let stackedListFraction: CGFloat = 0.56
    static let stackedListMinHeight: CGFloat = 140
    static let stackedPayloadMinHeight: CGFloat = 220

    var separatorThickness: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else { return }
        guard SessionColumnMetrics.fitsSideBySide(bounds.width) else {
            // The payload column needs more with the publish panel pinned below it.
            let payloadMinHeight = subviews[2].sizeThatFits(ProposedViewSize(width: bounds.width, height: 0)).height
            placeStacked(
                subviews,
                in: bounds,
                fraction: Self.stackedListFraction,
                firstMin: Self.stackedListMinHeight,
                secondMin: max(Self.stackedPayloadMinHeight, payloadMinHeight),
                separatorThickness: separatorThickness
            )
            return
        }
        let listWidth = SessionColumnMetrics.listWidth(for: bounds.width)
        let payloadX = bounds.minX + listWidth + separatorThickness
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: listWidth, height: bounds.height))
        subviews[1].place(
            at: CGPoint(x: bounds.minX + listWidth, y: bounds.minY),
            proposal: ProposedViewSize(width: separatorThickness, height: bounds.height)
        )
        subviews[2].place(
            at: CGPoint(x: payloadX, y: bounds.minY),
            proposal: ProposedViewSize(width: max(bounds.maxX - payloadX, 0), height: bounds.height)
        )
    }
}

/// The payload over the pinned publish panel, split at `fraction` with the drag handle between them. The payload
/// keeps a readable minimum and the panel never takes more than `panelMaxShare` of the column: a long payload or a
/// short column scrolls the panel's editor inside it rather than squeezing the payload away.
private struct PublishSplitLayout: Layout {
    static let handleHeight: CGFloat = 12
    static let payloadMinHeight: CGFloat = 160
    static let panelMaxShare: CGFloat = 0.55
    /// The most of the panel's own minimum that the column reports upward as its minimum.
    static let panelReportedMinCap: CGFloat = 200

    var fraction: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = proposal.replacingUnspecifiedDimensions()
        guard subviews.count == 3 else { return size }
        let panelMin = min(panelMinHeight(subviews, width: size.width), Self.panelReportedMinCap)
        return CGSize(width: size.width, height: max(size.height, Self.payloadMinHeight + Self.handleHeight + panelMin))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else { return }
        let available = max(bounds.height - Self.handleHeight, 0)
        placeStacked(
            subviews,
            in: bounds,
            fraction: fraction,
            firstMin: max(Self.payloadMinHeight, available * (1 - Self.panelMaxShare)),
            secondMin: min(panelMinHeight(subviews, width: bounds.width), available * Self.panelMaxShare),
            separatorThickness: Self.handleHeight
        )
    }

    private func panelMinHeight(_ subviews: Subviews, width: CGFloat) -> CGFloat {
        subviews[2].sizeThatFits(ProposedViewSize(width: width, height: 0)).height
    }
}

extension TreeView {
    /// One hierarchy for every width: the topic sidebar keeps its identity, and with it the search text and the
    /// topic typed in the subscription bar, when a fold or a window resize changes the size class. The message list
    /// and payload keep theirs too when the layout switches between side by side and stacked.
    var adaptiveContent: some View {
        let isCompact = horizontalSizeClass != .regular
        let metrics = SessionColumnMetrics(width: layoutSize.width)
        return HStack(spacing: 0) {
            if isCompact || showSidebar {
                topicTreeSidebar(onCompactNavigate: isCompact ? { node in selectedNode = node } : nil)
                    .frame(width: isCompact ? nil : metrics.sidebarWidth)
            }
            if !isCompact {
                if showSidebar {
                    Divider()
                }
                regularDetail
            }
        }
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { newSize in
            layoutSize = newSize
        }
        .navigationDestination(item: isCompact ? $selectedNode : .constant(nil)) { node in
            MessageDetailView(
                node: node,
                session: session,
                showAllDescendants: showAllDescendants,
                folder: folder,
                selectedMessage: $selectedMessage
            )
        }
        .toolbar {
            if !isCompact {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        withAnimation { showSidebar.toggle() }
                    } label: {
                        Label("Toggle Sidebar", systemImage: "sidebar.left").labelStyle(.iconOnly)
                    }
                }
            }
        }
    }

    private var regularDetail: some View {
        SessionDetailLayout(separatorThickness: 1 / displayScale) {
            messageListPanel
                // Squeezed below its natural height, the list keeps its header and filter and loses rows.
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                .clipped()
            Rectangle()
                .fill(.separator)
            payloadColumn
        }
    }

    /// The payload, with the pinned publish panel below it. A plain stack keeps the safe area, so nothing in it runs
    /// under a vertical bar.
    @ViewBuilder
    private var payloadColumn: some View {
        if showPublishPanel {
            PublishSplitLayout(fraction: publishSplitRatio) {
                payloadDetailPanel
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                    .clipped()
                publishResizableDivider
                PublishPanelContent(session: session, isPinned: true) {
                    showPublishPanel = false
                }
                // No zero minimum: the layout reads the panel's own minimum, then caps its share of the column.
                .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
            // The drag handle turns its translation into a fraction of this height.
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newHeight in
                publishColumnHeight = newHeight
            }
        } else {
            payloadDetailPanel
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        }
    }

    private var publishResizableDivider: some View {
        Rectangle()
            .fill(.clear)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [.black.opacity(0.1), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 4)
                .allowsHitTesting(false)
            }
            .overlay {
                Capsule()
                    .fill(.quaternary)
                    .frame(width: 36, height: 4)
            }
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { value in
                        let newRatio = publishDragStartRatio + value.translation.height / publishColumnHeight
                        publishSplitRatio = min(max(newRatio, 0.15), 0.85)
                    }
                    .onEnded { _ in
                        publishDragStartRatio = publishSplitRatio
                    }
            )
    }
}
#endif
