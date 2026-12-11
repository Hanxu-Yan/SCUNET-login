import Foundation

// Optional, read-only integration check on a Mac running ClashX Pro.
if CommandLine.arguments.contains("--inspect") {
    let control = MacClash()
    print("ClashX Pro running: \(control.instance != nil), system proxy: \(try control.state())")
    exit(0)
}

final class FakeClash: ClashControl {
    var instance: String? = "first launch"
    var current: ProxyState = .clash
    var switches = 0
    var denied = false
    var failObservation = false
    func state() throws -> ProxyState { current }
    func toggle() throws {
        if denied { throw ProxyIssue("permission denied") }
        switches += 1
        current = current == .clash ? .off : .clash
    }
    func wait(for state: ProxyState) throws {
        if failObservation { throw ProxyIssue("timed out") }
        precondition(current == state)
    }
}

func expectFailure(_ action: () throws -> Void) {
    do { try action(); fatalError("Expected an error") } catch {}
}

let domain = "SCUNET.tests." + UUID().uuidString
let storage = UserDefaults(suiteName: domain)!
defer { storage.removePersistentDomain(forName: domain) }
let control = FakeClash()
let session = ProxySession(control: control, defaults: storage)

for initial: ProxyState in [.off, .other] {
    control.current = initial
    try session.pause()
    try session.restore()
    precondition(control.switches == 0 && control.current == initial)
}
control.instance = nil
control.current = .clash
try session.pause()
try session.restore()
precondition(control.switches == 0)
control.instance = "first launch"

try session.pause()
precondition(control.current == .off)
try session.restore()
try session.restore()
precondition(control.switches == 2 && control.current == .clash)

control.denied = true
expectFailure { try session.pause() }
try session.restore()
precondition(control.switches == 2 && control.current == .clash)
control.denied = false

control.failObservation = true
expectFailure { try session.pause() }
control.failObservation = false
control.denied = true
expectFailure { try session.restore() }
control.denied = false
// A fresh session reads the pending restoration after a failed attempt or app exit.
let reopened = ProxySession(control: control, defaults: storage)
try reopened.restore()
precondition(control.switches == 4 && control.current == .clash)

try session.pause()
control.current = .clash // The user turned the proxy on themselves.
try session.restore()
precondition(control.switches == 5)
try session.pause()
control.current = .other // Another app now handles the system proxy.
expectFailure { try session.restore() }
precondition(control.switches == 6 && control.current == .other)
control.instance = "second launch" // Do not change a newly launched Clash process.
control.current = .off
try session.restore()
precondition(control.switches == 6 && control.current == .off)
print("Proxy state and recovery checks passed.")
