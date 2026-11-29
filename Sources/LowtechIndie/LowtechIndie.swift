import Defaults
import Lowtech
import Sparkle

// MARK: - UpdateCheckInterval

public enum UpdateCheckInterval: Int, CaseIterable {
    // An hour is the shortest interval Sparkle accepts (SUMinimumUpdateCheckInterval).
    case hourly = 3600
    case everyThreeHours = 10800
    case everySixHours = 21600
    case everyTwelveHours = 43200
    case daily = 86400
    case everyThreeDays = 259_200
    case weekly = 604_800
}

// MARK: - UpdateChannel

public enum UpdateChannel: UInt8, Defaults.Serializable {
    case release = 0
    case beta = 1
}

public extension Defaults.Keys {
    static let silentUpdates = Key<Bool>("SUAutomaticallyUpdate", default: false)
    static let checkForUpdates = Key<Bool>("SUEnableAutomaticChecks", default: true)
    static let updateCheckInterval = Key<Int>("SUScheduledCheckInterval", default: 86400)
    static let updateChannel = Key<UpdateChannel>("updateChannel", default: .release)
    /// Off: a scheduled check that finds an update brings Sparkle's update window forward
    /// instead of showing the app's own small reminder.
    static let gentleUpdateReminders = Key<Bool>("gentleUpdateReminders", default: true)
}

/// Sparkle allowed channels computed from the current `Defaults[.updateChannel]`.
///
/// Each app's `SPUUpdaterDelegate.allowedChannels(for:)` can return this directly:
/// `func allowedChannels(for _: SPUUpdater) -> Set<String> { lowtechAllowedChannels() }`
public func lowtechAllowedChannels() -> Set<String> {
    Defaults[.updateChannel] == .beta ? ["beta"] : []
}

// MARK: - UpdateManager

public class UpdateManager: ObservableObject {
    @Published public var newVersion: String? = nil
    @Published public var updater: SPUUpdater? = nil

    /// Names of the Update reminder choices. An app sets them at launch to say where its gentle reminder appears.
    public var gentleReminderLabel = String(localized: "Gentle", table: "Lowtech", comment: "Update reminder: a small notice inside the app")
    public var dialogReminderLabel = String(localized: "Dialog", table: "Lowtech", comment: "Update reminder: the update window comes forward")
}

public let UM = UpdateManager()

// MARK: - LowtechIndieAppDelegate

open class LowtechIndieAppDelegate: LowtechAppDelegate, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    public static var indieDelegate: LowtechIndieAppDelegate? {
        guard let instance = LowtechAppDelegate.instance else {
            return nil
        }
        return instance as? LowtechIndieAppDelegate
    }

    public lazy var updateController = initUpdater()

    public var supportsGentleScheduledUpdateReminders: Bool {
        true
    }

    public func standardUserDriverShouldHandleShowingScheduledUpdate(_: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        // If the standard user driver will show the update in immediate focus (e.g. near app launch),
        // then let Sparkle take care of showing the update.
        // Otherwise we will handle showing any other scheduled updates
        immediateFocus
    }

    public func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state _: SPUUserUpdateState) {
        // We will ignore updates that the user driver will handle showing
        // This includes user initiated (non-scheduled) updates
        guard !handleShowingUpdate else {
            return
        }

        // With gentle reminders off, bring Sparkle's update window forward right away, the way a click on the
        // gentle reminder does (`checkForUpdates` during a scheduled session shows its alert in focus).
        guard Defaults[.gentleUpdateReminders] else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.updateController.checkForUpdates(nil)
            }
            return
        }

        // Attach a gentle UI indicator on our window
        UM.newVersion = update.displayVersionString
    }

    public func standardUserDriverWillFinishUpdateSession() {
        // We will dismiss our gentle UI indicator if the user session for the update finishes
        UM.newVersion = nil
    }

    func initUpdater() -> SPUStandardUpdaterController {
        let up = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        up.startUpdater()
        return up
    }
}

public func checkForUpdates() {
    (LowtechIndieAppDelegate.instance as? LowtechIndieAppDelegate)?.updateController.checkForUpdates(nil)
}
