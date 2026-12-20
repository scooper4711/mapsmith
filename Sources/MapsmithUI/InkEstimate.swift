import Foundation
import MapsmithCore

/// The ink a plan needs in all, and the plan it was worked out for.
struct InkEstimate: Equatable {
    struct Key: Equatable {
        let itemID: UUID
        let plan: TilePlan
        let page: PageGeometry
        /// Two crops of one size give the same plan, but not the same ink.
        let crop: MapCrop?
    }

    let key: Key
    let coverage: InkCoverage
    let pageCount: Int
}
