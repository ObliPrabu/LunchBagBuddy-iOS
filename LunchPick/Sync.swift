import Combine
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import UIKit

/// Keeps a signed-in family's kids and choices the same on every device, in
/// profiles/{uid}, which only that account can read. The newest save wins.
/// Android does the same in Sync.kt.
final class Sync {
    static let shared = Sync()

    private var listener: ListenerRegistration?
    private var watcher: AnyCancellable?
    /// What the account already holds, as far as this device knows. Nil until it has answered.
    private var known: NSDictionary?

    @MainActor
    func start(_ profile: Profile) {
        stop()
        guard FirebaseApp.app() != nil, let uid = Auth.auth().currentUser?.uid else { return }
        let device = UIDevice.current.identifierForVendor?.uuidString ?? "apple"
        let doc = Firestore.firestore().collection("profiles").document(uid)
        let defaults = UserDefaults.standard

        listener = doc.addSnapshotListener { [weak self] found, _ in
            guard let self, let found, !found.metadata.hasPendingWrites else { return }
            let previous = defaults.string(forKey: "syncedUid")
            if found.exists {
                if found["device"] as? String != device || previous != uid {
                    profile.restore(found["data"] as? [String: Any] ?? [:])
                    self.known = profile.export() as NSDictionary
                    defaults.set(uid, forKey: "syncedUid")
                } else if self.known == nil {
                    self.known = profile.export() as NSDictionary
                }
            } else if !found.metadata.isFromCache {
                // A new account: give it this device's family, unless that family is someone else's.
                if let previous, previous != uid { profile.forget() }
                let data = profile.export()
                self.known = data as NSDictionary
                doc.setData(["device": device, "data": data])
                defaults.set(uid, forKey: "syncedUid")
            }
        }

        watcher = profile.objectWillChange
            .debounce(for: .milliseconds(800), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, let known = self.known else { return }
                let data = profile.export()
                if !known.isEqual(to: data) {
                    self.known = data as NSDictionary
                    doc.setData(["device": device, "data": data])
                }
            }
    }

    func stop() {
        listener?.remove()
        listener = nil
        watcher = nil
        known = nil
    }
}
