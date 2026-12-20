// Checks release version ordering and that only this project's GitHub pages are opened. Run with Tools/run-checks.sh.
import Foundation

var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }

let newer: [(String, String)] = [
    ("0.2.1", "0.2.0"), ("0.3.0", "0.2.9"), ("1.0.0", "0.9.9"), ("v0.10.0", "0.9.0"), ("0.2.0.1", "0.2.0"),
    ("1.0.0", "1.0.0-beta.1"), ("1.0.0-beta.2", "1.0.0-beta.1"), ("1.0.0-beta.11", "1.0.0-beta.2"), ("1.0.0-rc.1", "1.0.0-beta.9")
]
for (a, b) in newer {
    check(ReleaseVersion.isNewer(a, than: b), "\(a) is newer than \(b)")
    check(!ReleaseVersion.isNewer(b, than: a), "\(b) is not newer than \(a)")
}
for same in [("0.2.0", "0.2.0"), ("v0.2.0", "0.2.0"), ("0.2", "0.2.0"), ("1.0.0-beta.1", "1.0.0-beta.1")] {
    check(!ReleaseVersion.isNewer(same.0, than: same.1), "\(same.0) equals \(same.1)")
}
for junk in ["", "latest", "1.x", "v"] { check(!ReleaseVersion.isNewer(junk, than: "0.2.0"), "junk \"\(junk)\" is ignored") }

let pages: [(String, Bool)] = [
    ("https://github.com/yaneczech/Glyfontix/releases/tag/v0.3.0", true),
    ("http://github.com/yaneczech/Glyfontix/releases", false),
    ("https://github.com.evil.com/yaneczech/Glyfontix/releases", false),
    ("https://evil.com/github.com/yaneczech/Glyfontix/", false),
    ("https://github.com/someoneelse/Glyfontix/releases", false),
    ("https://github.com/yaneczech/Glyfontix-evil/releases", false)
]
for (address, expected) in pages { check(PublishedRelease.isTrustedPage(URL(string: address)!) == expected, address) }

let good = #"{"tag_name":"v0.3.0","body":"Notes","html_url":"https://github.com/yaneczech/Glyfontix/releases/tag/v0.3.0","draft":false,"prerelease":false}"#
check(PublishedRelease.decode(Data(good.utf8))?.version == "0.3.0", "decodes a release")
let evil = #"{"tag_name":"v9.0.0","html_url":"https://evil.com/x"}"#
check(PublishedRelease.decode(Data(evil.utf8))?.page == PublishedRelease.releasesPage, "untrusted page falls back to the releases page")
check(PublishedRelease.decode(Data(#"{"tag_name":"v9.0.0","prerelease":true}"#.utf8)) == nil, "pre-releases are skipped")
check(PublishedRelease.decode(Data("not json".utf8)) == nil, "garbage is rejected")
exit(failures == 0 ? 0 : 1)
