import XCTest
@testable import WachCore

final class PartnerRouteTests: XCTestCase {
    func testOffUsesSpeaker() {
        XCTAssertEqual(PartnerRoute.resolve(mode: .off, watchAvailable: true, headphonesConnected: true), .speaker)
    }

    func testWatchPreferredWhenAvailable() {
        XCTAssertEqual(PartnerRoute.resolve(mode: .watch, watchAvailable: true, headphonesConnected: true), .watch)
    }

    func testWatchFallsBackToHeadphonesThenVibration() {
        XCTAssertEqual(PartnerRoute.resolve(mode: .watch, watchAvailable: false, headphonesConnected: true), .headphones)
        XCTAssertEqual(PartnerRoute.resolve(mode: .watch, watchAvailable: false, headphonesConnected: false), .vibration)
    }

    func testHeadphonesWithoutHeadphonesVibrates() {
        XCTAssertEqual(PartnerRoute.resolve(mode: .headphones, watchAvailable: true, headphonesConnected: false), .vibration)
    }

    func testLastResortIsQuietTone() {
        XCTAssertEqual(PartnerRoute.resolve(mode: .vibration, watchAvailable: false, headphonesConnected: false,
                                            canVibrate: false), .quietTone)
        XCTAssertTrue(PartnerRoute.quietTone.playsSound)
        XCTAssertFalse(PartnerRoute.watch.playsSound)
    }
}
