import CryptoKit
import Foundation
import Security
import XCTest
@testable import TDSCarKitCore

final class MFiIdentityImporterTests: XCTestCase {
    func testImportDiPlayPKCS7AndPKCS8DER() throws {
        let key = P256.Signing.PrivateKey()
        let cert = try TestX509Builder.makeSelfSignedCertificate(privateKey: key, commonName: "DiPlay-Leaf")
        let p7b = TestX509Builder.makePKCS7SignedData(certificates: [cert])
        let pk8 = key.derRepresentation

        let parsed = try MFiIdentityImporter.parse(certificateChainData: p7b, privateKeyData: pk8)
        XCTAssertEqual(parsed.certificateChain, p7b)
        XCTAssertEqual(parsed.leafCertificate, cert)
        XCTAssertEqual(parsed.privateKeyX963, key.x963Representation)
        XCTAssertFalse(parsed.leafFingerprintSHA256.isEmpty)
    }

    func testImportPKCS7AndPEMPrivateKey() throws {
        let key = P256.Signing.PrivateKey()
        let cert = try TestX509Builder.makeSelfSignedCertificate(privateKey: key, commonName: "OpenXPlay-PEM")
        let p7b = TestX509Builder.makePKCS7SignedData(certificates: [cert])
        let pemData = Data(key.pemRepresentation.utf8)

        let parsed = try MFiIdentityImporter.parse(certificateChainData: p7b, privateKeyData: pemData)
        XCTAssertEqual(parsed.leafCertificate, cert)
        XCTAssertEqual(parsed.privateKeyX963, key.x963Representation)
    }

    func testImportCarWithinThreeFileFormat() throws {
        let key = P256.Signing.PrivateKey()
        let cert = try TestX509Builder.makeSelfSignedCertificate(privateKey: key, commonName: "CarWithin-3File")
        let p7b = TestX509Builder.makePKCS7SignedData(certificates: [cert])

        let parsed = try MFiIdentityImporter.parse(
            certificateChainData: p7b,
            privateKeyData: key.x963Representation,
            explicitLeafData: cert
        )
        XCTAssertEqual(parsed.certificateChain, p7b)
        XCTAssertEqual(parsed.leafCertificate, cert)
        XCTAssertEqual(parsed.privateKeyX963, key.x963Representation)
    }

    func testMultiCertificatePKCS7PicksMatchingLeaf() throws {
        let caKey = P256.Signing.PrivateKey()
        let leafKey = P256.Signing.PrivateKey()
        let caCert = try TestX509Builder.makeSelfSignedCertificate(privateKey: caKey, commonName: "Test-CA")
        let leafCert = try TestX509Builder.makeSelfSignedCertificate(privateKey: leafKey, commonName: "Test-Leaf")
        let p7b = TestX509Builder.makePKCS7SignedData(certificates: [caCert, leafCert])

        let parsed = try MFiIdentityImporter.parse(
            certificateChainData: p7b,
            privateKeyData: leafKey.derRepresentation
        )
        XCTAssertEqual(parsed.leafCertificate, leafCert)
    }

    func testRejectsMismatchedPrivateKey() throws {
        let certKey = P256.Signing.PrivateKey()
        let wrongKey = P256.Signing.PrivateKey()
        let cert = try TestX509Builder.makeSelfSignedCertificate(privateKey: certKey, commonName: "Mismatch")
        let p7b = TestX509Builder.makePKCS7SignedData(certificates: [cert])

        XCTAssertThrowsError(
            try MFiIdentityImporter.parse(
                certificateChainData: p7b,
                privateKeyData: wrongKey.derRepresentation
            )
        )
    }

    func testClassifyFilesByExtensionAndContent() throws {
        let key = P256.Signing.PrivateKey()
        let cert = try TestX509Builder.makeSelfSignedCertificate(privateKey: key, commonName: "Classify")
        let p7b = TestX509Builder.makePKCS7SignedData(certificates: [cert])

        XCTAssertEqual(MFiIdentityImporter.classifyFile(name: "certificate.p7b", data: p7b), .certificateChain)
        XCTAssertEqual(MFiIdentityImporter.classifyFile(name: "identity.pk8", data: key.derRepresentation), .privateKey)
        XCTAssertEqual(MFiIdentityImporter.classifyFile(name: "leaf.cer", data: cert), .leafCertificate)
        XCTAssertEqual(MFiIdentityImporter.classifyFile(name: "private.x963", data: key.x963Representation), .privateKey)

        // Generic filenames should still be classified by ASN.1/DER content.
        XCTAssertEqual(MFiIdentityImporter.classifyFile(name: "file1.dat", data: p7b), .certificateChain)
        XCTAssertEqual(MFiIdentityImporter.classifyFile(name: "file2.dat", data: key.derRepresentation), .privateKey)
        XCTAssertEqual(MFiIdentityImporter.classifyFile(name: "file3.dat", data: cert), .leafCertificate)
    }
}

private enum TestX509Builder {
    static func makeSelfSignedCertificate(privateKey: P256.Signing.PrivateKey, commonName: String) throws -> Data {
        // Version [0] EXPLICIT INTEGER 2 (v3)
        let version = derTLV(0xA0, derTLV(0x02, Data([0x02])))
        // SerialNumber INTEGER 1
        let serial = derTLV(0x02, Data([0x01]))
        // SignatureAlgorithm: ecdsa-with-SHA256 (1.2.840.10045.4.3.2)
        let ecdsaWithSHA256 = derTLV(0x30, derTLV(0x06, Data([0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x04, 0x03, 0x02])))
        // Name: CN = commonName (OID 2.5.4.3)
        let attrTypeAndValue = derTLV(0x30, derTLV(0x06, Data([0x55, 0x04, 0x03])) + derTLV(0x0C, Data(commonName.utf8)))
        let name = derTLV(0x30, derTLV(0x31, attrTypeAndValue))
        // Validity: 2025-01-01 to 2035-01-01 (UTCTime)
        let validity = derTLV(
            0x30,
            derTLV(0x17, Data("250101000000Z".utf8)) + derTLV(0x17, Data("350101000000Z".utf8))
        )
        // SubjectPublicKeyInfo: id-ecPublicKey (1.2.840.10045.2.1) + prime256v1 (1.2.840.10045.3.1.7)
        let spkiAlg = derTLV(
            0x30,
            derTLV(0x06, Data([0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01])) +
                derTLV(0x06, Data([0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07]))
        )
        let spki = derTLV(0x30, spkiAlg + derBitString(privateKey.publicKey.x963Representation))

        let tbs = derTLV(0x30, version + serial + ecdsaWithSHA256 + name + validity + name + spki)
        let signatureDER = try privateKey.signature(for: tbs).derRepresentation
        let cert = derTLV(0x30, tbs + ecdsaWithSHA256 + derBitString(signatureDER))
        XCTAssertNotNil(SecCertificateCreateWithData(nil, cert as CFData))
        return cert
    }

    static func makePKCS7SignedData(certificates: [Data]) -> Data {
        let oidSignedData = derTLV(0x06, Data([0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02]))
        let oidData = derTLV(0x06, Data([0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x01]))
        let version = derTLV(0x02, Data([0x01]))
        let emptySet = derTLV(0x31, Data())
        let contentInfo = derTLV(0x30, oidData)
        let certBytes = certificates.reduce(into: Data()) { $0.append($1) }
        let certSet = derTLV(0xA0, certBytes)
        let signedData = derTLV(0x30, version + emptySet + contentInfo + certSet + emptySet)
        return derTLV(0x30, oidSignedData + derTLV(0xA0, signedData))
    }

    private static func derBitString(_ payload: Data) -> Data {
        derTLV(0x03, Data([0x00]) + payload)
    }

    private static func derTLV(_ tag: UInt8, _ value: Data) -> Data {
        var out = Data([tag])
        let len = value.count
        if len < 0x80 {
            out.append(UInt8(len))
        } else if len <= 0xFF {
            out.append(0x81)
            out.append(UInt8(len))
        } else {
            out.append(0x82)
            out.append(UInt8((len >> 8) & 0xFF))
            out.append(UInt8(len & 0xFF))
        }
        out.append(value)
        return out
    }
}
