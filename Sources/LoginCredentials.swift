import Foundation
import Security

struct LoginCredentials: Codable, Equatable {
    let account: String
    let password: String
}

struct LoginKeychain {
    // One item per local Mac user, shared across launches of this application.
    var service = "local.scunet.manualportalbutton.login"
    private var item: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
         kSecAttrAccount as String: "SCUNET", kSecAttrSynchronizable as String: false]
    }

    func read() throws -> LoginCredentials? {
        var query = item
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        guard let data = result as? Data else { throw failed(errSecDecode) }
        return try JSONDecoder().decode(LoginCredentials.self, from: data)
    }

    func save(_ login: LoginCredentials) throws {
        let data = try JSONEncoder().encode(login)
        let value = [kSecValueData as String: data]
        var entry = item.merging(value) { _, new in new }
        entry[kSecAttrLabel as String] = "川大校园网登录"
        let status = SecItemAdd(entry as CFDictionary, nil)
        if status == errSecDuplicateItem {
            try check(SecItemUpdate(item as CFDictionary, value as CFDictionary))
        } else { try check(status) }
    }

    func remove() throws {
        let status = SecItemDelete(item as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    private func check(_ status: OSStatus) throws {
        if status != errSecSuccess { throw failed(status) }
    }

    private func failed(_ status: OSStatus) -> NSError {
        NSError(domain: NSOSStatusErrorDomain, code: Int(status),
                userInfo: [NSLocalizedDescriptionKey: "无法访问本机钥匙串（\(status)）。你仍可以在学校网页上登录。"])
    }
}
