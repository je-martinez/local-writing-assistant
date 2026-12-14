import Foundation
import SidecarCore

// JSON Lines on stdin and stdout. stderr gets sequence numbers, timings, error codes and counts only:
// never text, never wire ids. At end of input, model calls get a bounded wait before exit.
let stdout = FileHandle.standardOutput
let stderr = FileHandle.standardError
let sidecar = Sidecar(
    backend: SystemModelBackend(),
    emit: { stdout.write($0) },
    log: { stderr.write(Data("fm-sidecar \($0)\n".utf8)) })

for try await line in FileHandle.standardInput.bytes.lines {
    await sidecar.handle(line)
}
await sidecar.drain()
