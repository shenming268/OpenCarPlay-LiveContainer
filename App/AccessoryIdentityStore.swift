import CryptoKit
import Foundation
import Security

/// Imports a local test identity once, then keeps it in this device's Keychain
/// or a LiveContainer-safe local Application Support directory when Keychain is restricted.
/// Makes a best-effort attempt to remove any raw private-key staging file in Documents.
enum AccessoryIdentityStore {
    enum StorageSource: String {
        case keychain
        case localContainer
        case bundled

        var displayName: String {
            switch self {
            case .keychain: return CWL("系统 Keychain")
            case .localContainer: return CWL("本地容器沙盒")
            case .bundled: return CWL("App 内置资源")
            }
        }
    }

    struct LoadResult {
        let identity: AccessoryIdentity
        let source: StorageSource
        let fingerprint: String
    }

    struct StagedSelectionSummary {
        let hasChain: Bool
        let hasKey: Bool
        let hasLeaf: Bool
    }

    enum ImportProgress {
        case incomplete(StagedSelectionSummary)
        case completed(LoadResult)
    }

    private struct InMemoryStaging {
        var certificateChain: Data?
        var leafCertificate: Data?
        var privateKey: Data?
    }

    private static let service = "local.tds.carkit.mfi-identity"
    private static let chainAccount = "certificate-chain"
    private static let leafAccount = "leaf-certificate"
    private static let keyTag = Data("local.tds.carkit.mfi-identity.private-key".utf8)
    private static let maximumIdentityFileSize = MFiIdentityImporter.maxCertificateBytes
    private static var staging = InMemoryStaging()

    static func load() throws -> AccessoryIdentity {
        if let keychain = try? loadFromKeychain() {
            return keychain.identity
        }
        return try loadFromLocalContainer().identity
    }

    static func loadWithSource() throws -> LoadResult {
        if let keychain = try? loadFromKeychain() {
            return keychain
        }
        if let container = try? loadFromLocalContainer() {
            return container
        }
        return try loadFromBundleWithDetails()
    }

    /// Loads an MFi identity bundled inside the app (certificate.p7b, leaf.cer, private.x963).
    /// Used so a sideloaded build works without a per-device import step.
    static func loadFromBundle() throws -> AccessoryIdentity {
        try loadFromBundleWithDetails().identity
    }

    static func hasDocumentsStagingFiles() -> Bool {
        guard let directory = try? stagingDirectory() else { return false }
        let manager = FileManager.default
        let hasChain = manager.fileExists(atPath: directory.appendingPathComponent("certificate.p7b").path)
        let hasKey = ["identity.pk8", "private.x963", "private.pem", "identity.pem", "private.key"]
            .contains { manager.fileExists(atPath: directory.appendingPathComponent($0).path) }
        return hasChain && hasKey
    }

    static func importFromDocuments() throws -> AccessoryIdentity {
        let directory = try stagingDirectory()
        let chainURL = directory.appendingPathComponent("certificate.p7b")
        let leafURL = directory.appendingPathComponent("leaf.cer")

        let keyCandidates = ["identity.pk8", "private.x963", "private.pem", "identity.pem", "private.key"]
        let keyURL = keyCandidates
            .map { directory.appendingPathComponent($0) }
            .first { FileManager.default.fileExists(atPath: $0.path) }
            ?? directory.appendingPathComponent("identity.pk8")

        defer {
            for candidate in keyCandidates {
                try? FileManager.default.removeItem(at: directory.appendingPathComponent(candidate))
            }
        }

        let chainData = try readBounded(chainURL)
        var keyData = try readBounded(keyURL)
        defer { keyData.resetBytes(in: 0..<keyData.count) }
        let explicitLeaf = FileManager.default.fileExists(atPath: leafURL.path) ? try readBounded(leafURL) : nil

        let parsed = try MFiIdentityImporter.parse(
            certificateChainData: chainData,
            privateKeyData: keyData,
            explicitLeafData: explicitLeaf
        )
        _ = try save(parsed)
        try? FileManager.default.removeItem(at: chainURL)
        try? FileManager.default.removeItem(at: leafURL)
        try? FileManager.default.removeItem(at: directory)
        return try load()
    }

    static func stagedSummary() -> StagedSelectionSummary {
        StagedSelectionSummary(
            hasChain: staging.certificateChain != nil,
            hasKey: staging.privateKey != nil,
            hasLeaf: staging.leafCertificate != nil
        )
    }

    static func clearStaging() {
        if var key = staging.privateKey {
            key.resetBytes(in: 0..<key.count)
        }
        staging = InMemoryStaging()
    }

    static func stageAndImport(fileEntries: [(name: String, data: Data)]) throws -> ImportProgress {
        for entry in fileEntries {
            guard !entry.data.isEmpty, entry.data.count <= maximumIdentityFileSize else {
                throw StoreError.invalidStagingFile(entry.name)
            }
            guard let role = MFiIdentityImporter.classifyFile(name: entry.name, data: entry.data) else {
                throw StoreError.unrecognizedFile(entry.name)
            }
            switch role {
            case .certificateChain:
                staging.certificateChain = entry.data
            case .leafCertificate:
                staging.leafCertificate = entry.data
            case .privateKey:
                staging.privateKey = entry.data
            }
        }

        guard let chainData = staging.certificateChain ?? staging.leafCertificate,
              let keyData = staging.privateKey else {
            return .incomplete(stagedSummary())
        }

        let parsed = try MFiIdentityImporter.parse(
            certificateChainData: chainData,
            privateKeyData: keyData,
            explicitLeafData: staging.leafCertificate
        )
        _ = try save(parsed)
        clearStaging()
        let loaded = try loadWithSource()
        return .completed(loaded)
    }

    @discardableResult
    static func save(_ parsed: ParsedMFiIdentity) throws -> StorageSource {
        do {
            try replacePrivateKey(parsed.privateKeyX963)
            try replaceData(parsed.certificateChain, account: chainAccount)
            try replaceData(parsed.leafCertificate, account: leafAccount)
            _ = try loadFromKeychain()
            try? removeLocalContainerFiles()
            return .keychain
        } catch {
            // Clean partial Keychain entries and fall back to container-local storage (e.g. LiveContainer -34018).
            deleteKeychainItems()
            try saveToLocalContainer(parsed)
            _ = try loadFromLocalContainer()
            return .localContainer
        }
    }

    static func deleteStoredIdentity() {
        deleteKeychainItems()
        try? removeLocalContainerFiles()
        clearStaging()
    }

    // MARK: - Loaders

    private static func loadFromKeychain() throws -> LoadResult {
        let chain = try readData(account: chainAccount)
        let leaf = try readData(account: leafAccount)
        let key = try readPrivateKey()
        let identity = try AccessoryIdentity(certificateChain: chain, leafCertificate: leaf, privateKey: key)
        return LoadResult(identity: identity, source: .keychain, fingerprint: sha256Fingerprint(of: leaf))
    }

    private static func loadFromLocalContainer() throws -> LoadResult {
        let directory = try localContainerDirectory(create: false)
        let chainURL = directory.appendingPathComponent("certificate.p7b")
        let leafURL = directory.appendingPathComponent("leaf.cer")
        let keyURL = directory.appendingPathComponent("private.x963")

        let chain = try readBounded(chainURL)
        let leaf = try readBounded(leafURL)
        var keyData = try readBounded(keyURL)
        defer { keyData.resetBytes(in: 0..<keyData.count) }
        let identity = try AccessoryIdentity(certificateChain: chain, leafCertificate: leaf, privateKeyX963: keyData)
        return LoadResult(identity: identity, source: .localContainer, fingerprint: sha256Fingerprint(of: leaf))
    }

    private static func loadFromBundleWithDetails() throws -> LoadResult {
        guard let chainURL = Bundle.main.url(forResource: "certificate", withExtension: "p7b"),
              let leafURL = Bundle.main.url(forResource: "leaf", withExtension: "cer"),
              let keyURL = Bundle.main.url(forResource: "private", withExtension: "x963") else {
            throw StoreError.identityMissing
        }
        let chain = try readBounded(chainURL)
        let leaf = try readBounded(leafURL)
        var keyData = try readBounded(keyURL)
        defer { keyData.resetBytes(in: 0..<keyData.count) }
        let identity = try AccessoryIdentity(certificateChain: chain, leafCertificate: leaf, privateKeyX963: keyData)
        return LoadResult(identity: identity, source: .bundled, fingerprint: sha256Fingerprint(of: leaf))
    }

    private static func sha256Fingerprint(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02X", $0) }.joined(separator: ":")
    }

    // MARK: - Local Container Storage

    private static func localContainerDirectory(create: Bool) throws -> URL {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw StoreError.documentsUnavailable
        }
        var directory = support.appendingPathComponent("MFiIdentity", isDirectory: true)
        if create {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? directory.setResourceValues(values)
        }
        return directory
    }

    private static func saveToLocalContainer(_ parsed: ParsedMFiIdentity) throws {
        let directory = try localContainerDirectory(create: true)
        let options: Data.WritingOptions = [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        try parsed.certificateChain.write(to: directory.appendingPathComponent("certificate.p7b"), options: options)
        try parsed.leafCertificate.write(to: directory.appendingPathComponent("leaf.cer"), options: options)
        try parsed.privateKeyX963.write(to: directory.appendingPathComponent("private.x963"), options: options)
    }

    private static func removeLocalContainerFiles() throws {
        let directory = try localContainerDirectory(create: false)
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    // MARK: - Keychain & File Helpers

    private static func deleteKeychainItems() {
        SecItemDelete(privateKeyQuery() as CFDictionary)
        for account in [chainAccount, leafAccount] {
            SecItemDelete(dataQuery(account: account) as CFDictionary)
        }
    }

    private static func stagingDirectory() throws -> URL {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            throw StoreError.documentsUnavailable
        }
        return documents.appendingPathComponent("IdentityImport", isDirectory: true)
    }

    private static func readBounded(_ url: URL) throws -> Data {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize,
              size > 0, size <= maximumIdentityFileSize else {
            throw StoreError.invalidStagingFile(url.lastPathComponent)
        }
        let data = try Data(contentsOf: url, options: [.uncached])
        guard !data.isEmpty, data.count <= maximumIdentityFileSize else {
            throw StoreError.invalidStagingFile(url.lastPathComponent)
        }
        return data
    }

    private static func replacePrivateKey(_ representation: Data) throws {
        var error: Unmanaged<CFError>?
        let attributes: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeyClass: kSecAttrKeyClassPrivate,
            kSecAttrKeySizeInBits: 256
        ]
        guard let key = SecKeyCreateWithData(representation as CFData, attributes as CFDictionary, &error) else {
            if let error { throw error.takeRetainedValue() }
            throw StoreError.invalidPrivateKey
        }
        SecItemDelete(privateKeyQuery() as CFDictionary)
        var query = privateKeyQuery()
        query[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        query[kSecValueRef] = key
        try requireSuccess(SecItemAdd(query as CFDictionary, nil))
    }

    private static func readPrivateKey() throws -> SecKey {
        var query = privateKeyQuery()
        query[kSecReturnRef] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var value: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &value)
        guard status != errSecItemNotFound else { throw StoreError.identityMissing }
        try requireSuccess(status)
        guard let key = value as! SecKey? else { throw StoreError.invalidPrivateKey }
        return key
    }

    private static func replaceData(_ data: Data, account: String) throws {
        let base = dataQuery(account: account)
        SecItemDelete(base as CFDictionary)
        var query = base
        query[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        query[kSecValueData] = data
        try requireSuccess(SecItemAdd(query as CFDictionary, nil))
    }

    private static func readData(account: String) throws -> Data {
        var query = dataQuery(account: account)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var value: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &value)
        guard status != errSecItemNotFound else { throw StoreError.identityMissing }
        try requireSuccess(status)
        guard let data = value as? Data else { throw StoreError.invalidStoredIdentity }
        return data
    }

    private static func privateKeyQuery() -> [CFString: Any] {
        [
            kSecClass: kSecClassKey,
            kSecAttrApplicationTag: keyTag,
            kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeyClass: kSecAttrKeyClassPrivate
        ]
    }

    private static func dataQuery(account: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
    }

    private static func requireSuccess(_ status: OSStatus) throws {
        guard status == errSecSuccess else { throw StoreError.keychain(status) }
    }

    private enum StoreError: LocalizedError {
        case documentsUnavailable
        case identityMissing
        case invalidStagingFile(String)
        case unrecognizedFile(String)
        case invalidPrivateKey
        case invalidStoredIdentity
        case keychain(OSStatus)

        var errorDescription: String? {
            switch self {
            case .documentsUnavailable: return CWL("App 的 Documents 目录不可用")
            case .identityMissing: return CWL("尚未存储有效的 MFi 身份")
            case .invalidStagingFile(let name): return CWL("身份导入文件缺失或无效：{1}", [String(describing: name)])
            case .unrecognizedFile(let name): return CWL("无法识别 MFi 文件格式：{1}", [String(describing: name)])
            case .invalidPrivateKey: return CWL("导入的 P-256 私钥无效")
            case .invalidStoredIdentity: return CWL("已存储的 MFi 身份无效")
            case .keychain(let status):
                return (SecCopyErrorMessageString(status, nil) as String?) ?? CWL("Keychain 错误 {1}", [String(describing: status)])
            }
        }
    }
}
