import Foundation

enum CampusNetwork {
    private static let campusDNS: Set<String> = ["202.115.39.6", "202.115.39.9"]

    private static func hasCampusDNS(_ value: String) -> Bool {
        value.split(whereSeparator: { !$0.isNumber && $0 != "." })
            .contains { campusDNS.contains(String($0)) }
    }

    static func matchesCurrentRoute(run: (String, [String]) -> String = systemOutput) -> Bool {
        let route = run("/sbin/route", ["-n", "get", portalHost])
        guard let row = route.split(separator: "\n").first(where: {
            $0.trimmingCharacters(in: .whitespaces).hasPrefix("interface:")
        }) else { return false }
        let device = row.drop(while: { $0 != ":" }).dropFirst().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !device.isEmpty else { return false }

        // getoption can return just the first address in a multi-server DHCP option.
        let packet = run("/usr/sbin/ipconfig", ["getpacket", device])
        let servers = packet.split(separator: "\n").first {
            $0.split(whereSeparator: { $0.isWhitespace || $0 == "(" || $0 == ":" }).first == "domain_name_server"
        }
        if let servers, hasCampusDNS(String(servers)) { return true }
        return hasCampusDNS(run("/usr/sbin/ipconfig", ["getoption", device, "domain_name_server"]))
    }

    // Re-read both the route and the lease each time; either can change during association.
    static func waitForLease(check: () -> Bool = { matchesCurrentRoute() },
                             sleep: (TimeInterval) -> Void = Thread.sleep(forTimeInterval:)) -> Bool {
        if check() { return true }
        for delay in [0.4, 0.8, 1.2, 1.6] {
            sleep(delay)
            if check() { return true }
        }
        return false
    }
}
