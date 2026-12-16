import XCTest
@testable import CopyNote

final class EdgeSnapAndWindowStateTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "com.vividz.CopyNote.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDownWithError() throws {
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
        try super.tearDownWithError()
    }

    // MARK: - EdgeSnapService

    func testSnapNearLeftAndRightEdges() {
        let vf = CGRect(x: 0, y: 0, width: 1440, height: 900)

        let leftCandidate = CGRect(x: 10, y: 300, width: 56, height: 220)
        let leftSnap = EdgeSnapService.snap(forWindowFrame: leftCandidate, visibleFrame: vf, restWidth: 56)
        XCTAssertEqual(leftSnap?.edge, .left)
        XCTAssertEqual(leftSnap?.peekFrame.minX, 0)
        XCTAssertEqual(leftSnap?.peekFrame.width, EdgeSnapService.peekWidth)

        let rightCandidate = CGRect(x: 1390, y: 300, width: 56, height: 220)
        let rightSnap = EdgeSnapService.snap(forWindowFrame: rightCandidate, visibleFrame: vf, restWidth: 56)
        XCTAssertEqual(rightSnap?.edge, .right)
        XCTAssertEqual(rightSnap?.peekFrame.maxX, vf.maxX)

        // 位于屏幕正中央，超出吸附容差
        let centerCandidate = CGRect(x: 680, y: 300, width: 56, height: 220)
        XCTAssertNil(EdgeSnapService.snap(forWindowFrame: centerCandidate, visibleFrame: vf, restWidth: 56))
    }

    func testFramesClampVerticalBoundsAndReframe() {
        let vf = CGRect(x: 0, y: 50, width: 1440, height: 800)
        let tooHigh = EdgeSnapService.frames(for: .right, y: 9999, visibleFrame: vf, height: 220, restWidth: 56)
        XCTAssertEqual(tooHigh.restFrame.maxY, vf.maxY, accuracy: 0.01)

        let tooLow = EdgeSnapService.frames(for: .left, y: -500, visibleFrame: vf, height: 220, restWidth: 56)
        XCTAssertEqual(tooLow.restFrame.minY, vf.minY, accuracy: 0.01)

        let smallerScreen = CGRect(x: 0, y: 0, width: 1280, height: 700)
        let reframed = EdgeSnapService.reframe(tooHigh, visibleFrame: smallerScreen, width: 56, height: 220)
        XCTAssertEqual(reframed.edge, .right)
        XCTAssertLessThanOrEqual(reframed.restFrame.maxY, smallerScreen.maxY)
    }

    // MARK: - WindowStateStore

    func testWindowStatePersistenceAndInvalidFrameRejection() {
        let store = WindowStateStore(defaults: defaults)
        XCTAssertNil(store.loadMainWindowFrame())
        XCTAssertFalse(store.isPinned)
        XCTAssertNil(store.loadMiniPosition())

        // 过小无效 frame 不应写入
        store.saveMainWindowFrame(CGRect(x: 0, y: 0, width: 56, height: 220))
        XCTAssertNil(store.loadMainWindowFrame())

        let validFrame = CGRect(x: 120, y: 180, width: 460, height: 580)
        store.saveMainWindowFrame(validFrame)
        store.isPinned = true
        store.saveMiniPosition(edge: .left, y: 320)

        XCTAssertEqual(store.loadMainWindowFrame(), validFrame)
        XCTAssertTrue(store.isPinned)
        let mini = store.loadMiniPosition()
        XCTAssertEqual(mini?.edge, .left)
        XCTAssertEqual(mini?.y ?? -1, 320, accuracy: 0.01)
    }

    func testValidatedFrameFallsBackWhenOffscreen() {
        let mainScreen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let offscreenSaved = CGRect(x: 3000, y: 200, width: 500, height: 600)

        let fallback = WindowStateStore.validatedFrame(
            offscreenSaved,
            availableVisibleFrames: [mainScreen],
            fallbackVisibleFrame: mainScreen
        )
        XCTAssertEqual(fallback.width, 500)
        XCTAssertEqual(fallback.height, 600)
        XCTAssertEqual(fallback.midX, mainScreen.midX, accuracy: 0.01)
        XCTAssertEqual(fallback.midY, mainScreen.midY, accuracy: 0.01)

        let onscreenSaved = CGRect(x: 100, y: 120, width: 480, height: 540)
        let kept = WindowStateStore.validatedFrame(
            onscreenSaved,
            availableVisibleFrames: [mainScreen],
            fallbackVisibleFrame: mainScreen
        )
        XCTAssertEqual(kept, onscreenSaved)
    }
}
