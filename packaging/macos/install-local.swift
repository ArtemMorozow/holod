#!/usr/bin/swift
import AppKit
import Darwin
import Foundation
import Security

struct InstallError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

func run(_ executable: String, _ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw InstallError("\(executable) exited with status \(process.terminationStatus)")
    }
}

func signedCode(_ url: URL) throws -> SecStaticCode {
    var code: SecStaticCode?
    guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code else {
        throw InstallError("Could not read code signature at \(url.path)")
    }
    return code
}

func isAdHoc(_ code: SecStaticCode) throws -> Bool {
    var info: CFDictionary?
    guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
          let flags = (info as NSDictionary?)?[kSecCodeInfoFlags] as? UInt32 else {
        throw InstallError("Could not read signing flags.")
    }
    return flags & SecCodeSignatureFlags.adhoc.rawValue != 0
}

func install() throws {
    let fm = FileManager.default
    let scripts = URL(fileURLWithPath: #filePath).standardizedFileURL.deletingLastPathComponent()
    let build = scripts.deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("dist/Holod.app")
    let applications = URL(fileURLWithPath: "/Applications", isDirectory: true)
    let target = applications.appendingPathComponent("Holod.app")
    let id = "io.github.artemmorozow.holod"
    let cache = try fm.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        .appendingPathComponent(id)
    try fm.createDirectory(at: cache, withIntermediateDirectories: true)
    let lock = open(cache.appendingPathComponent("install.lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
    guard lock >= 0 else { throw POSIXError(.EACCES) }
    defer { close(lock) }
    guard flock(lock, LOCK_EX | LOCK_NB) == 0 else { throw InstallError("Another installation is running.") }

    try run(scripts.appendingPathComponent("build.sh").path, ["--local-install"])
    let stage = applications.appendingPathComponent(".holod-\(UUID().uuidString)")
    try fm.createDirectory(at: stage, withIntermediateDirectories: false)
    var cleanStage = true
    defer { if cleanStage { try? fm.removeItem(at: stage) } }
    let staged = stage.appendingPathComponent("Holod.app")
    try run("/usr/bin/ditto", [build.path, staged.path])
    try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", staged.path])
    let candidate = try signedCode(staged)
    guard try !isAdHoc(candidate) else { throw InstallError("Local updates require a signing certificate.") }
    let existing = fm.fileExists(atPath: target.path)
    if existing {
        guard try target.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false,
              Bundle(url: target)?.bundleIdentifier == id else {
            throw InstallError("Unexpected application at \(target.path)")
        }
        let installedCode = try signedCode(target)
        if try !isAdHoc(installedCode) {
            var requirement: SecRequirement?
            guard SecCodeCopyDesignatedRequirement(installedCode, [], &requirement) == errSecSuccess,
                  let requirement,
                  SecStaticCodeCheckValidity(candidate, [], requirement) == errSecSuccess else {
                throw InstallError("Signing identity changed. Use the identity of the installed Holod.")
            }
        }
    }
    func running() -> [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: id).filter {
            $0.bundleURL?.standardizedFileURL.path == target.path && !$0.isTerminated
        }
    }
    let previous = running()
    for app in previous { _ = app.terminate() }
    let deadline = Date().addingTimeInterval(10)
    while !running().isEmpty && Date() < deadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    }
    guard running().isEmpty else { throw InstallError("Holod is still running.") }

    // Both bundles are on the same volume. Swapping keeps the old copy available for rollback.
    func moveBundle(_ flags: UInt32) throws {
        guard renamex_np(staged.path, target.path, flags) == 0 else {
            throw InstallError("Could not install Holod: \(String(cString: strerror(errno)))")
        }
    }
    var installed = false
    do {
        try moveBundle(existing ? UInt32(RENAME_SWAP) : UInt32(RENAME_EXCL))
        installed = true
        try run("/usr/bin/open", [target.path])
        let startupDeadline = Date().addingTimeInterval(5)
        while running().isEmpty && Date() < startupDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        guard !running().isEmpty else { throw InstallError("Holod exited during launch.") }
    } catch {
        if existing && installed {
            cleanStage = false
            do { try moveBundle(UInt32(RENAME_SWAP)) } catch {
                throw InstallError("Rollback failed. Previous Holod is at \(staged.path). \(error)")
            }
            cleanStage = true
        } else if installed {
            try fm.moveItem(at: target, to: staged)
        }
        if !previous.isEmpty { try run("/usr/bin/open", [target.path]) }
        throw error
    }
    print("Installed and launched \(target.path)")
}

do {
    try install()
} catch {
    FileHandle.standardError.write(Data("Holod: \(error.localizedDescription)\n".utf8))
    exit(1)
}
