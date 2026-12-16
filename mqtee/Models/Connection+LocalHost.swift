import Foundation

extension Connection {
    /// Whether `host` names a broker on this machine or a private network (loopback, RFC 1918,
    /// link-local, IPv6 unique-local, or an mDNS `.local` name), where subscribing to everything is cheap.
    nonisolated static func isLocalNetworkHost(_ host: String) -> Bool {
        let host = host.trimmingCharacters(in: .whitespaces).lowercased()
        if host == "localhost" || host.hasSuffix(".local") { return true }

        let octets = host.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt8($0) }
        if octets.count == 4 {
            switch (octets[0], octets[1]) {
            case (127, _), (10, _), (192, 168), (169, 254): return true
            case (172, 16...31): return true
            default: return false
            }
        }

        let address = host.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        guard address.contains(":") else { return false }
        return address == "::1" || address.hasPrefix("fc") || address.hasPrefix("fd") || address.hasPrefix("fe80:")
    }
}
