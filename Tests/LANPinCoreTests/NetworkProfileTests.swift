import Foundation
import XCTest
import LANPinCore

final class NetworkProfileTests: XCTestCase {
    func testFixedAddressMustBeUsableAndOnRouterSubnet() {
        var profile = NetworkProfile()
        profile.mask = "255.255.255.0"
        profile.router = "192.0.2.1"
        profile.address = "192.0.2.10"
        XCTAssertTrue(profile.hasValidIPv4Settings)
        for address in ["192.0.2.1", "192.0.2.0", "192.0.2.255", "198.51.100.10"] {
            profile.address = address
            XCTAssertFalse(profile.hasValidIPv4Settings)
        }
        profile.address = "192.0.2.10"
        profile.mask = "255.255.0.255"
        XCTAssertFalse(profile.hasValidIPv4Settings)
    }

    func testSelfAssignedAddressCannotBeUsedAsFixedIP() {
        var profile = NetworkProfile()
        profile.address = "169.254.0.10"
        profile.mask = "255.255.255.0"
        profile.router = "169.254.0.1"
        XCTAssertFalse(profile.hasValidIPv4Settings)
    }

    func testRestoredDHCPWaitsForAnAddressAndAcceptsALateLease() {
        XCTAssertEqual(DHCPRestoreStatus(serviceID: "wifi", observedServiceID: "wifi",
                                         hasDHCPLease: false, elapsed: .seconds(1)), .waitingForAddress)
        XCTAssertEqual(DHCPRestoreStatus(serviceID: "wifi", observedServiceID: "wifi",
                                         hasDHCPLease: false, elapsed: .seconds(15)), .addressUnavailable)
        XCTAssertEqual(DHCPRestoreStatus(serviceID: "wifi", observedServiceID: "wifi",
                                         hasDHCPLease: true, elapsed: .seconds(20)), .addressReceived)
    }

    func testDHCPRestoreDoesNotCountAddressFromAnotherService() {
        XCTAssertEqual(DHCPRestoreStatus(serviceID: "wifi", observedServiceID: "other",
                                         hasDHCPLease: true, elapsed: .seconds(15)), .addressUnavailable)
    }

    func testHomeRequiresTheSavedAccessPointAndService() {
        var profile = NetworkProfile()
        profile.ssid = "Home"
        profile.bssid = "aa:bb:cc:dd:ee:ff"
        profile.serviceID = "wifi"
        XCTAssertTrue(profile.matches(ssid: "Home", bssid: "AA:BB:CC:DD:EE:FF", serviceID: "wifi"))
        XCTAssertFalse(profile.matches(ssid: "Home", bssid: nil, serviceID: "wifi"))
        XCTAssertFalse(profile.matches(ssid: "Family", bssid: profile.bssid, serviceID: "wifi"))
        XCTAssertFalse(profile.matches(ssid: "Home", bssid: profile.bssid, serviceID: "other"))
    }

    func testMetroAddressAndResponse() {
        XCTAssertEqual(NetworkProfile.metroURL(address: "192.0.2.10", port: 8082)?.absoluteString,
                       "http://192.0.2.10:8082")
        XCTAssertNil(NetworkProfile.metroURL(address: "169.254.1.2", port: 8082))
        XCTAssertNil(NetworkProfile.metroURL(address: "192.0.2.10", port: 65536))
        XCTAssertTrue(NetworkProfile.isMetroStatus(Data("packager-status:running\n".utf8), httpStatus: 200))
        XCTAssertFalse(NetworkProfile.isMetroStatus(Data("hello".utf8), httpStatus: 200))
        XCTAssertFalse(NetworkProfile.isMetroStatus(Data("packager-status:running".utf8), httpStatus: 404))
    }
}
