import Foundation
import SidecarCore

// JSON Lines on stdin and stdout. stderr gets ids, timings and error codes only, never text.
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
