import Foundation
import NetworkModesCore

do {
    switch Array(CommandLine.arguments.dropFirst()) {
    case ["status"]:
        let live = try SettingsReader().read()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        print(String(decoding: try encoder.encode(live.settings), as: UTF8.self))
    case ["capture-home"]:
        let repository = ProfileRepository()
        guard !FileManager.default.fileExists(atPath: repository.url.path) else {
            throw ModeError.commandFailed("A Home snapshot already exists. It was not replaced.")
        }
        try repository.save(ProfileLibrary(home: SettingsReader().read().settings))
        print("Home snapshot saved locally.")
    default:
        print("Usage: network-modes status | capture-home")
    }
} catch {
    FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
    exit(1)
}
