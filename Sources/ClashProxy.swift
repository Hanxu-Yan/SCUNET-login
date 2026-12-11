import AppKit
import SystemConfiguration

enum ProxyState { case off, clash, other }

struct ProxyIssue: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

protocol ClashControl {
    var instance: String? { get }
    func state() throws -> ProxyState
    func toggle() throws
    func wait(for state: ProxyState) throws
}

struct MacClash: ClashControl {
    private var running: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.west2online.ClashXPro").first
    }

    var instance: String? {
        guard let app = running, let launch = app.launchDate else { return nil }
        return "\(app.processIdentifier)/\(launch.timeIntervalSinceReferenceDate)"
    }

    func state() throws -> ProxyState {
        guard let settings = SCDynamicStoreCopyProxies(nil) as? [String: Any] else {
            throw ProxyIssue("无法读取 macOS 系统代理设置。")
        }
        if ["ProxyAutoConfigEnable", "ProxyAutoDiscoveryEnable", "FTPEnable", "RTSPEnable", "GopherEnable"]
            .contains(where: { settings[$0] as? Int == 1 }) { return .other }
        let enabled = ["HTTP", "HTTPS", "SOCKS"].filter { settings[$0 + "Enable"] as? Int == 1 }
        guard !enabled.isEmpty else { return .off }
        guard let app = running else { return .other }
        let sockets = systemOutput("/usr/sbin/lsof", ["-nP", "-a", "-p", String(app.processIdentifier),
                                                      "-iTCP", "-sTCP:LISTEN", "-Fn"])
        guard !sockets.isEmpty else { throw ProxyIssue("无法核对 ClashX Pro 的本地代理端口。") }
        let listeners = Set(sockets.split(separator: "\n").filter { $0.first == "n" }.map { String($0.dropFirst()) })
        for scheme in enabled {
            guard let host = settings[scheme + "Proxy"] as? String,
                  ["127.0.0.1", "localhost", "::1", "[::1]"].contains(host.lowercased()),
                  let port = settings[scheme + "Port"] as? Int else { return .other }
            let loopbacks = ["127.0.0.1", "[::1]", "*"].map { "\($0):\(port)" }
            guard !listeners.isDisjoint(with: loopbacks) else { return .other }
        }
        return .clash
    }

    func toggle() throws {
        guard let app = running else { throw ProxyIssue("ClashX Pro 已退出。") }
        // Installed ClashX Pro scripting dictionary: toggleProxy, event 'clas'/'htog'.
        let event = NSAppleEventDescriptor(eventClass: 0x636C6173, eventID: 0x68746F67,
                        targetDescriptor: NSAppleEventDescriptor(processIdentifier: app.processIdentifier),
                        returnID: -1, transactionID: 0)
        do {
            let reply = try event.sendEvent(options: [.waitForReply, .canInteract], timeout: 60)
            if let error = reply.paramDescriptor(forKeyword: 0x6572726E), error.int32Value != 0 {
                throw NSError(domain: NSOSStatusErrorDomain, code: Int(error.int32Value))
            }
        } catch {
            if (error as NSError).code == -1743 {
                throw ProxyIssue("请在「系统设置 → 隐私与安全性 → 自动化」允许校园网登录控制 ClashX Pro。")
            }
            throw ProxyIssue("ClashX Pro 没有确认切换系统代理（\((error as NSError).code)）。")
        }
    }

    func wait(for expected: ProxyState) throws {
        for _ in 0..<25 {
            if try state() == expected { return }
            Thread.sleep(forTimeInterval: 0.15)
        }
        throw ProxyIssue("等待 ClashX Pro 更新系统代理超时。请查看菜单栏中的「设置为系统代理」。")
    }
}

// Called on one serial queue. Record the process before toggling so a later launch
// can recover an interrupted session without opening a new instance of ClashX Pro.
struct ProxySession {
    let control: ClashControl
    let defaults: UserDefaults
    private let key = "pendingClashProxyRestore"

    func pause() throws {
        guard let instance = control.instance, try control.state() == .clash else { return }
        defaults.set(instance, forKey: key)
        defaults.synchronize()
        try control.toggle()
        try control.wait(for: .off)
    }

    func restore() throws {
        guard let original = defaults.string(forKey: key) else { return }
        if control.instance == original {
            switch try control.state() {
            case .off:
                try control.toggle()
                try control.wait(for: .clash)
            case .clash: break
            case .other:
                throw ProxyIssue("系统代理现在由其他配置接管。请在 ClashX Pro 菜单中确认代理状态。")
            }
        }
        defaults.removeObject(forKey: key)
        defaults.synchronize()
    }
}
