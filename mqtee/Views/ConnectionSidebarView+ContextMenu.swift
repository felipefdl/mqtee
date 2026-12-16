import SwiftUI

extension ConnectionSidebarView {
    @ViewBuilder
    func connectionContextMenu(for connection: Connection) -> some View {
        Button {
            onConnect(connection)
        } label: {
            Label("Connect", systemImage: "bolt.fill")
        }
        .disabled(ActiveConnectionTracker.shared.isActive(connection.id))

        Divider()

        Button {
            onEdit(connection)
        } label: {
            Label("Edit", systemImage: "pencil")
        }

        Button {
            let duplicate = store.duplicateConnection(connection)
            selectedConnectionId = duplicate.id
        } label: {
            Label("Duplicate", systemImage: "plus.square.on.square")
        }

        Menu("Move to Folder") {
            Button {
                store.moveConnection(connection, to: nil)
            } label: {
                HStack {
                    if connection.folderId == nil {
                        Image(systemName: "checkmark")
                    }
                    Text("None")
                }
            }

            Divider()

            ForEach(store.sortedFolders) { folder in
                Button {
                    store.moveConnection(connection, to: folder)
                } label: {
                    HStack {
                        if connection.folderId == folder.id {
                            Image(systemName: "checkmark")
                        }
                        Circle()
                            .fill(folder.color.color)
                            .frame(width: 8, height: 8)
                        Text(folder.name)
                    }
                }
            }
        }

        Button {
            onExportConnection(connection)
        } label: {
            Label("Export...", systemImage: "square.and.arrow.up")
        }

        Divider()

        Button(role: .destructive) {
            onDelete(connection)
        } label: {
            Label("Delete...", systemImage: "trash")
        }
    }
}
