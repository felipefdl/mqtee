#if !os(macOS)
import SwiftUI

extension View {
    /// Reports the side of the display holding this view's bars, as on iPhone Duo, or nil with bars along the top.
    func onVerticalBarsChange(_ action: @escaping (HorizontalEdge?) -> Void) -> some View {
        background {
            if #available(iOS 27.1, *) {
                VerticalBarObserver(action: action)
            }
        }
    }
}

@available(iOS 27.1, *)
private struct VerticalBarObserver: View {
    var action: (HorizontalEdge?) -> Void
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onChange(of: toolbarVerticalEdge, initial: true) { _, edge in
                action(edge)
            }
    }
}
#endif
