import SwiftUI

@main
struct GymAppApp: App {
    // Claude  Date 09/03/2026
    // Adopted purely so a tapped notification has somewhere to land — see AppDelegate.
    // A cold launch from a banner is delivered before any view exists, so the delegate
    // has to be in place at didFinishLaunching, which only this adaptor can guarantee.
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = AppStore()
    @StateObject private var theme = ThemeManager()
    // Claude  Date 06/16/2026
    // Live in-progress-workout state (rest timer + mini-bar navigation), shared app-wide.
    @StateObject private var session = WorkoutSession()
    // Claude  Date 06/18/2026
    // Shared profile-card sync (Friends mode). Owns the device identity + push/fetch;
    // no-ops entirely while the user is in Ghost Mode. See CardSyncService.
    @StateObject private var cardSync = CardSyncService()
    // Claude  Date 08/03/2026 last changed: 10/23/2026 by: CLAUDE
    // The Founders Pack (StoreKit 2), which replaced coin packs. Owned at app level, not by
    // the Shop screen, because its transaction listener has to be running whether or not
    // the Shop is open: an Ask to Buy approval can land at any time.
    @StateObject private var foundersStore = FoundersStore()
    // Claude  Date 08/03/2026
    // Keeps the wallet alive across reinstalls and new devices (see CloudWalletSync).
    // Not a @StateObject — it publishes nothing, it just bridges ThemeManager and
    // NSUbiquitousKeyValueStore.
    @State private var cloudWallet = CloudWalletSync()
    // CLAUDE  Date 09/19/2026
    // Weight, body metrics and the calorie plan. Its own store, not part of AppStore, because
    // it is the one thing in the app that never leaves the device — see BodyStore's contract.
    // It loads lazily, so nothing here touches the Keychain before a body screen opens.
    @StateObject private var bodyStore = BodyStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                // CLAUDE  Date 12/27/2026
                // Settings > Appearance > Reduce animations, resolved once for the whole app.
                .resolvesReduceMotion()
                .environmentObject(store)
                // Claude  Date 09/03/2026
                // Notification deep links. A singleton because AppDelegate writes to it
                // from outside the view hierarchy; injected here so RootTabView can
                // observe it like anything else.
                .environmentObject(NotificationRouter.shared)
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(cardSync)
                .environmentObject(foundersStore)
                .environmentObject(bodyStore)
                // Claude  Date 07/16/2026 last changed: 08/03/2026 by: Claude
                // Seed the home-screen widget's shared snapshot on launch. The
                // didSet-driven syncs in AppStore/ThemeManager don't fire during
                // init, so without this the widget would stay stale (or empty)
                // until the user next logs food or changes the theme.
                //
                // 08/03: also brings the wallet up. Order matters — iCloud merges
                // first so a reinstalled device has its spend ledger back, and
                // noteEarned seeds the earned high-water mark (the migration in
                // ThemeManager.init can't:
                // it has no access to the workout history).
                //
                // Claude  Date 08/23/2026
                // 08/23: the daily check-in is recorded here too, and it has to land
                // BEFORE noteEarned — recording the day raises totalCoinsEarned, and
                // doing it after would leave today's +20 sitting outside the wallet
                // until something else happened to republish the earned total.
                .task {
                    // CLAUDE  Date 09/19/2026
                    // Cardio calorie estimates follow the user's weigh-ins once they have any.
                    // A closure rather than a stored copy, so the weight never lands in
                    // profile.json — that file is plaintext and goes into every backup.
                    // Loaded here rather than lazily so a finished workout can price its cardio
                    // against the user's real weight. Before first unlock the read simply
                    // defers (see BodyStore.retryIfUnavailable).
                    bodyStore.loadIfNeeded()
                    store.bodyweightProvider = { [weak bodyStore] in bodyStore?.latestWeightLb }
                    store.syncWidgetSnapshot()
                    theme.syncWidgetSnapshot()
                    cloudWallet.start(theme: theme)
                    store.recordDailyCheckIn()
                    // CLAUDE  Date 09/24/2026 — schedule supplement reminders loaded from disk
                    // (init skips the didSets) and roll the follow-up window forward.
                    store.resyncSupplementReminders()
                    theme.noteEarned(store.totalCoinsEarned)
                    foundersStore.start(theme: theme, store: store)
                }
        }
    }
}
