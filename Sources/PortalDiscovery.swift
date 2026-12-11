import Foundation

let portalHost = "192.168.2.135"
let portalRoot = URL(string: "http://192.168.2.135/")!
private let captiveCheck = "http://captive.apple.com/hotspot-detect.html"

func portalURL(_ url: URL) -> Bool {
    guard let scheme = url.scheme, ["http", "https"].contains(scheme), url.host == portalHost,
          url.user == nil, url.password == nil else { return false }
    return [80, 443, 8080].contains(url.port ?? (scheme == "https" ? 443 : 80))
}

enum PortalEntry: Equatable {
    case online, login(URL), unknown

    static func discover() -> Self {
        // The gateway may return a 200 HTML redirect from the connectivity-check
        // origin. Read it directly, without cookies, executing it, or following redirects.
        let response = systemOutput("/usr/bin/curl", ["-q", "--noproxy", "*", "--silent",
            "--connect-timeout", "2", "--max-time", "4", "--max-filesize", "131072",
            "--dump-header", "-", captiveCheck])
        return parse(response)
    }

    static func parse(_ response: String) -> Self {
        let http = response.replacingOccurrences(of: "\r\n", with: "\n")
        guard let boundary = http.range(of: "\n\n") else { return .unknown }
        let headers = http[..<boundary.lowerBound].split(separator: "\n")
        guard let status = headers.first?.split(separator: " ").dropFirst().first.flatMap({ Int($0) }) else { return .unknown }
        if (300..<400).contains(status) {
            guard let location = headers.dropFirst().first(where: { $0.lowercased().hasPrefix("location:") }) else { return .unknown }
            return loginTarget(String(location.dropFirst("location:".count)).trimmingCharacters(in: .whitespaces))
        }
        guard status == 200 else { return .unknown }
        let body = String(http[boundary.upperBound...])
        if body.range(of: #"(?is)<title>\s*Success\s*</title>"#, options: .regularExpression) != nil,
           body.range(of: #"(?is)<body[^>]*>\s*Success\s*</body>"#, options: .regularExpression) != nil { return .online }
        // Match an explicit JavaScript redirect, HTML refresh, or login link.
        let pattern = #"(?i)(?:\blocation(?:\.href)?\s*=|\blocation\.(?:replace|assign)\s*\(|\burl\s*=|\bhref\s*=)\s*["']?((?:https?:)?//[^\s"'<>]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return .unknown }
        for match in regex.matches(in: body, range: NSRange(body.startIndex..., in: body)) {
            if let range = Range(match.range(at: 1), in: body),
               case let .login(url) = loginTarget(String(body[range])) { return .login(url) }
        }
        return .unknown
    }

    private static func loginTarget(_ raw: String) -> Self {
        var target = raw.replacingOccurrences(of: "&amp;", with: "&")
        if target.hasPrefix("//") { target = "http:" + target }
        guard let url = URL(string: target), portalURL(url),
              ["/eportal/index.jsp", "/eportal/redirectortologin.jsp"].contains(url.path.lowercased()) else { return .unknown }
        return .login(url)
    }
}
