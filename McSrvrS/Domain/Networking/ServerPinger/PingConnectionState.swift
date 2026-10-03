import Foundation

nonisolated final class PingConnectionState: @unchecked Sendable {
    typealias PingResult = Result<ServerStatus.StatusData, ServerPingerError>

    private let lock = NSLock()
    private var continuation: CheckedContinuation<PingResult, Never>?
    private var pendingResult: PingResult?
    private var didResume = false

    func setContinuation(
        _ continuation: CheckedContinuation<PingResult, Never>
    ) {
        lock.lock()

        if didResume {
            let result = pendingResult ?? .failure(.cancelled)
            pendingResult = nil
            lock.unlock()
            continuation.resume(returning: result)
            return
        }

        self.continuation = continuation
        lock.unlock()
    }

    func resume(returning result: PingResult) {
        lock.lock()
        guard !didResume else {
            lock.unlock()
            return
        }

        didResume = true
        let continuation = continuation
        self.continuation = nil

        if continuation == nil {
            pendingResult = result
        }

        lock.unlock()

        continuation?.resume(returning: result)
    }
}
