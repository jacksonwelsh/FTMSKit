import XCTest
@testable import FTMSKit

final class DeviceKindTests: XCTestCase {

    func testKickrPlain() {
        XCTAssertEqual(DeviceKind.detect(name: "KICKR 0123"), .wahooKickr)
    }

    func testKickrCore() {
        XCTAssertEqual(DeviceKind.detect(name: "KICKR CORE A1B2"), .wahooKickr)
    }

    func testKickrBike() {
        XCTAssertEqual(DeviceKind.detect(name: "KICKR BIKE 9876"), .wahooKickr)
    }

    func testKickrMove() {
        XCTAssertEqual(DeviceKind.detect(name: "KICKR MOVE 4242"), .wahooKickr)
    }

    func testKickrSnap() {
        XCTAssertEqual(DeviceKind.detect(name: "KICKR SNAP DEAD"), .wahooKickr)
    }

    func testCaseInsensitive() {
        XCTAssertEqual(DeviceKind.detect(name: "Kickr Core ABCD"), .wahooKickr)
        XCTAssertEqual(DeviceKind.detect(name: "kickr 0001"),      .wahooKickr)
    }

    func testNonKickrIsGeneric() {
        XCTAssertEqual(DeviceKind.detect(name: "TACX NEO 2T"),     .generic)
        XCTAssertEqual(DeviceKind.detect(name: "Saris H3"),        .generic)
        XCTAssertEqual(DeviceKind.detect(name: "Some Other Bike"), .generic)
    }

    func testEmptyAndNilAreGeneric() {
        XCTAssertEqual(DeviceKind.detect(name: nil), .generic)
        XCTAssertEqual(DeviceKind.detect(name: ""),  .generic)
    }

    func testPrefixOnly() {
        // Must start with KICKR — substrings elsewhere shouldn't trigger.
        XCTAssertEqual(DeviceKind.detect(name: "MyKICKR"), .generic)
    }
}

// MARK: -

final class SpinDownCommandTests: XCTestCase {

    func testRawValues() {
        // Per FTMS spec (Spin Down Control Procedure parameter)
        XCTAssertEqual(SpinDownCommand.start.rawValue,  0x01)
        XCTAssertEqual(SpinDownCommand.ignore.rawValue, 0x02)
    }
}
