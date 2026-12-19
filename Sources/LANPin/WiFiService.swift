import CoreWLAN
import Foundation
import Security
import SystemConfiguration
import SystemConfiguration.SCDynamicStoreCopyDHCPInfo

struct NetworkStatus {
    var ssid: String?
    var bssid: String?
    var serviceID: String?
    var address: String?
    var mask: String?
    var router: String?
    var mode: String?
    var hasRestore = false
    var recoveryIssue: String?
    var hasDHCPLease = false

    var hasUsableDHCPSettings: Bool {
        guard hasDHCPLease, let address, let mask, let router else { return false }
        var settings = NetworkProfile()
        settings.address = address
        settings.mask = mask
        settings.router = router
        return settings.hasValidIPv4Settings
    }
}

private struct RestoreRecord: Codable {
    let serviceID: String
    let originalIPv4: Data
    let profile: NetworkProfile
}

actor WiFiService {
    private let receiptURL: URL
    private var authorization: AuthorizationRef?

    init() {
        receiptURL = URL.applicationSupportDirectory
            .appendingPathComponent("LANPin", isDirectory: true)
            .appendingPathComponent("restore-ipv4.plist")
    }

    deinit {
        if let authorization { AuthorizationFree(authorization, []) }
    }

    func status() -> NetworkStatus {
        var result = Self.readStatus()
        do {
            result.hasRestore = try restoreRecord() != nil
        } catch {
            result.recoveryIssue = "The saved DHCP restore record could not be read. Restore DHCP in System Settings."
        }
        return result
    }

    func restoreIfAway() throws -> String? {
        guard let record = try restoreRecord() else { return nil }
        let current = Self.readStatus()
        guard !record.profile.matches(ssid: current.ssid, bssid: current.bssid,
                                      serviceID: current.serviceID) else { return nil }
        return try restore(record, interactive: false)
    }

    func apply(_ profile: NetworkProfile) throws {
        guard try restoreRecord() == nil else { throw NetworkChangeError("Restore DHCP before applying another address.") }
        try checkHome(profile)
        let prefs = try lockedPreferences(interactive: true)
        defer { SCPreferencesUnlock(prefs) }
        try checkHome(profile)

        let ipv4 = try ipv4Protocol(in: prefs, serviceID: profile.serviceID)
        let previous = SCNetworkProtocolGetConfiguration(ipv4) as? [String: Any] ?? [:]
        guard mode(of: previous) == (kSCValNetIPv4ConfigMethodDHCP as String) else {
            throw NetworkChangeError("The Wi-Fi service must be using DHCP before LANPin can apply a fixed IP.")
        }
        let original = try PropertyListSerialization.data(fromPropertyList: previous, format: .binary, options: 0)
        let record = RestoreRecord(serviceID: profile.serviceID, originalIPv4: original, profile: profile)
        try FileManager.default.createDirectory(at: receiptURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try PropertyListEncoder().encode(record).write(to: receiptURL, options: .atomic)
        try save(manualConfiguration(profile), to: ipv4, preferences: prefs)
    }

    func restore() throws -> String? {
        guard let record = try restoreRecord() else { return nil }
        return try restore(record, interactive: true)
    }

    private func restore(_ record: RestoreRecord, interactive: Bool) throws -> String {
        let prefs = try lockedPreferences(interactive: interactive)
        defer { SCPreferencesUnlock(prefs) }
        let ipv4 = try ipv4Protocol(in: prefs, serviceID: record.serviceID)
        let previous = try PropertyListSerialization.propertyList(from: record.originalIPv4, format: nil)
        guard let original = previous as? [String: Any] else {
            throw NetworkChangeError("The saved DHCP configuration is invalid.")
        }
        let current = SCNetworkProtocolGetConfiguration(ipv4) as? [String: Any] ?? [:]
        if mode(of: current) == (kSCValNetIPv4ConfigMethodDHCP as String),
           !NSDictionary(dictionary: original).isEqual(to: current) {
            // The user already restored DHCP with different settings in System Settings.
            try FileManager.default.removeItem(at: receiptURL)
            return record.serviceID
        }
        if !NSDictionary(dictionary: original).isEqual(to: current) {
            let expected = manualConfiguration(record.profile)
            guard expected.allSatisfy({ key, value in
                guard let actual = current[key] as? NSObject, let intended = value as? NSObject else { return false }
                return actual == intended
            }) else {
                throw NetworkChangeError("Wi-Fi settings changed outside LANPin. Set Configure IPv4 to Using DHCP in System Settings.")
            }
        }
        try save(original, to: ipv4, preferences: prefs)
        try FileManager.default.removeItem(at: receiptURL)
        return record.serviceID
    }

    private func checkHome(_ profile: NetworkProfile) throws {
        let current = Self.readStatus()
        guard current.hasUsableDHCPSettings else {
            throw NetworkChangeError("Fixed IP requires a DHCP lease with an IPv4 address, subnet mask, and router.")
        }
        guard profile.matches(ssid: current.ssid, bssid: current.bssid, serviceID: current.serviceID),
              current.router == profile.router, current.mask == profile.mask,
              profile.hasValidIPv4Settings else {
            throw NetworkChangeError("Connect to the saved home access point and verify the IPv4 settings.")
        }
    }

    private func restoreRecord() throws -> RestoreRecord? {
        do {
            return try PropertyListDecoder().decode(RestoreRecord.self, from: Data(contentsOf: receiptURL))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }

    private func lockedPreferences(interactive: Bool) throws -> SCPreferences {
        if authorization == nil {
            var reference: AuthorizationRef?
            guard AuthorizationCreate(nil, nil, [], &reference) == errAuthorizationSuccess else {
                throw NetworkChangeError("Could not create a macOS authorization session.")
            }
            authorization = reference
        }
        guard let authorization else { throw NetworkChangeError("macOS authorization is unavailable.") }
        let flags: AuthorizationFlags = interactive ? [.extendRights, .interactionAllowed] : []
        let result = "system.preferences.network".withCString { name in
            var item = AuthorizationItem(name: name, valueLength: 0, value: nil, flags: 0)
            return withUnsafeMutablePointer(to: &item) { pointer in
                var rights = AuthorizationRights(count: 1, items: pointer)
                return AuthorizationCopyRights(authorization, &rights, nil, flags, nil)
            }
        }
        guard result == errAuthorizationSuccess else {
            throw NetworkChangeError(interactive
                ? "The network change was canceled or macOS did not authorize it."
                : "Automatic restore needs authorization. Choose Restore Automatic (DHCP).")
        }
        guard let prefs = SCPreferencesCreateWithAuthorization(nil, "LANPin" as CFString, nil, authorization),
              SCPreferencesLock(prefs, false) else {
            throw NetworkChangeError("Could not lock Wi-Fi settings. Try again.")
        }
        return prefs
    }

    private func ipv4Protocol(in prefs: SCPreferences, serviceID: String) throws -> SCNetworkProtocol {
        guard let service = SCNetworkServiceCopy(prefs, serviceID as CFString),
              let interface = SCNetworkServiceGetInterface(service),
              SCNetworkInterfaceGetInterfaceType(interface) == kSCNetworkInterfaceTypeIEEE80211,
              let ipv4 = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeIPv4) else {
            throw NetworkChangeError("The saved Wi-Fi service no longer exists. Use System Settings to check IPv4.")
        }
        return ipv4
    }

    private func save(_ config: [String: Any], to ipv4: SCNetworkProtocol, preferences: SCPreferences) throws {
        guard SCNetworkProtocolSetConfiguration(ipv4, config as CFDictionary),
              SCPreferencesCommitChanges(preferences),
              SCPreferencesApplyChanges(preferences) else {
            throw NetworkChangeError("macOS could not finish applying the network change. Use Restore Automatic (DHCP) to recover.")
        }
    }

    private func mode(of config: [String: Any]) -> String? {
        config[kSCPropNetIPv4ConfigMethod as String] as? String
    }

    private func manualConfiguration(_ profile: NetworkProfile) -> [String: Any] {
        [
            kSCPropNetIPv4ConfigMethod as String: kSCValNetIPv4ConfigMethodManual as String,
            kSCPropNetIPv4Addresses as String: [profile.address],
            kSCPropNetIPv4SubnetMasks as String: [profile.mask],
            kSCPropNetIPv4Router as String: profile.router
        ]
    }

    private static func readStatus() -> NetworkStatus {
        let wifi = CWWiFiClient.shared().interface()
        var status = NetworkStatus(ssid: wifi?.ssid(), bssid: wifi?.bssid())
        guard let wifi, wifi.powerOn(), let name = wifi.interfaceName,
              let prefs = SCPreferencesCreate(nil, "LANPin" as CFString, nil),
              let set = SCNetworkSetCopyCurrent(prefs),
              let services = SCNetworkSetCopyServices(set) as? [SCNetworkService],
              let store = SCDynamicStoreCreate(nil, "LANPin" as CFString, nil, nil) else { return status }

        let candidates = services.filter {
            SCNetworkServiceGetEnabled($0) && SCNetworkServiceGetInterface($0)
                .flatMap { SCNetworkInterfaceGetBSDName($0) as String? } == name
        }
        let primary = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString)
            as? [String: Any]
        let primaryID = primary?["PrimaryService"] as? String
        let service = candidates.first { (SCNetworkServiceGetServiceID($0) as String?) == primaryID }
            ?? (candidates.count == 1 ? candidates.first : nil)
        guard let service, let id = SCNetworkServiceGetServiceID(service) as String? else { return status }
        status.serviceID = id
        let ipv4 = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeIPv4)
            .flatMap { SCNetworkProtocolGetConfiguration($0) as? [String: Any] }
        status.mode = ipv4?[kSCPropNetIPv4ConfigMethod as String] as? String
        let active = SCDynamicStoreCopyValue(store, "State:/Network/Service/\(id)/IPv4" as CFString)
            as? [String: Any]
        status.address = (active?[kSCPropNetIPv4Addresses as String] as? [String])?.first
        status.mask = (active?[kSCPropNetIPv4SubnetMasks as String] as? [String])?.first
        status.router = active?[kSCPropNetIPv4Router as String] as? String
        if status.mode == (kSCValNetIPv4ConfigMethodDHCP as String),
           let address = status.address, NetworkProfile.isUsableIPv4(address),
           let info = SCDynamicStoreCopyDHCPInfo(store, id as CFString),
           DHCPInfoGetLeaseStartTime(info) != nil {
            let expiration = DHCPInfoGetLeaseExpirationTime(info)
            status.hasDHCPLease = expiration.map { CFDateGetAbsoluteTime($0) > CFAbsoluteTimeGetCurrent() } ?? true
        }
        return status
    }
}

struct NetworkChangeError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
