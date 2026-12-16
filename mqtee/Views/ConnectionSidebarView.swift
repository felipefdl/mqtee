//
//  ConnectionSidebarView.swift
//  mqtee
//

import SwiftUI

struct ConnectionSidebarView: View {
    @Bindable var store: ConnectionStore
    @Binding var selectedConnectionId: Connection.ID?
    var onConnect: (Connection) -> Void
    var onEdit: (Connection) -> Void
    var onExportConnection: (Connection) -> Void
    var onNewConnection: () -> Void
    var onImport: () -> Void
    var onExport: () -> Void
    var onShowSettings: () -> Void = {}
    var onDelete: (Connection) -> Void
    /// True when the split view shows the sidebar alone, so it carries the welcome content itself.
    var isCollapsed: Bool = false

    @State private var showingFolderManager = false

    private var addMenu: some View {
        Menu {
            Button(action: onNewConnection) {
                Label("New Connection", systemImage: "plus")
            }
            Button(action: onImport) {
                Label("Import", systemImage: "square.and.arrow.down")
            }

            Divider()

            Button {
                showingFolderManager = true
            } label: {
                Label("Folders", systemImage: "folder")
            }
        } label: {
            Label("Add", systemImage: "plus")
        } primaryAction: {
            onNewConnection()
        }
    }

    var body: some View {
        List(selection: $selectedConnectionId) {
            if !store.connections.isEmpty {
                // Connections not in any folder
                if isCollapsed {
                    ForEach(store.unfolderedConnections) { connection in
                        connectionRow(connection, folderColor: .gray)
                    }
                } else if !store.unfolderedConnections.isEmpty {
                    Section("Connections") {
                        ForEach(store.unfolderedConnections) { connection in
                            connectionRow(connection, folderColor: .gray)
                        }
                    }
                }

                // Folder sections
                ForEach(store.sortedFolders) { folder in
                    Section {
                        ForEach(store.connections(in: folder)) { connection in
                            connectionRow(connection, folderColor: folder.color.color)
                        }
                    } header: {
                        folderSectionHeader(folder)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        #if os(macOS)
        // On the list, not above the sidebar: the Folders sheet hangs off the sidebar, and a handler above it would
        // take Escape from the sheet's Done button.
        .onKeyPress(.escape) {
            guard selectedConnectionId != nil else { return .ignored }
            selectedConnectionId = nil
            return .handled
        }
        #endif
        .overlay {
            if store.connections.isEmpty {
                if store.isSyncing {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Syncing with iCloud...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if isCollapsed {
                    VStack(spacing: 32) {
                        Spacer()

                        VStack(spacing: 20) {
                            Image("MQTeeLogo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 96, height: 96)
                                .foregroundStyle(.primary)

                            VStack(spacing: 6) {
                                HStack(spacing: 0) {
                                    Text("Welcome to ")
                                        .font(.largeTitle)
                                        .fontWeight(.semibold)
                                    AppNameText(size: .largeTitle)
                                }

                                Text("Your MQTT companion")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        HStack(spacing: 12) {
                            Button(action: onNewConnection) {
                                Label("New Connection", systemImage: "plus.circle")
                            }
                            .buttonStyle(.glass)

                            Button(action: onImport) {
                                Label("Import", systemImage: "square.and.arrow.down")
                            }
                            .buttonStyle(.glass)
                        }

                        Spacer()

                        Text(Bundle.main.appVersion)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .padding(.bottom, 6)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ContentUnavailableView {
                        Label("No Connections", systemImage: "server.rack")
                            .foregroundStyle(.secondary)
                    } description: {
                        Text("Add a connection to get started")
                    } actions: {
                        Button(action: onNewConnection) {
                            Label("New Connection", systemImage: "plus.circle")
                        }
                        .buttonStyle(.glassProminent)
                    }
                }
            }
        }
        .navigationTitle(store.connections.isEmpty && isCollapsed ? "" : "Connections")
        #if !os(macOS)
        // Beside the detail, the bar would squeeze the title between its buttons ("Connectio…"); the large title
        // under the bar already names the list.
        .toolbar(removing: isCollapsed ? nil : .title)
        #endif
        .toolbar {
            #if !os(macOS)
            ToolbarItem(placement: .topBarLeading) {
                Button(action: onShowSettings) {
                    Label("Settings", systemImage: "gear")
                }
            }
            #endif
            #if os(macOS)
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(action: onNewConnection) {
                        Label("New Connection", systemImage: "plus")
                    }
                    Button {
                        showingFolderManager = true
                    } label: {
                        Label("Folders", systemImage: "folder")
                    }
                } label: {
                    Label("Add", systemImage: "plus")
                } primaryAction: {
                    onNewConnection()
                }
            }
            #else
            ToolbarItemGroup(placement: .primaryAction) {
                if !isCollapsed || !store.connections.isEmpty {
                    addMenu
                }
            }
            #endif
        }
        .sheet(isPresented: $showingFolderManager) {
            FolderManagerSheet(store: store)
        }
    }

    // MARK: - Connection Row

    @ViewBuilder
    private func connectionRow(_ connection: Connection, folderColor: Color) -> some View {
        ConnectionRowView(connection: connection, folderColor: folderColor)
            .tag(connection.id)
            .contextMenu {
                connectionContextMenu(for: connection)
            }
    }

    // MARK: - Folder Section Header

    private func folderSectionHeader(_ folder: ConnectionFolder) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(folder.color.color)
                .frame(width: 8, height: 8)
            Text(folder.name)
        }
        .contextMenu {
            Menu("Color") {
                ForEach(FolderColor.allCases, id: \.self) { color in
                    Button {
                        var updated = folder
                        updated.color = color
                        store.updateFolder(updated)
                    } label: {
                        HStack {
                            Image(systemName: folder.color == color ? "checkmark.circle.fill" : "circle.fill")
                            Text(color.localizedName)
                        }
                    }
                }
            }

            Divider()

            Button(role: .destructive) {
                store.deleteFolder(folder)
            } label: {
                Label("Delete Folder", systemImage: "trash")
            }
        }
    }
}
