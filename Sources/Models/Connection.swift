import Foundation

struct Connection: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var host: String
    var port: Int
    var username: String
    var password: String
    var database: String?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: String = UUID().uuidString,
        name: String,
        host: String,
        port: Int = 1433,
        username: String,
        password: String,
        database: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.port = port
        self.username = username
        self.password = password
        self.database = database
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var displayString: String {
        if let db = database, !db.isEmpty {
            return "\(host):\(port)/\(db)"
        }
        return "\(host):\(port)"
    }
}

extension Connection {
    static let sample = Connection(
        name: "Sample Server",
        host: "192.168.7.250",
        port: 1433,
        username: "readonly_user",
        password: "YourStrongPassword123!",
        database: "cloud_tenant_JY346232"
    )
}
