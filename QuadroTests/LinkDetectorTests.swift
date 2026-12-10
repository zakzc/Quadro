import Foundation
import Testing
@testable import Quadro

@Suite struct LinkDetectorTests {
    // R9
    @Test func detectsHttpAndHttpsLinks() {
        let urls = LinkDetector.links(in: "see https://example.com/a and http://example.org now")
        #expect(urls.map(\.absoluteString) == ["https://example.com/a", "http://example.org"])
    }

    @Test func ignoresOtherSchemes() {
        #expect(LinkDetector.links(in: "javascript:alert(1)").isEmpty)
        #expect(LinkDetector.links(in: "file:///etc/passwd").isEmpty)
        #expect(LinkDetector.links(in: "mailto:someone@example.com").isEmpty)
        #expect(LinkDetector.links(in: "ftp://example.com/file").isEmpty)
    }

    @Test func attributedTextLinksOnlyTheUrl() {
        let text = LinkDetector.attributedText("go to https://example.com today")
        let linked = text.runs.filter { $0.link != nil }
        #expect(linked.count == 1)
        #expect(linked.first?.link?.absoluteString == "https://example.com")
        #expect(String(text.characters) == "go to https://example.com today")
    }

    @Test func plainTextHasNoLinks() {
        let text = LinkDetector.attributedText("nothing to see")
        #expect(text.runs.allSatisfy { $0.link == nil })
    }
}
