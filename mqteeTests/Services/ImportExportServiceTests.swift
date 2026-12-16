import Testing
import Foundation
@testable import MQTee

@Suite("ImportExportService", .serialized)
@MainActor
struct ImportExportServiceTests {

    @Test("an imported connection keeps the exported connection's settings")
    func importKeepsSettings() throws {
        let exported = Connection(
            name: "Jordan Park Broker",
            host: "broker.example.com",
            port: 8883,
            mqttVersion: .v5,
            keepAlive: 30,
            useTLS: true,
            allowInsecureTLS: true,
            persistSession: false,
            autoSubscribe: true
        )
        let document = ExportDocument(
            folders: [],
            connections: [ExportedConnection(connection: exported, credentials: nil)]
        )
        let store = ConnectionStore()
        let existingIds = Set(store.connections.map(\.id))

        let count = ImportExportService.performImport(
            document: document, store: store, importCredentials: false, folderStrategy: .flatten
        )
        let imported = try #require(store.connections.first { !existingIds.contains($0.id) })
        defer { store.deleteConnection(imported) }

        #expect(count == 1)
        #expect(imported.id != exported.id)
        #expect(imported.host == exported.host && imported.port == exported.port)
        #expect(imported.mqttVersion == .v5 && imported.keepAlive == 30)
        #expect(imported.useTLS && imported.allowInsecureTLS)
        #expect(imported.persistSession == false)
        #expect(imported.autoSubscribe)
    }
}
