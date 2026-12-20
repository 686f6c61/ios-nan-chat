import Foundation
import Security

enum KeychainService {
    private static let service = "app.chatia.ios"
    private static let legacyAccount = "openai.apiKey"
    private static let accessibilityMigrationFlag = "security.keychain.migratedWhenUnlockedThisDeviceOnly.v1"

    static func saveAPIKey(_ value: String, for provider: ProviderID) {
        saveSecret(value, account: ProviderKeychain.account(for: provider))
    }

    static func readAPIKey(for provider: ProviderID) -> String {
        read(account: ProviderKeychain.account(for: provider))
    }

    static func saveSecret(_ value: String, account: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            delete(account: account)
            return
        }
        guard let data = trimmed.data(using: .utf8) else { return }

        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        // Borramos y reinsertamos para asegurar que kSecAttrAccessible quede siempre
        // en kSecAttrAccessibleWhenUnlockedThisDeviceOnly (sin iCloud ni copias sin cifrar).
        SecItemDelete(baseQuery as CFDictionary)

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    static func readSecret(account: String) -> String {
        read(account: account)
    }

    static func deleteAPIKey(for provider: ProviderID) {
        delete(account: ProviderKeychain.account(for: provider))
    }

    static func migrateLegacyKeyIfNeeded() {
        let legacy = read(account: legacyAccount)
        guard !legacy.isEmpty else { return }
        if readAPIKey(for: .openAI).isEmpty {
            saveAPIKey(legacy, for: .openAI)
        }
        delete(account: legacyAccount)
    }

    /// Re-guarda una sola vez todos los secretos existentes con
    /// kSecAttrAccessibleWhenUnlockedThisDeviceOnly para endurecer claves antiguas.
    static func migrateAccessibilityIfNeeded(defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: accessibilityMigrationFlag) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let items = result as? [[String: Any]] {
            for item in items {
                guard let account = item[kSecAttrAccount as String] as? String,
                      let data = item[kSecValueData as String] as? Data,
                      let value = String(data: data, encoding: .utf8),
                      !value.isEmpty else {
                    continue
                }
                saveSecret(value, account: account)
            }
        }
        defaults.set(true, forKey: accessibilityMigrationFlag)
    }

    /// Cuenta cuántas claves hay guardadas en el Llavero de la app sin exponer ningún valor.
    static func storedSecretCount() -> Int {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let items = result as? [[String: Any]] {
            return items.count
        }
        return 0
    }

    private static func read(account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return ""
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
