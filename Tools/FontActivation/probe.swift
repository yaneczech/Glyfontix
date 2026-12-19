import CoreText
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(EXIT_FAILURE)
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 2, let action = arguments.first else {
    fail("Usage: font-activation-probe activate|deactivate <font-path> | visible <PostScript-name>")
}

if action == "visible" {
    let names = CTFontManagerCopyAvailablePostScriptNames() as? [String] ?? []
    guard names.contains(arguments[1]) else {
        fail("Font not visible: \(arguments[1])")
    }
    let font = CTFontCreateWithName(arguments[1] as CFString, 12, nil)
    let source = CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL
    print("Font visible: \(arguments[1])\(source.map { " [\($0.path)]" } ?? "")")
    exit(EXIT_SUCCESS)
}

guard action == "activate" || action == "deactivate" else {
    fail("Unknown action: \(action)")
}

let url = URL(fileURLWithPath: arguments[1]).standardizedFileURL
guard ["otf", "ttf"].contains(url.pathExtension.lowercased()) else {
    fail("Expected a local OTF or TTF file: \(url.path)")
}
let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] ?? []
let names = descriptors.compactMap { CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String }
guard !names.isEmpty else {
    fail("No font descriptors found: \(url.path)")
}

var error: Unmanaged<CFError>?
let succeeded: Bool
if action == "activate" {
    succeeded = CTFontManagerRegisterFontsForURL(url as CFURL, .session, &error)
} else {
    succeeded = CTFontManagerUnregisterFontsForURL(url as CFURL, .session, &error)
}

guard succeeded else {
    if let error = error?.takeRetainedValue() {
        let domain = (CFErrorGetDomain(error) as String?) ?? "Core Text"
        fail("\(action) failed [\(domain) \(CFErrorGetCode(error))]: \(CFErrorCopyDescription(error) as String)")
    }
    fail("\(action) failed without an error from Core Text")
}
print("\(action): \(Set(names).sorted().joined(separator: ", "))")
