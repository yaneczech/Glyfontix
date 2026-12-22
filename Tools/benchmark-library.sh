#!/bin/zsh
set -eu
cd "${0:A:h:h}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sources=(Glyfontix/*.swift)
sources=("${(@)sources:#Glyfontix/GlyfontixApp.swift}")
sources=("${(@)sources:#Glyfontix/LibraryModel.swift}")
# Append to a temporary copy to exercise the private production index without loading user data.
cp Glyfontix/LibraryModel.swift "$work/LibraryModel.swift"
cat >> "$work/LibraryModel.swift" <<'SWIFT'

@main struct LibraryBenchmark {
    @MainActor static func main() async {
        await LibraryModel(library: FontLibrary(root: URL.temporaryDirectory.appending(path: UUID().uuidString))).benchmark()
    }
}
extension LibraryModel {
    fileprivate func benchmark() async {
        let records = (0..<5000).map { i -> FontRecord in
            let name = "Family \(i / 4)"
            let style = ["Regular","Bold","Italic","Medium"][i % 4]
            let face = FontFace(family: name, style: style, postScriptName: "Family\(i / 4)-\(style)")
            return FontRecord(id: String(format: "%064x", i), originalName: face.postScriptName + ".ttf", format: .ttf, faces: [face])
        }
        let start = CFAbsoluteTimeGetCurrent()
        let index = ManagedSnapshot(LibrarySnapshot(records: records, unreadableItems: 0), library: library)
        print("Index ms", (CFAbsoluteTimeGetCurrent()-start)*1000)
        families = index.families
        familiesByName = index.byName
        activationIndex = index.activation
        libraryNameIndex = index.names
        normalizedLibraryPaths = index.paths
        let hits = Set(index.entries.keys)
        func measure(_ label: String, _ expected: Int, _ run: () -> [LibraryFamily]) {
            var times = [Double]()
            for i in 0...40 {
                // Each run works the result out anew; the app then keeps it until the data change.
                results.clear()
                let t = CFAbsoluteTimeGetCurrent()
                let result = run()
                if i > 0 { times.append((CFAbsoluteTimeGetCurrent()-t)*1000) }
                precondition(result.count == expected)
            }
            times.sort()
            print(label, "median / p95 ms", times[20], times[37])
        }
        measure("Empty",1250) { families(matching: "", tag: nil) }
        measure("Selective",1) { families(matching: "1249", tag: nil) }
        measure("Broad",1250) { families(matching: "fa", tag: nil) }
        measure("Glyph results",1250) { families(matching: "", tag: nil, glyphMatches: GlyphMatches(hits)) }
        measure("Inactive",1250) { families(matching: "", tag: nil, activation: [.off]) }
        measure("Selective + inactive",1) { families(matching: "1249", tag: nil, activation: [.off]) }
        func time(_ label: String, _ runs: Int = 21, _ run: () async -> Void) async {
            var times = [Double]()
            for i in 0...runs {
                let t = CFAbsoluteTimeGetCurrent()
                await run()
                if i > 0 { times.append((CFAbsoluteTimeGetCurrent()-t)*1000) }
            }
            times.sort()
            print(label, "median / max ms", times[runs/2], times[runs-1])
        }
        _ = families(matching: "", tag: nil, activation: [.off])
        await time("Inactive, kept") { _ = families(matching: "", tag: nil, activation: [.off]) }
        await time("Set bolt over the whole library") { _ = activation(of: families) }
        activeFiles = Set(index.normalizedFiles.shuffled().prefix(1000))
        await time("Activation index after a change") { updateActivationIndex() }
        let suggested = index.families.enumerated().map { i, family in
            PairProfile(family: "\(["Alba","Bora","Cedr","Dona","Erato"][i % 5])\(["Text","Sans","Wide","News","Book"][i / 5 % 5]) \(i)", category: i % 2 == 0 ? .sans : .serif, measurements: nil,
                        xHeight: 0.45 + Double(i % 13) / 100, capHeight: 0.7, width: 0.85 + Double(i % 17) / 50, darkness: 0.3,
                        faces: [FaceMetrics(id: "r", weight: 400, width: 5, italic: false)], vendor: nil, designer: nil,
                        stem: PairProfile.superfamily(of: "\(["Alba","Bora","Cedr","Dona","Erato"][i % 5])"), coverage: CharacterSet(charactersIn: "abc"))
        }
        await time("Pairing suggestions, off the main thread", 11) {
            _ = pairing.suggestions(for: suggested[0], role: .text, among: suggested, sample: "abc")
        }
        for source in ["Active URLs", "System faces"] {
            var times = [Double]()
            var count = 0
            for i in 0...10 {
                let t = CFAbsoluteTimeGetCurrent()
                if source == "Active URLs" { count = FontActivation.activeFiles().count }
                else { count = await fontSearch.systemFonts().count }
                if i > 0 { times.append((CFAbsoluteTimeGetCurrent()-t)*1000) }
            }
            print(source, count, "median / max ms", times.sorted()[5], times.max()!)
        }
    }
}
SWIFT
xcrun swiftc -O -j "$(sysctl -n hw.ncpu)" -swift-version 6 -parse-as-library "${sources[@]}" "$work/LibraryModel.swift" -o "$work/bench" 2> "$work/build" || { cat "$work/build"; exit 1; }
"$work/bench"
