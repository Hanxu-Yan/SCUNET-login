import AppKit
import WebKit

func matchesCampusNetwork() -> Bool {
    let route = systemOutput("/sbin/route", ["-n", "get", portalHost])
    guard let row = route.split(separator: "\n").first(where: {
        $0.trimmingCharacters(in: .whitespaces).hasPrefix("interface:")
    }), let interface = row.split(separator: ":").last else { return false }
    let device = interface.trimmingCharacters(in: .whitespacesAndNewlines)
    let dns = systemOutput("/usr/sbin/ipconfig", ["getoption", device, "domain_name_server"])
    let addresses = dns.split(whereSeparator: { !$0.isNumber && $0 != "." }).map(String.init)
    return !Set(addresses).isDisjoint(with: ["202.115.39.6", "202.115.39.9"])
}

final class CampusApp: NSObject, NSApplicationDelegate, WKNavigationDelegate {
    private var window: NSWindow!
    private var web: WKWebView!
    private let status = NSTextField(wrappingLabelWithString: "正在打开川大校园网认证页…")
    private var maySubmit = true
    private var retriedDiscovery = false
    private var lastEntry = portalRoot
    private var currentNavigation: WKNavigation?
    private var canQuit = false
    private var finished = false
    private let proxyQueue = DispatchQueue(label: "SCUNET.ClashProxy")
    private let proxy = ProxySession(control: MacClash(), defaults: .standard)
    private var terminating = false
    private let manualHint = "首次使用时，请在学校页面勾选「记住密码」再登录。如有验证码或服务选择，请按页面提示完成。"
    private let actionScript = Bundle.main.url(forResource: "portal", withExtension: "js")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "'manual'"

    func applicationDidFinishLaunching(_ note: Notification) {
        NSApp.setActivationPolicy(.regular)
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "退出校园网登录", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: "编辑")
        for (title, action, key) in [("剪切","cut:","x"),("复制","copy:","c"),("粘贴","paste:","v"),("全选","selectAll:","a")] {
            edit.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        editItem.submenu = edit
        NSApp.mainMenu = main
        NSApp.activate(ignoringOtherApps: true)
        let container = NSView()
        status.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(status)
        status.font = .systemFont(ofSize: 13)
        NSLayoutConstraint.activate([
            status.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            status.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            status.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16)
        ])
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 920, height: 620),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "川大校园网登录"
        window.isReleasedWhenClosed = false
        window.contentView = container
        window.center()
        window.makeKeyAndOrderFront(nil)
        startLogin()
    }

    private func startLogin() {
        web?.navigationDelegate = nil
        web?.stopLoading()
        web?.removeFromSuperview()
        web = nil
        currentNavigation = nil
        finished = false
        retriedDiscovery = false
        lastEntry = portalRoot
        status.stringValue = "正在检查校园网和 ClashX Pro 系统代理…"
        proxyQueue.async {
            do {
                try self.proxy.restore()
                guard matchesCampusNetwork() else {
                    DispatchQueue.main.async { self.showNetworkHint() }
                    return
                }
                let entry = PortalEntry.discover()
                if entry == .online {
                    DispatchQueue.main.async { self.pageSucceeded() }
                    return
                }
                if case let .login(url) = entry {
                    DispatchQueue.main.async { self.lastEntry = url }
                }
                try self.proxy.pause()
                DispatchQueue.main.async { self.openPortal() }
            } catch {
                let message = error.localizedDescription
                DispatchQueue.main.async { self.showProxyIssue(message) }
            }
        }
    }

    private func openPortal() {
        guard !terminating else { return }
        guard let container = window.contentView else { return }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let interaction = """
        for (const name of ['pointerdown','keydown','input']) {
          document.addEventListener(name, event => {
            if (event.isTrusted) window.__scuUserInteracted = true;
          }, {capture:true});
        }
        """
        config.userContentController.addUserScript(WKUserScript(source: interaction, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(web)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: status.bottomAnchor, constant: 10),
            web.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        status.stringValue = "正在打开川大校园网认证页…"
        load(lastEntry)
    }

    private func showNetworkHint() {
        guard !terminating else { return }
        let alert = NSAlert()
        alert.messageText = "请先连接 SCUNET"
        alert.informativeText = "当前连接没有使用已知的川大校园网 DHCP 配置。如果已经连上 SCUNET，可以在浏览器中手动打开认证页。"
        alert.addButton(withTitle: "关闭")
        alert.addButton(withTitle: "在浏览器中打开")
        if alert.runModal() == .alertSecondButtonReturn { NSWorkspace.shared.open(portalRoot) }
        NSApp.terminate(nil)
    }

    private func showProxyIssue(_ message: String) {
        guard !terminating else { return }
        let alert = NSAlert()
        alert.messageText = "请确认系统代理状态"
        alert.informativeText = message
        if matchesCampusNetwork() {
            alert.addButton(withTitle: "继续打开认证页")
            alert.addButton(withTitle: "退出")
            if alert.runModal() == .alertFirstButtonReturn { openPortal(); return }
        } else {
            alert.addButton(withTitle: "关闭")
            alert.runModal()
        }
        NSApp.terminate(nil)
    }

    func load(_ url: URL) {
        currentNavigation = web.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10))
    }

    func pageSucceeded() {
        guard !finished, !terminating else { return }
        finished = true
        maySubmit = false
        status.stringValue = "校园网已登录。"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { NSApp.terminate(nil) }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else { decisionHandler(.cancel); return }
        if portalURL(url) || url.absoluteString == "about:blank" {
            decisionHandler(.allow)
        } else {
            decisionHandler(.cancel)
            if navigationAction.navigationType == .linkActivated && ["https","http"].contains(url.scheme ?? "") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        if webView === web { currentNavigation = navigation }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard webView === web, let url = webView.url, !finished, !terminating, portalURL(url) else { return }
        // Allow the school's page to restore its own remembered credentials.
        DispatchQueue.main.asyncAfter(deadline: .now()+0.7) { [weak self] in
            guard let self = self, !self.finished, !self.terminating, webView === self.web, self.web.url == url else { return }
            let script = self.maySubmit ? self.actionScript : """
            location.pathname.endsWith('/success.jsp') && /您已成功连接校园网|登录成功/.test(document.title+' '+document.body.innerText) ? 'online' : 'manual'
            """
            self.web.evaluateJavaScript(script) { result, _ in
                guard !self.finished, !self.terminating, webView === self.web else { return }
                switch result as? String {
                case "online": self.pageSucceeded()
                case "submitted":
                    self.maySubmit = false
                    self.status.stringValue = "已提交学校登录表单，请查看页面结果。"
                case "other" where !self.retriedDiscovery:
                    self.recoverNavigation("认证入口没有显示登录表单。", keepPage: true)
                default:
                    self.maySubmit = false
                    self.status.stringValue = self.manualHint
                }
            }
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if navigation === currentNavigation { handleLoadError(webView, error) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if navigation === currentNavigation { handleLoadError(webView, error) }
    }

    private func handleLoadError(_ view: WKWebView, _ error: Error) {
        let failure = error as NSError
        guard view === web, !(failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled) else { return }
        recoverNavigation("页面加载出错（\(failure.domain) \(failure.code)）。")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if webView === web { recoverNavigation("网页进程已退出。") }
    }

    private func recoverNavigation(_ reason: String, keepPage: Bool = false) {
        guard !finished, !terminating else { return }
        guard !retriedDiscovery else { navigationFailed(reason); return }
        retriedDiscovery = true
        let currentView = web
        let failedNavigation = currentNavigation
        status.stringValue = "正在重新获取学校登录地址…"
        proxyQueue.async {
            let entry = PortalEntry.discover()
            DispatchQueue.main.async {
                guard !self.terminating, !self.finished, self.web === currentView,
                      self.currentNavigation === failedNavigation else { return }
                switch entry {
                case .online: self.pageSucceeded()
                case .login(let url):
                    self.lastEntry = url
                    self.load(url)
                case .unknown where keepPage:
                    self.status.stringValue = self.manualHint
                case .unknown:
                    self.navigationFailed(reason)
                }
            }
        }
    }

    private func navigationFailed(_ reason: String) {
        guard !finished, !terminating else { return }
        finished = true
        status.stringValue = reason
        proxyQueue.async {
            var detail = reason
            do { try self.proxy.restore() } catch { detail += " " + error.localizedDescription }
            let message = detail
            DispatchQueue.main.async {
                guard !self.terminating else { return }
                let alert = NSAlert()
                alert.messageText = "未能打开校园认证页"
                alert.informativeText = message
                alert.addButton(withTitle: "重试")
                alert.addButton(withTitle: "在浏览器中打开")
                alert.addButton(withTitle: "关闭")
                alert.beginSheetModal(for: self.window) { choice in
                    if choice == .alertFirstButtonReturn { self.startLogin(); return }
                    if choice == .alertSecondButtonReturn { NSWorkspace.shared.open(self.lastEntry) }
                    NSApp.terminate(nil)
                }
            }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if canQuit { return .terminateNow }
        if terminating { return .terminateCancel }
        terminating = true
        web?.stopLoading()
        status.stringValue = "正在恢复认证前的代理状态…"
        // Let AppKit unwind this quit request before delivering the completion
        // on the main queue. A nested termination run loop can starve that queue.
        proxyQueue.async {
            let problem: String?
            do { try self.proxy.restore(); problem = nil } catch { problem = error.localizedDescription }
            DispatchQueue.main.async {
                self.canQuit = true
                if let problem {
                    let alert = NSAlert()
                    alert.messageText = "系统代理尚未恢复"
                    alert.informativeText = problem + " 可以在 ClashX Pro 菜单中恢复，也可以再次打开登录按钮重试。"
                    alert.addButton(withTitle: "知道了")
                    alert.runModal()
                }
                sender.terminate(nil)
            }
        }
        return .terminateCancel
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let delegate = CampusApp()
app.delegate = delegate
app.run()
