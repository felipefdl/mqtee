import SwiftUI

extension ConnectionManagerView {
    #if os(macOS)
    func perform(_ request: ConnectionCommands.Request) {
        switch request {
        case .connect(let connection): connectTo(connection)
        case .edit(let connection): connectionToEdit = connection
        case .duplicate(let connection): selectedConnectionId = store.duplicateConnection(connection).id
        case .delete(let connection): connectionPendingDeletion = connection
        case .importConnections: importConnections()
        case .exportConnections: exportConnections()
        case .resetAllData: showingResetSheet = true
        #if DEBUG
        case .resetAndAddSampleBrokers: resetAndAddSampleBrokers()
        #endif
        }
    }
    #endif

    func deleteConnection(_ connection: Connection) {
        if selectedConnectionId == connection.id {
            selectedConnectionId = nil
        }
        store.deleteConnection(connection)
    }

    /// Asks before deleting a connection: its saved credentials and message history go with it.
    func deleteConfirmation<Content: View>(_ content: Content) -> some View {
        content.confirmationDialog(
            "Delete \u{201C}\(connectionPendingDeletion?.name ?? "")\u{201D}?",
            isPresented: Binding(
                get: { connectionPendingDeletion != nil },
                set: { if !$0 { connectionPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: connectionPendingDeletion
        ) { connection in
            Button("Delete", role: .destructive) {
                deleteConnection(connection)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Its saved credentials and message history are removed too. This cannot be undone.")
        }
    }
}
