import Foundation
import os.log

// MARK: - Shared Loggers

let logBridge = Logger(subsystem: "com.voxtral.ptt", category: "bridge")
let logHotkey = Logger(subsystem: "com.voxtral.ptt", category: "hotkey")
let logPaste  = Logger(subsystem: "com.voxtral.ptt", category: "paste")

let debugMode = ProcessInfo.processInfo.environment["VOXTRAL_DEBUG"] == "1"
