import AppKit
import CoreLocation
import SwiftUI

@main
struct LANPinApp: App {
    @StateObject private var model = LANPinModel()

    var body: some Scene {
        MenuBarExtra {
            StatusView(model: model)
        } label: {
            Image("FixedAddressMenu")
                .renderingMode(.template)
                .accessibilityLabel("LANPin")
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class LANPinModel: ObservableObject {
    @Published private(set) var status = NetworkStatus()
    @Published private(set) var metroStatus = "Waiting for network"
    @Published private(set) var busy = false
    @Published private(set) var message: String?
    @Published private(set) var profile: NetworkProfile

    private let wifi = WiFiService()
    private let location = CLLocationManager()
    private var monitoring: Task<Void, Never>?
    private var canRestoreOnDeparture = false
    private var attemptedAwayRestore = false
    private var dhcpRestore: (serviceID: String, startedAt: ContinuousClock.Instant)?
    private let session: URLSession

    init() {
        profile = UserDefaults.standard.data(forKey: "networkProfile")
            .flatMap { try? JSONDecoder().decode(NetworkProfile.self, from: $0) } ?? NetworkProfile()
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2
        config.timeoutIntervalForResource = 3
        config.urlCache = nil
        session = URLSession(configuration: config, delegate: LocalMetroProbe(), delegateQueue: nil)
        monitoring = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    var isHome: Bool {
        profile.matches(ssid: status.ssid, bssid: status.bssid, serviceID: status.serviceID)
    }

    var metroURL: URL? {
        status.address.flatMap { NetworkProfile.metroURL(address: $0, port: profile.port) }
    }

    var isFixedIPEnabled: Bool {
        status.hasRestore && status.mode == "Manual"
    }

    var fixedIPDisabledReason: String? {
        if busy { return "A Wi-Fi settings change is in progress." }
        if let issue = status.recoveryIssue { return issue }
        if isFixedIPEnabled { return nil }
        if status.hasRestore { return "Finish restoring DHCP before applying a fixed IP." }
        if status.serviceID == nil { return "Connect to Wi-Fi to configure a fixed IP." }
        if status.ssid == nil || status.bssid == nil {
            return "Connect to Wi-Fi and allow Wi-Fi name access so LANPin can recognize the home access point."
        }
        if status.mode != "DHCP" { return "Set Configure IPv4 to Using DHCP in System Settings first." }
        if !status.hasDHCPLease { return "Waiting for an IPv4 address from DHCP on this Wi-Fi network." }
        if !status.hasUsableDHCPSettings { return "Fixed IP requires a usable DHCP address, subnet mask, and router." }
        if profile.ssid.isEmpty { return "Save this Wi-Fi as Home in Configure Home Network & Metro." }
        if !isHome { return "Connect to the saved home access point to use fixed IP." }
        if !profile.hasValidIPv4Settings || status.router != profile.router || status.mask != profile.mask {
            return "Update the saved home IPv4 settings in Configure Home Network & Metro."
        }
        return nil
    }

    func requestLocation() {
        location.requestWhenInUseAuthorization()
    }

    func homeDraft() -> NetworkProfile? {
        guard status.hasUsableDHCPSettings, let ssid = status.ssid, let bssid = status.bssid,
              let serviceID = status.serviceID, let address = status.address,
              let mask = status.mask, let router = status.router else { return nil }
        var draft = profile
        draft.ssid = ssid
        draft.bssid = bssid
        draft.serviceID = serviceID
        draft.address = address
        draft.mask = mask
        draft.router = router
        return draft
    }

    func save(_ draft: NetworkProfile) {
        guard let data = try? JSONEncoder().encode(draft) else { return }
        UserDefaults.standard.set(data, forKey: "networkProfile")
        profile = draft
        metroStatus = "Checking…"
    }

    func setFixed(_ enabled: Bool) {
        guard !busy, enabled ? fixedIPDisabledReason == nil && !isFixedIPEnabled : status.hasRestore else { return }
        busy = true
        message = nil
        dhcpRestore = nil
        let draft = profile
        Task {
            do {
                if enabled {
                    try await wifi.apply(draft)
                    canRestoreOnDeparture = true
                    attemptedAwayRestore = false
                    message = "Fixed IPv4 saved. macOS may take a moment to reconnect."
                } else if let serviceID = try await wifi.restore() {
                    beginMonitoringDHCP(for: serviceID)
                }
            } catch {
                message = error.localizedDescription
            }
            updateStatus(await wifi.status())
            busy = false
        }
    }

    private func beginMonitoringDHCP(for serviceID: String) {
        canRestoreOnDeparture = false
        dhcpRestore = (serviceID, ContinuousClock.now)
    }

    private func updateStatus(_ current: NetworkStatus) {
        status = current
        guard let restore = dhcpRestore else { return }
        switch DHCPRestoreStatus(serviceID: restore.serviceID, observedServiceID: current.serviceID,
                                 hasDHCPLease: current.hasDHCPLease,
                                 elapsed: restore.startedAt.duration(to: .now)) {
        case .waitingForAddress:
            message = "Automatic IPv4 is enabled. Waiting for a DHCP address…"
        case .addressUnavailable:
            message = "Automatic IPv4 is enabled. No DHCP address received yet."
        case .addressReceived:
            message = "Automatic IPv4 is enabled. DHCP supplied a Wi-Fi address."
            dhcpRestore = nil
        }
    }

    func copyMetroURL() {
        guard let metroURL else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(metroURL.absoluteString, forType: .string)
    }

    private func refresh() async {
        guard !busy else { return }
        let current = await wifi.status()
        guard !busy else { return }
        updateStatus(current)
        if !status.hasRestore { canRestoreOnDeparture = false }
        if isHome { attemptedAwayRestore = false }
        if canRestoreOnDeparture && status.hasRestore && !isHome && !attemptedAwayRestore {
            attemptedAwayRestore = true
            busy = true
            do {
                if let serviceID = try await wifi.restoreIfAway() {
                    beginMonitoringDHCP(for: serviceID)
                } else {
                    attemptedAwayRestore = false
                }
            } catch {
                message = error.localizedDescription
            }
            updateStatus(await wifi.status())
            busy = false
        }
        guard let url = metroURL else {
            metroStatus = "No Wi-Fi IPv4 address"
            return
        }
        let result: String
        do {
            let (data, response) = try await session.data(from: url.appendingPathComponent("status"))
            let running = NetworkProfile.isMetroStatus(data, httpStatus: (response as? HTTPURLResponse)?.statusCode ?? 0)
            result = running ? "Running" : "Unexpected /status response"
        } catch {
            result = "Not reachable"
        }
        if metroURL == url && !busy { metroStatus = result }
    }
}

private final class LocalMetroProbe: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
