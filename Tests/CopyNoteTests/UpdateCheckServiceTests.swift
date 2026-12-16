import XCTest
@testable import CopyNote

final class UpdateCheckServiceTests: XCTestCase {

    func testSemanticVersionParsingAndComparison() throws {
        let v170 = try XCTUnwrap(SemanticVersion("1.7.0"))
        let v190 = try XCTUnwrap(SemanticVersion("v1.9.0"))
        let v1100 = try XCTUnwrap(SemanticVersion("v1.10.0"))
        let v180Beta = try XCTUnwrap(SemanticVersion("1.8.0-beta.1"))
        let v180 = try XCTUnwrap(SemanticVersion("1.8.0"))
        let v2 = try XCTUnwrap(SemanticVersion("V2.0"))

        XCTAssertLessThan(v170, v180Beta)
        XCTAssertLessThan(v180Beta, v180)
        XCTAssertLessThan(v190, v1100, "1.10.0 必须大于 1.9.0，不能按字典序比较")
        XCTAssertLessThan(v1100, v2)
        XCTAssertEqual(v2.displayString, "2.0.0")

        XCTAssertNil(SemanticVersion(""))
        XCTAssertNil(SemanticVersion("abc"))
        XCTAssertNil(SemanticVersion("1.2.3.4"))
    }

    @MainActor
    func testUpdateAvailableExtractsZipAssetURL() async {
        let payload = """
        {
          "tag_name": "v1.8.0",
          "name": "CopyNote v1.8.0",
          "body": "- 键盘流闭环\\n- 检查更新功能",
          "html_url": "https://github.com/demario1201-creator/CopyNote/releases/tag/v1.8.0",
          "published_at": "2026-12-16T09:00:00Z",
          "assets": [
            {
              "name": "CopyNote.zip",
              "browser_download_url": "https://github.com/demario1201-creator/CopyNote/releases/download/v1.8.0/CopyNote.zip"
            }
          ]
        }
        """.data(using: .utf8)!

        let checker = UpdateChecker(
            currentVersionProvider: { "1.7.0" },
            dataLoader: { req in
                let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (payload, resp)
            }
        )

        await checker.performCheck()

        guard case .updateAvailable(let release) = checker.state else {
            return XCTFail("Expected .updateAvailable, got \(checker.state)")
        }
        XCTAssertEqual(release.tagName, "v1.8.0")
        XCTAssertEqual(release.preferredDownloadURL.lastPathComponent, "CopyNote.zip")
        XCTAssertEqual(release.releaseURL.absoluteString,
                       "https://github.com/demario1201-creator/CopyNote/releases/tag/v1.8.0")
    }

    @MainActor
    func testUpToDateWhenRemoteMatchesOrOlder() async {
        let payload = """
        {
          "tag_name": "v1.7.0",
          "html_url": "https://github.com/demario1201-creator/CopyNote/releases/tag/v1.7.0"
        }
        """.data(using: .utf8)!

        let checker = UpdateChecker(
            currentVersionProvider: { "1.7.0" },
            dataLoader: { req in
                let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (payload, resp)
            }
        )

        await checker.performCheck()
        XCTAssertEqual(checker.state, .upToDate(currentVersion: "1.7.0"))
    }

    @MainActor
    func testNotFound404TreatedAsUpToDate() async {
        let checker = UpdateChecker(
            currentVersionProvider: { "1.7.0" },
            dataLoader: { req in
                let resp = HTTPURLResponse(url: req.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!
                return (Data(), resp)
            }
        )

        await checker.performCheck()
        XCTAssertEqual(checker.state, .upToDate(currentVersion: "1.7.0"))
    }

    @MainActor
    func testRateLimitAndMalformedJSONReturnFailedState() async {
        let rateLimited = UpdateChecker(
            currentVersionProvider: { "1.7.0" },
            dataLoader: { req in
                let resp = HTTPURLResponse(url: req.url!, statusCode: 403, httpVersion: nil, headerFields: nil)!
                return (Data(), resp)
            }
        )
        await rateLimited.performCheck()
        if case .failed(let msg) = rateLimited.state {
            XCTAssertFalse(msg.isEmpty)
        } else {
            XCTFail("Expected .failed on HTTP 403")
        }

        let malformed = UpdateChecker(
            currentVersionProvider: { "1.7.0" },
            dataLoader: { req in
                let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (Data("not json".utf8), resp)
            }
        )
        await malformed.performCheck()
        if case .failed = malformed.state {
            // expected
        } else {
            XCTFail("Expected .failed on malformed JSON")
        }
    }
}
