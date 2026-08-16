import Combine
import Foundation
import StoreKit

/// StoreKit 2 wrapper for the single non-consumable unlock.
///
/// One product, bought once, valid forever. `Transaction.currentEntitlements`
/// is served from the on-device receipt, so the unlock survives being offline
/// and reinstalls on the same Apple Account without any server of our own.
final class Store: ObservableObject {

    static let shared = Store()

    /// Must match the product ID created in App Store Connect.
    static let proProductID = "com.kuroki.cursorhalo.pro"

    @Published private(set) var product: Product?
    @Published private(set) var isPro = false
    @Published private(set) var isWorking = false
    @Published var errorMessage: String? {
        didSet { scheduleErrorDismissal() }
    }

    private var updatesTask: Task<Void, Never>?
    private var errorTask: Task<Void, Never>?

    private init() {}

    // MARK: - Lifecycle

    func start() {
        // Catches purchases made on another device, Ask-to-Buy approvals and
        // refunds. Must be running before the first purchase call.
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                await self?.apply(update, finish: true)
            }
        }

        Task {
            await loadProduct()
            await refreshEntitlements()
        }
    }

    deinit {
        updatesTask?.cancel()
        errorTask?.cancel()
    }

    /// Messages clear themselves so the panel doesn't keep a stale red-flag
    /// line sitting under the buy button.
    private func scheduleErrorDismissal() {
        errorTask?.cancel()
        guard errorMessage != nil else { return }
        errorTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            self?.errorMessage = nil
        }
    }

    // MARK: - Catalogue

    func loadProduct() async {
        do {
            let products = try await Product.products(for: [Self.proProductID])
            product = products.first
        } catch {
            // Not fatal: the paywall falls back to a generic button label.
            NSLog("Cursor Halo: product load failed: \(error)")
        }
    }

    /// Localised price straight from the App Store, e.g. "¥1,200" or "$8.99".
    var displayPrice: String? { product?.displayPrice }

    // MARK: - Purchase

    func purchase() async {
        guard !isWorking else { return }

        isWorking = true
        defer { isWorking = false }

        if product == nil {
            await loadProduct()
        }
        guard let product else {
            errorMessage = String(
                localized: "pro.unavailable",
                defaultValue: "The App Store is not reachable right now."
            )
            return
        }

        do {
            switch try await product.purchase() {
            case .success(let verification):
                await apply(verification, finish: true)
            case .userCancelled:
                break
            case .pending:
                // Ask to Buy: the entitlement arrives later via Transaction.updates.
                errorMessage = String(
                    localized: "pro.pending",
                    defaultValue: "Waiting for approval. The unlock will apply automatically."
                )
            @unknown default:
                break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func restore() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            try await AppStore.sync()
        } catch {
            // A cancelled sign-in sheet also lands here; entitlements may still
            // be valid, so fall through to the refresh rather than reporting.
            NSLog("Cursor Halo: AppStore.sync failed: \(error)")
        }
        await refreshEntitlements()

        if !isPro {
            errorMessage = String(
                localized: "pro.nothingToRestore",
                defaultValue: "No previous purchase was found on this Apple Account."
            )
        }
    }

    // MARK: - Entitlements

    func refreshEntitlements() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.productID == Self.proProductID,
               transaction.revocationDate == nil {
                unlocked = true
            }
        }
        isPro = unlocked
    }

    private func apply(_ result: VerificationResult<Transaction>, finish: Bool) async {
        guard case .verified(let transaction) = result else { return }

        if transaction.productID == Self.proProductID {
            isPro = (transaction.revocationDate == nil)
        }
        if finish {
            await transaction.finish()
        }
    }
}
