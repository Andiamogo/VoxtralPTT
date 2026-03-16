import Foundation
import ServiceManagement

// MARK: - Preferences

public enum Preferences {
    public static var soundsEnabled: Bool {
        get {
            let key = "soundsEnabled"
            if UserDefaults.standard.object(forKey: key) == nil { return true }
            return UserDefaults.standard.bool(forKey: key)
        }
        set { UserDefaults.standard.set(newValue, forKey: "soundsEnabled") }
    }

    public static var hudEnabled: Bool {
        get {
            let key = "hudEnabled"
            if UserDefaults.standard.object(forKey: key) == nil { return true }
            return UserDefaults.standard.bool(forKey: key)
        }
        set { UserDefaults.standard.set(newValue, forKey: "hudEnabled") }
    }

    public static var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() }
                else        { try SMAppService.mainApp.unregister() }
            } catch {
                // Silently fail — user can toggle again
            }
        }
    }
}
