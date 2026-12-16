import Observation

/// Menu commands for the focused window's connection manager: a command posts a request and the manager
/// performs it. A reference type keeps the focused value stable across renders; closures never compare equal,
/// so a closure focused value would invalidate the menu bar on every update.
@MainActor
@Observable
final class ConnectionCommands {
    enum Request: Equatable {
        case connect(Connection)
        case edit(Connection)
        case duplicate(Connection)
        case delete(Connection)
        case importConnections
        case exportConnections
        case resetAllData
        #if DEBUG
        case resetAndAddSampleBrokers
        #endif
    }

    var pending: Request?

    func send(_ request: Request) {
        pending = request
    }
}
