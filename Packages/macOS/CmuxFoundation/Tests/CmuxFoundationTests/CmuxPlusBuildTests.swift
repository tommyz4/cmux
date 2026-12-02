import Foundation
import Testing
@testable import CmuxFoundation

@Suite struct CmuxPlusBuildTests {
    @Test func detectsPlusFromBundleIdentifierOrEnvironment() {
        #expect(CmuxPlusBuild.detect(bundleIdentifier: "com.cmuxterm.app.debug.plus", environment: [:]))
        #expect(CmuxPlusBuild.detect(bundleIdentifier: "com.cmuxterm.app.debug.dogfood", environment: ["CMUX_PLUS_BUILD": "1"]))
        #expect(CmuxPlusBuild.detect(bundleIdentifier: nil, environment: ["CMUX_BUNDLE_ID": "com.cmuxterm.app.debug.plus"]))
        #expect(!CmuxPlusBuild.detect(bundleIdentifier: nil, environment: ["CMUX_BUNDLE_ID": "com.cmuxterm.app"]))
        #expect(!CmuxPlusBuild.detect(bundleIdentifier: "com.cmuxterm.app", environment: [:]))
        #expect(!CmuxPlusBuild.detect(bundleIdentifier: "com.cmuxterm.app.debug.plusminus", environment: ["CMUX_PLUS_BUILD": "0"]))
    }

    @Test func parsesPlusVersionsAndReleaseTags() {
        #expect(CmuxPlusVersion("0.65.2-plus.2") == CmuxPlusVersion(base: [0, 65, 2], plusRevision: 2))
        #expect(CmuxPlusVersion(releaseTag: "plus-v0.66.0-plus.1") == CmuxPlusVersion(base: [0, 66, 0], plusRevision: 1))
        #expect(CmuxPlusVersion(releaseTag: "v0.66.0") == nil)
        #expect(CmuxPlusVersion("0.65.2") == nil)
        #expect(CmuxPlusVersion("0.65.x-plus.1") == nil)
        #expect(CmuxPlusVersion("0.65.2-plus.2")?.description == "0.65.2-plus.2")
    }

    @Test func ordersByUpstreamVersionThenPlusRevision() throws {
        let a = try #require(CmuxPlusVersion("0.65.2-plus.2"))
        let b = try #require(CmuxPlusVersion("0.65.2-plus.10"))
        let c = try #require(CmuxPlusVersion("0.65.10-plus.1"))
        let d = try #require(CmuxPlusVersion("0.66-plus.1"))
        #expect(a < b)
        #expect(b < c)
        #expect(c < d)
        #expect(CmuxPlusVersion("0.65-plus.1") == CmuxPlusVersion("0.65.0-plus.1"))
        #expect(CmuxPlusVersion("0.65-plus.1")?.description == "0.65.0-plus.1")
    }

    @Test func picksNewestPublishedPlusReleaseFromFeed() throws {
        let json = """
        [
          {"tag_name": "plus-v0.65.2-plus.2", "html_url": "https://github.com/tommyz4/cmux/releases/tag/plus-v0.65.2-plus.2", "draft": false, "prerelease": false},
          {"tag_name": "plus-v0.70.0-plus.1", "html_url": "https://example.com/draft", "draft": true, "prerelease": false},
          {"tag_name": "plus-v0.69.0-plus.1", "html_url": "https://example.com/pre", "draft": false, "prerelease": true},
          {"tag_name": "v0.99.0", "html_url": "https://example.com/upstream", "draft": false, "prerelease": false},
          {"tag_name": "plus-v0.66.1-plus.1", "html_url": "https://github.com/tommyz4/cmux/releases/tag/plus-v0.66.1-plus.1", "draft": false, "prerelease": false}
        ]
        """
        let latest = try #require(CmuxPlusReleaseFeed.latestRelease(fromReleasesJSON: Data(json.utf8)))
        #expect(latest.version.description == "0.66.1-plus.1")
        #expect(latest.pageURL.absoluteString == "https://github.com/tommyz4/cmux/releases/tag/plus-v0.66.1-plus.1")
    }

    @Test func reportsUpdateOnlyWhenFeedIsNewer() throws {
        let installed = try #require(CmuxPlusVersion("0.66.1-plus.1"))
        let same = CmuxPlusRelease(version: installed, pageURL: CmuxPlusBuild.releasesURL)
        let newer = CmuxPlusRelease(version: try #require(CmuxPlusVersion("0.66.1-plus.2")), pageURL: CmuxPlusBuild.releasesURL)
        #expect(!CmuxPlusReleaseFeed.isUpdate(same, over: installed))
        #expect(CmuxPlusReleaseFeed.isUpdate(newer, over: installed))
        // An app without a recorded Plus version cannot tell, so any release is offered.
        #expect(CmuxPlusReleaseFeed.isUpdate(same, over: nil))
    }
}
