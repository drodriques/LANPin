import Foundation

public struct NetworkProfile: Codable, Equatable {
    public var address = ""
    public var mask = ""
    public var router = ""
    public var port = 8082
    public var ssid = ""
    public var bssid = ""
    public var serviceID = ""

    public init() {}

    public func matches(ssid: String?, bssid: String?, serviceID: String?) -> Bool {
        !self.ssid.isEmpty && !self.bssid.isEmpty && !self.serviceID.isEmpty &&
        self.ssid == ssid && self.bssid.caseInsensitiveCompare(bssid ?? "") == .orderedSame &&
        self.serviceID == serviceID
    }

    public var hasValidIPv4Settings: Bool {
        guard let ip = Self.ipv4(address), let gateway = Self.ipv4(router),
              let subnet = Self.ipv4(mask) else { return false }
        let host = ~subnet
        guard subnet != 0, host >= 3, host & (host &+ 1) == 0,
              ip >> 24 != 0, ip >> 24 != 127, ip >> 24 < 224,
              ip & subnet == gateway & subnet, ip != gateway else { return false }
        return ip & host != 0 && ip & host != host &&
            gateway & host != 0 && gateway & host != host
    }

    public static func metroURL(address: String, port: Int) -> URL? {
        guard let ip = ipv4(address), ip >> 24 != 0, ip >> 24 != 127,
              ip >> 24 < 224, !(ip >> 16 == 0xA9FE),
              (1...65535).contains(port) else { return nil }
        return URL(string: "http://\(address):\(port)")
    }

    public static func isMetroStatus(_ body: Data, httpStatus: Int) -> Bool {
        httpStatus == 200 &&
        String(decoding: body, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines) == "packager-status:running"
    }

    private static func ipv4(_ value: String) -> UInt32? {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var result: UInt32 = 0
        for part in parts {
            guard let byte = UInt8(part), String(byte) == part else { return nil }
            result = result << 8 | UInt32(byte)
        }
        return result
    }
}
