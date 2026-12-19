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
    private var attemptedAwayRestore = false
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

    var canApply: Bool {
        isHome && profile.hasValidIPv4Settings && status.mode == "DHCP" &&
            !status.hasRestore && status.recoveryIssue == nil && !busy
    }

    func requestLocation() {
        location.requestWhenInUseAuthorization()
    }

    func homeDraft() -> NetworkProfile? {
        guard let ssid = status.ssid, let bssid = status.bssid,
              let serviceID = status.serviceID, let address = status.address,
              let mask = status.mask, let router = status.router, status.mode == "DHCP" else { return nil }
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
        guard !busy else { return }
        busy = true
        message = nil
        let draft = profile
        Task {
            do {
                if enabled {
                    try await wifi.apply(draft)
                    message = "Fixed IPv4 saved. macOS may take a moment to reconnect."
                } else {
                    try await wifi.restore()
                    message = "Automatic IPv4 restored."
                }
            } catch {
                message = error.localizedDescription
            }
            status = await wifi.status()
            busy = false
        }
    }

    func copyMetroURL() {
        guard let metroURL else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(metroURL.absoluteString, forType: .string)
    }

    private func refresh() async {
        guard !busy else { return }
        status = await wifi.status()
        guard !busy else { return }
        if isHome || !status.hasRestore { attemptedAwayRestore = false }
        if status.hasRestore && !isHome && !attemptedAwayRestore {
            attemptedAwayRestore = true
            busy = true
            do {
                try await wifi.restoreIfAway()
                message = "Home network left. Automatic IPv4 restored."
            } catch {
                message = error.localizedDescription
            }
            status = await wifi.status()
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
