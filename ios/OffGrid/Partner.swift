import CryptoKit
import Foundation

/// Le lien entre deux téléphones : un secret commun. Il donne à la fois la boîte aux lettres et la clé qui chiffre.
nonisolated struct Pact: Codable, Equatable, Sendable {
    var secret: String
    var stranger = false

    static let page = "https://je-tu-il.github.io/offgrid/"

    static func new() -> Pact {
        Pact(secret: encode(SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }))
    }

    /// Le secret est après le # : le navigateur ne l'envoie jamais au site.
    var link: String { Self.page + "#" + secret }
    var topic: String { "og" + Self.digest("boite" + secret).prefix(30) }
    private var key: SymmetricKey { SymmetricKey(data: SHA256.hash(data: Data(("cle" + secret).utf8))) }

    /// Retrouve l'invitation dans un message entier, un lien web ou un lien offgrid://
    static func read(_ text: String) -> Pact? {
        guard let match = text.firstMatch(of: #/offgrid[^\s#]*#([A-Za-z0-9_-]{22})(?![A-Za-z0-9_-])/#) else { return nil }
        return Pact(secret: String(match.1))
    }

    func seal(_ note: Note) -> String? {
        guard let data = try? JSONEncoder().encode(note), let box = try? AES.GCM.seal(data, using: key) else { return nil }
        return box.combined?.base64EncodedString()
    }

    func open(_ text: String) -> Note? {
        guard let data = Data(base64Encoded: text), let box = try? AES.GCM.SealedBox(combined: data),
              let plain = try? AES.GCM.open(box, using: key) else { return nil }
        return try? JSONDecoder().decode(Note.self, from: plain)
    }

    static func encode(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    static func digest(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// Ce que deux partenaires s'échangent. Aucun texte libre : un inconnu ne peut rien écrire.
nonisolated struct Note: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable { case status, ask, grant }
    var kind: Kind
    var from: String
    var id = ""
    var used = 0
    var allowed = 0
}

/// Rencontre avec un inconnu : chacun montre une clé publique, le secret se calcule des deux côtés.
nonisolated struct Search: Codable, Equatable, Sendable {
    var privateKey = Curve25519.KeyAgreement.PrivateKey().rawRepresentation
    var date = Date.now

    static let lobby = "offgrid-rencontres-v1"
    static func claims(_ offer: String) -> String { "ogc" + Pact.digest(offer).prefix(30) }

    var offer: String {
        (try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: privateKey))?.publicKey.rawRepresentation.base64EncodedString() ?? ""
    }

    func pact(with other: String) -> Pact? {
        guard let data = Data(base64Encoded: other),
              let theirs = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: data),
              let mine = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: privateKey),
              let shared = try? mine.sharedSecretFromKeyAgreement(with: theirs) else { return nil }
        let key = shared.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(), sharedInfo: Data("offgrid".utf8), outputByteCount: 16)
        return Pact(secret: Pact.encode(key.withUnsafeBytes { Data($0) }), stranger: true)
    }
}

/// Boîte aux lettres publique (ntfy, logiciel libre). Elle garde les messages 12 heures et ne voit que du chiffré.
/// Pour un vrai lancement : installer son propre serveur ntfy et changer cette seule adresse.
nonisolated enum Relay {
    static let server = "https://ntfy.sh/"

    struct Line: Decodable, Equatable, Sendable {
        var id: String
        var time: Int
        var event: String
        var message: String?
    }

    private static let session: URLSession = {
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = 8
        return URLSession(configuration: settings)
    }()

    static func send(_ text: String, to topic: String) async throws {
        guard let url = URL(string: server + topic) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = Data(text.utf8)
        let (_, response) = try await session.data(for: request)
        try check(response)
    }

    static func read(_ topic: String, since: String = "all") async throws -> [Line] {
        guard let url = URL(string: "\(server)\(topic)/json?poll=1&since=\(since)") else { return [] }
        let (data, response) = try await session.data(from: url)
        try check(response)
        return parse(data)
    }

    static func parse(_ data: Data) -> [Line] {
        data.split(separator: UInt8(ascii: "\n"))
            .compactMap { try? JSONDecoder().decode(Line.self, from: Data($0)) }
            .filter { $0.event == "message" && $0.message != nil }
    }

    private static func check(_ response: URLResponse) throws {
        guard let code = (response as? HTTPURLResponse)?.statusCode, 200..<300 ~= code else { throw URLError(.badServerResponse) }
    }
}
