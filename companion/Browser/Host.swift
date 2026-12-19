import DoOnceCore
import Foundation

/// Chrome native messaging on macOS. No socket, localhost listener or log file.
@main struct NativeHost {
    static let origin = "chrome-extension://iadibfininhciagcgbhbdnmijbdlcegb/"

    private struct Packet: Encodable {
        let id: Int
        let result: Outcome
    }
    private static func receive(_ count: Int) throws -> Data? {
        var bytes = Data()
        while bytes.count < count {
            guard let chunk = try FileHandle.standardInput.read(upToCount: count - bytes.count),
                !chunk.isEmpty
            else { return nil }
            bytes.append(chunk)
        }
        return bytes
    }

    static func main() {
        guard CommandLine.arguments.dropFirst().first == origin else { return }
        #if BRIDGE_FIXTURE
            guard let path = ProcessInfo.processInfo.environment["DOONCE_FIXTURE_FOLDER"] else { return }
            let storage = LocalStore(folder: URL(fileURLWithPath: path, isDirectory: true))
        #else
            let storage = LocalStore.standard
        #endif
        var bridge = Bridge(store: storage)
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        do {
            while let header = try receive(4) {
                let count = Int(header.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
                guard (1...200_000).contains(count), let body = try receive(count) else { return }
                let message = try decoder.decode(Command.self, from: body)
                let answer = bridge.handle(message, now: ProcessInfo.processInfo.systemUptime)
                let data = try encoder.encode(Packet(id: message.id, result: answer))
                guard data.count <= 256_000 else { return }
                var length = UInt32(data.count)
                var buffer = withUnsafeBytes(of: &length) { Data($0) }
                buffer.append(data)
                try FileHandle.standardOutput.write(contentsOf: buffer)
            }
        } catch {
            // A malformed frame or a closed pipe ends this session silently.
            return
        }
    }
}
