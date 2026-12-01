import Foundation
import SeukkuKit

/// Payments for the Sticker Shop.
///
/// This build has no App Store products yet, so purchases are **test purchases**: nothing is charged and
/// ownership is saved on this phone only. StoreKit 2 replaces `purchase` once the products exist in
/// App Store Connect (product IDs are already the catalog IDs, e.g. `app.seukku.pack.exam-season`).
struct ShopPurchases {
    static let isTestMode = true

    enum Failure: LocalizedError {
        case cancelled
        var errorDescription: String? { "Purchase cancelled." }
    }

    func purchase(productID: String, price: Price) async throws {
        try await Task.sleep(for: .milliseconds(price.isFree ? 150 : 600))
    }
}
