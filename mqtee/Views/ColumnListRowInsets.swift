import SwiftUI

extension View {
    /// Row insets for lists that sit side by side in one window on iOS. Such a list takes the window's margins only
    /// on the edges that touch the window, so without these its rows run flush against the neighboring column.
    @ViewBuilder
    func columnListRowInsets(_ edges: Edge.Set) -> some View {
        #if os(macOS)
        self
        #else
        listRowInsets(edges, 16)
        #endif
    }
}
