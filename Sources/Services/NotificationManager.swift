import UserNotifications

// Wraps local (on-device) notifications — no server/backend involved. Each
// one is rescheduled from scratch whenever the relevant state changes, so
// there's never a stale notification sitting around promising something
// that's no longer true.
final class NotificationManager {
    static let shared = NotificationManager()

    private let hungryID = "mochi.hungry"
    private let wantsToPlayID = "mochi.wantsToPlay"
    private let checkInID = "mochi.checkIn"
    private let bedtimeID = "mochi.bedtime"

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error {
                print("Mochi — notification permission error: \(error)")
            }
        }
    }

    func scheduleHungry(in hours: Double) {
        schedule(
            id: hungryID,
            title: "Mochi is hungry",
            body: "He could use something to eat.",
            after: hours * 3600
        )
    }

    func scheduleWantsToPlay(in hours: Double) {
        schedule(
            id: wantsToPlayID,
            title: "Mochi wants to play",
            body: "He's been looking at the door.",
            after: hours * 3600
        )
    }

    func scheduleCheckIn(in hours: Double) {
        schedule(
            id: checkInID,
            title: "Mochi misses you",
            body: "You haven't checked on him in a while.",
            after: hours * 3600
        )
    }

    // Bedtime is a fixed daily time, not a relative countdown — uses a
    // calendar trigger so it repeats every day at the chosen time.
    func scheduleBedtime(hour: Int, minute: Int) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [bedtimeID])

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute

        let content = UNMutableNotificationContent()
        content.title = "Time to tuck Mochi in"
        content.body = "It's almost his bedtime."
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: bedtimeID, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    func cancelHungry() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [hungryID])
    }

    func cancelWantsToPlay() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [wantsToPlayID])
    }

    func cancelCheckIn() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [checkInID])
    }

    private func schedule(id: String, title: String, body: String, after seconds: Double) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
        guard seconds > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
}
