// Checks which addresses the Google Fonts code may contact: HTTPS and Google's own hosts only, exactly.
// Run with Tools/run-checks.sh.
import Foundation

var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }

let cases: [(String, Bool)] = [
    ("https://fonts.gstatic.com/s/x.ttf", true), ("https://gstatic.com/x", true), ("https://FONTS.GSTATIC.COM/x", true),
    ("https://fonts.google.com/metadata/fonts", true), ("https://fonts.googleapis.com/css2?family=A", true),
    ("https://evilgstatic.com/x.ttf", false), ("https://gstatic.com.evil.com/x", false), ("http://fonts.gstatic.com/x.ttf", false),
    ("https://evil.com/fonts.google.com", false), ("https://fonts.google.com.evil.io/x", false), ("file:///etc/passwd", false)
]
for (address, expected) in cases { check(GoogleFontsNetwork.isTrusted(URL(string: address)!) == expected, address) }
exit(failures == 0 ? 0 : 1)
