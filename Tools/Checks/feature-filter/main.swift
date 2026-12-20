// Checks the OpenType filter: several tags, all or any, layout test by positions, smart set compatibility.
// Run from the repository root (zsh):
//   sources=(Glyfontix/*.swift); sources=("${(@)sources:#Glyfontix/GlyfontixApp.swift}")
//   xcrun swiftc -swift-version 6 "${sources[@]}" Tools/Checks/feature-filter/main.swift -o /tmp/feature-filter-check && /tmp/feature-filter-check
import CoreText
import Foundation
var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }
let q = GlyphQuery(characters: "", feature: "ss01, onum+smcp ss01", anyFeature: true, sample: "x", language: nil)
check(q?.features == ["ss01", "onum", "smcp"] && q?.anyFeature == true, "parses several tags, once each")
check(GlyphQuery(characters: "", feature: "liga", anyFeature: true, sample: "", language: nil)?.anyFeature == false, "any needs two or more tags")
check(GlyphQuery(characters: "", feature: "lig", sample: "", language: nil) == nil, "an invalid tag fails the query")
let font = CTFontCreateWithName("HelveticaNeue" as CFString, 24, nil)
check(FontSearch.changesLayout("kern", of: "AVATAR", in: font), "kern counts by positions alone")
check(!FontSearch.changesLayout("ss19", of: "AVATAR", in: font), "a feature the font lacks changes nothing")
var set = SmartSet(name: "x", feature: "liga", featureAny: true)
let old = try! JSONDecoder().decode(SmartSet.self, from: #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Old","feature":"liga"}"#.data(using: .utf8)!)
check(old.feature == "liga" && old.featureAny == false, "an older set reads as before")
check(set.sameRules(as: SmartSet(name: "y", feature: "liga")), "any with one tag is the same rule")
set.feature = "liga onum"
check(!set.sameRules(as: SmartSet(name: "y", feature: "liga onum")), "any and all differ with two tags")
exit(failures == 0 ? 0 : 1)
