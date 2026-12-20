import Foundation
import SwiftData

actor AppModelContainer {
    static let appGroupIdentifier: String = {
        guard
            let identifier = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String,
            !identifier.isEmpty
        else {
            return "group.aaron212.mcsrvrs"
        }
        return identifier
    }()

    static let shared: ModelContainer = {
        do {
            return try make()
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    static func make(allowsSave: Bool = true) throws -> ModelContainer {
        let schema = Schema([
            Server.self,
            ServerStatus.self,
        ])
        let configuration: ModelConfiguration
        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) != nil {
            configuration = ModelConfiguration(
                schema: schema,
                allowsSave: allowsSave,
                groupContainer: .identifier(appGroupIdentifier)
            )
        } else {
            configuration = ModelConfiguration(
                schema: schema,
                allowsSave: allowsSave
            )
        }

        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
