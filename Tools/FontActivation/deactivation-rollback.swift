import CoreText
import Foundation

@main
struct DeactivationRollbackCheck {
    private enum ForcedError: Error {
        case deactivate, restore, activate
    }

    private struct Registry {
        var active: [URL: CTFontManagerScope]
        var attemptedRemovals: [URL] = []
        var attemptedRestorations: [URL] = []
        var failRemoval: URL?
        var failRestoration: URL?

        mutating func remove(_ file: URL) throws -> CTFontManagerScope {
            attemptedRemovals.append(file)
            if file == failRemoval { throw ForcedError.deactivate }
            guard let scope = active.removeValue(forKey: file) else {
                preconditionFailure("Tried removing an inactive font")
            }
            return scope
        }

        mutating func restore(_ file: URL, scope: CTFontManagerScope) throws {
            attemptedRestorations.append(file)
            if file == failRestoration { throw ForcedError.restore }
            active[file] = scope
        }
    }

    static func main() throws {
        let session = URL(fileURLWithPath: "/test/session.otf")
        let persistent = URL(fileURLWithPath: "/test/permanent.otf")
        let blocked = URL(fileURLWithPath: "/test/blocked.otf")
        let later = URL(fileURLWithPath: "/test/later.otf")
        let unrelated = URL(fileURLWithPath: "/test/unrelated.otf")
        let files = [session, persistent, blocked, later]
        let original: [URL: CTFontManagerScope] = [
            session: .session, persistent: .persistent, blocked: .session,
            later: .persistent, unrelated: .session
        ]

        var registry = Registry(active: original, failRemoval: blocked)
        do {
            try FontActivation.deactivate(files, unregister: { try registry.remove($0) },
                                          restore: { try registry.restore($0, scope: $1) })
            preconditionFailure("Expected a failure on the third font")
        } catch ForcedError.deactivate {
            precondition(registry.active == original)
            precondition(registry.attemptedRemovals == [session, persistent, blocked])
            precondition(registry.attemptedRestorations == [persistent, session])
            print("PASS Mid-batch failure restores both scopes and leaves later and unrelated fonts unchanged")
        }

        registry = Registry(active: original, failRemoval: blocked, failRestoration: persistent)
        do {
            try FontActivation.deactivate(files, unregister: { try registry.remove($0) },
                                          restore: { try registry.restore($0, scope: $1) })
            preconditionFailure("Expected a rollback failure")
        } catch FontActivation.Failure.rollback(let deactivation, let restoration) {
            precondition(!deactivation.isEmpty && restoration.count == 1)
            precondition(registry.attemptedRestorations == [persistent, session])
            precondition(registry.active == original.filter { $0.key != persistent })
            print("PASS A rollback error is reported and does not prevent other fonts from being restored")
        }

        registry = Registry(active: original)
        do {
            try FontActivation.replacing(files, unregister: { try registry.remove($0) },
                                          restore: { try registry.restore($0, scope: $1) }) {
                throw ForcedError.activate
            }
            preconditionFailure("Expected activation of the replacement to fail")
        } catch ForcedError.activate {
            precondition(registry.active == original)
            precondition(registry.attemptedRestorations == Array(files.reversed()))
            print("PASS Failed replacement activation restores every previous copy in its original scope")
        }

        registry = Registry(active: original)
        try FontActivation.deactivate(files, unregister: { try registry.remove($0) },
                                      restore: { try registry.restore($0, scope: $1) })
        precondition(registry.active == [unrelated: .session] && registry.attemptedRestorations.isEmpty)
        print("PASS Successful deactivation leaves unrelated fonts unchanged")
    }
}
