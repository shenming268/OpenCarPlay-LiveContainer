import CryptoKit
import Foundation
import Security

public struct ParsedMFiIdentity: Sendable {
    public let certificateChain: Data
    public let leafCertificate: Data
    public let privateKeyX963: Data
    public let leafFingerprintSHA256: String

    public init(
        certificateChain: Data,
        leafCertificate: Data,
        privateKeyX963: Data,
        leafFingerprintSHA256: String
    ) {
        self.certificateChain = certificateChain
        self.leafCertificate = leafCertificate
        self.privateKeyX963 = privateKeyX963
        self.leafFingerprintSHA256 = leafFingerprintSHA256
    }
}

public enum MFiIdentityImporter {
    public static let maxCertificateBytes = 65_536
    public static let maxPrivateKeyBytes = 16_384

    public enum DetectedFileRole: Equatable, Sendable {
        case certificateChain
        case leafCertificate
        case privateKey
    }

    // OID 1.2.840.113549.1.7.2 (pkcs7-signedData)
    private static let pkcs7SignedDataOID: [UInt8] = [
        0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02
    ]

    public static func parse(
        certificateChainData: Data,
        privateKeyData: Data,
        explicitLeafData: Data? = nil
    ) throws -> ParsedMFiIdentity {
        guard !certificateChainData.isEmpty, certificateChainData.count <= maxCertificateBytes else {
            throw ProtocolError.limitExceeded("MFi 证书链文件为空或超过 64 KB")
        }
        guard !privateKeyData.isEmpty, privateKeyData.count <= maxPrivateKeyBytes else {
            throw ProtocolError.limitExceeded("MFi 私钥文件为空或超过 16 KB")
        }

        let x963 = try normalizePrivateKeyToX963(privateKeyData)
        let expectedPublicKey = Data(x963.prefix(65))
        let chainDER = try normalizeCertificateContainerToDER(certificateChainData)

        let candidates: [Data]
        if let explicitLeafData {
            guard !explicitLeafData.isEmpty, explicitLeafData.count <= maxCertificateBytes else {
                throw ProtocolError.limitExceeded("MFi 叶子证书文件为空或超过 64 KB")
            }
            candidates = try extractCertificates(from: explicitLeafData)
        } else {
            candidates = try extractCertificates(from: chainDER)
        }

        guard let matchedLeaf = candidates.first(where: { matchesPublicKey($0, expectedPublicKey: expectedPublicKey) }) else {
            throw ProtocolError.malformed("P-256 私钥与证书链中的任何证书都不匹配")
        }

        // Verify end-to-end RFC4754 ECDSA sign/verify via AccessoryIdentity.
        _ = try AccessoryIdentity(
            certificateChain: chainDER,
            leafCertificate: matchedLeaf,
            privateKeyX963: x963
        )

        let digest = SHA256.hash(data: matchedLeaf)
        let fingerprint = digest.map { String(format: "%02X", $0) }.joined(separator: ":")

        return ParsedMFiIdentity(
            certificateChain: chainDER,
            leafCertificate: matchedLeaf,
            privateKeyX963: x963,
            leafFingerprintSHA256: fingerprint
        )
    }

    public static func extractCertificates(from data: Data) throws -> [Data] {
        guard !data.isEmpty, data.count <= maxCertificateBytes else {
            throw ProtocolError.limitExceeded("证书数据为空或超过 64 KB")
        }

        if let pemBlocks = decodePEMBlocks(from: data) {
            var collected: [Data] = []
            for block in pemBlocks {
                if block.label == "PKCS7" {
                    collected.append(contentsOf: try extractCertificatesFromPKCS7DER(block.der))
                } else if SecCertificateCreateWithData(nil, block.der as CFData) != nil {
                    collected.append(block.der)
                }
            }
            if !collected.isEmpty {
                return collected
            }
            throw ProtocolError.malformed("PEM 文件中未找到有效 X.509 证书")
        }

        if isPKCS7SignedData(data) {
            let certs = try extractCertificatesFromPKCS7DER(data)
            guard !certs.isEmpty else {
                throw ProtocolError.malformed("PKCS#7 证书链中未包含任何证书")
            }
            return certs
        }

        if SecCertificateCreateWithData(nil, data as CFData) != nil {
            return [data]
        }

        throw ProtocolError.malformed("无法识别的证书格式（需要 DER/PEM 格式的 .p7b 或 .cer）")
    }

    public static func normalizePrivateKeyToX963(_ data: Data) throws -> Data {
        guard !data.isEmpty, data.count <= maxPrivateKeyBytes else {
            throw ProtocolError.limitExceeded("私钥文件为空或超过 16 KB")
        }

        if data.count == 97, data[data.startIndex] == 0x04 {
            let key = try P256.Signing.PrivateKey(x963Representation: data)
            return key.x963Representation
        }

        if let text = String(data: data, encoding: .utf8), text.contains("-----BEGIN") {
            let key = try P256.Signing.PrivateKey(pemRepresentation: text)
            return key.x963Representation
        }

        if let key = try? P256.Signing.PrivateKey(derRepresentation: data) {
            return key.x963Representation
        }

        if data.count == 32, let key = try? P256.Signing.PrivateKey(rawRepresentation: data) {
            return key.x963Representation
        }

        throw ProtocolError.malformed("不支持的 P-256 私钥格式（需要 PKCS#8 DER/PEM 或 97 字节 X9.63）")
    }

    public static func classifyFile(name: String, data: Data) -> DetectedFileRole? {
        guard !data.isEmpty, data.count <= maxCertificateBytes else { return nil }
        let ext = URL(fileURLWithPath: name).pathExtension.lowercased()

        if ["pk8", "x963", "key"].contains(ext) {
            return (try? normalizePrivateKeyToX963(data)) != nil ? .privateKey : nil
        }
        if ["p7b", "p7c"].contains(ext) {
            return (try? extractCertificates(from: data)) != nil ? .certificateChain : nil
        }
        if ["cer", "crt"].contains(ext) {
            if let certs = try? extractCertificates(from: data), !certs.isEmpty {
                return .leafCertificate
            }
            return nil
        }

        // Content-based detection for .pem, .der, or arbitrary filenames.
        if (try? normalizePrivateKeyToX963(data)) != nil {
            return .privateKey
        }
        if isPKCS7SignedData(data) {
            return .certificateChain
        }
        if let pemBlocks = decodePEMBlocks(from: data) {
            if pemBlocks.contains(where: { $0.label == "PKCS7" }) || pemBlocks.count > 1 {
                return .certificateChain
            }
            if pemBlocks.contains(where: { SecCertificateCreateWithData(nil, $0.der as CFData) != nil }) {
                return .leafCertificate
            }
        }
        if SecCertificateCreateWithData(nil, data as CFData) != nil {
            return .leafCertificate
        }
        return nil
    }

    // MARK: - Private Helpers

    private static func normalizeCertificateContainerToDER(_ data: Data) throws -> Data {
        if let pemBlocks = decodePEMBlocks(from: data) {
            if let pkcs7 = pemBlocks.first(where: { $0.label == "PKCS7" }) {
                return pkcs7.der
            }
            if let firstCert = pemBlocks.first(where: { SecCertificateCreateWithData(nil, $0.der as CFData) != nil }) {
                return firstCert.der
            }
            throw ProtocolError.malformed("PEM 证书文件中未找到有效证书")
        }
        return data
    }

    private static func matchesPublicKey(_ certDER: Data, expectedPublicKey: Data) -> Bool {
        guard let certificate = SecCertificateCreateWithData(nil, certDER as CFData),
              let secPublicKey = SecCertificateCopyKey(certificate) else {
            return false
        }
        var cfError: Unmanaged<CFError>?
        guard let external = SecKeyCopyExternalRepresentation(secPublicKey, &cfError) as Data? else {
            return false
        }
        return external == expectedPublicKey
    }

    private static func isPKCS7SignedData(_ data: Data) -> Bool {
        guard let top = try? DERElement.parseSingle(data),
              top.tag == 0x30,
              let children = try? DERElement.parseChildren(top.content),
              let first = children.first else {
            return false
        }
        return Array(first.raw) == pkcs7SignedDataOID
    }

    private static func extractCertificatesFromPKCS7DER(_ data: Data) throws -> [Data] {
        let top = try DERElement.parseSingle(data)
        guard top.tag == 0x30 else {
            throw ProtocolError.malformed("PKCS#7 顶层结构不是 SEQUENCE")
        }
        let topChildren = try DERElement.parseChildren(top.content)
        guard topChildren.count >= 2, Array(topChildren[0].raw) == pkcs7SignedDataOID else {
            throw ProtocolError.malformed("PKCS#7 OID 不是 signedData")
        }
        // [0] EXPLICIT SignedData
        let explicitWrapper = topChildren[1]
        guard explicitWrapper.tag == 0xA0 else {
            throw ProtocolError.malformed("PKCS#7 缺少 SignedData [0] 包装")
        }
        let signedData = try DERElement.parseSingle(explicitWrapper.content)
        guard signedData.tag == 0x30 else {
            throw ProtocolError.malformed("PKCS#7 SignedData 不是 SEQUENCE")
        }
        let signedDataFields = try DERElement.parseChildren(signedData.content)
        // [0] IMPLICIT CertificateSet (tag 0xA0)
        guard let certSet = signedDataFields.first(where: { $0.tag == 0xA0 }) else {
            return []
        }
        let certElements = try DERElement.parseChildren(certSet.content)
        var certificates: [Data] = []
        for element in certElements where element.tag == 0x30 {
            let der = Data(element.raw)
            if SecCertificateCreateWithData(nil, der as CFData) != nil {
                certificates.append(der)
            }
        }
        return certificates
    }

    private struct PEMBlock {
        let label: String
        let der: Data
    }

    private static func decodePEMBlocks(from data: Data) -> [PEMBlock]? {
        guard let text = String(data: data, encoding: .utf8),
              text.contains("-----BEGIN ") else {
            return nil
        }
        var blocks: [PEMBlock] = []
        let lines = text.components(separatedBy: .newlines)
        var currentLabel: String?
        var base64Lines: [String] = []

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("-----BEGIN "), line.hasSuffix("-----") {
                let start = line.index(line.startIndex, offsetBy: 11)
                let end = line.index(line.endIndex, offsetBy: -5)
                currentLabel = String(line[start..<end])
                base64Lines.removeAll(keepingCapacity: true)
            } else if line.hasPrefix("-----END "), line.hasSuffix("-----"), let label = currentLabel {
                let joined = base64Lines.joined()
                if let decoded = Data(base64Encoded: joined, options: [.ignoreUnknownCharacters]), !decoded.isEmpty {
                    blocks.append(PEMBlock(label: label, der: decoded))
                }
                currentLabel = nil
                base64Lines.removeAll(keepingCapacity: true)
            } else if currentLabel != nil, !line.isEmpty {
                base64Lines.append(line)
            }
        }

        return blocks.isEmpty ? nil : blocks
    }
}

private struct DERElement {
    let tag: UInt8
    let raw: Data.SubSequence
    let content: Data.SubSequence

    static func parseSingle(_ data: Data) throws -> DERElement {
        try parseSingle(data[data.startIndex..<data.endIndex])
    }

    static func parseSingle(_ slice: Data.SubSequence) throws -> DERElement {
        var offset = slice.startIndex
        let element = try readNext(in: slice, offset: &offset)
        guard offset == slice.endIndex else {
            throw ProtocolError.malformed("DER 数据尾部存在多余字节")
        }
        return element
    }

    static func parseChildren(_ slice: Data.SubSequence) throws -> [DERElement] {
        var offset = slice.startIndex
        var elements: [DERElement] = []
        while offset < slice.endIndex {
            elements.append(try readNext(in: slice, offset: &offset))
        }
        return elements
    }

    private static func readNext(in slice: Data.SubSequence, offset: inout Data.Index) throws -> DERElement {
        let start = offset
        guard offset < slice.endIndex else {
            throw ProtocolError.malformed("DER 数据提前结束")
        }
        let tag = slice[offset]
        offset = slice.index(after: offset)
        // High-tag-number form (0x1F) is not used in X.509/PKCS#7 structures we parse.
        guard (tag & 0x1F) != 0x1F else {
            throw ProtocolError.malformed("不支持的 DER 高标签号")
        }
        guard offset < slice.endIndex else {
            throw ProtocolError.malformed("DER 缺少长度字段")
        }
        let lengthByte = slice[offset]
        offset = slice.index(after: offset)

        let length: Int
        if lengthByte < 0x80 {
            length = Int(lengthByte)
        } else {
            let count = Int(lengthByte & 0x7F)
            guard count > 0, count <= 4 else {
                throw ProtocolError.malformed("不支持的 DER 不定长或超长长度")
            }
            guard slice.distance(from: offset, to: slice.endIndex) >= count else {
                throw ProtocolError.malformed("DER 长度字段越界")
            }
            var value = 0
            for _ in 0..<count {
                value = (value << 8) | Int(slice[offset])
                offset = slice.index(after: offset)
            }
            length = value
        }

        guard slice.distance(from: offset, to: slice.endIndex) >= length else {
            throw ProtocolError.malformed("DER 内容长度越界")
        }
        let contentStart = offset
        let contentEnd = slice.index(offset, offsetBy: length)
        offset = contentEnd
        return DERElement(tag: tag, raw: slice[start..<offset], content: slice[contentStart..<contentEnd])
    }
}
