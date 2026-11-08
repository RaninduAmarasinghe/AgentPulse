
import Foundation

struct ModelPricing: Identifiable, Codable, Sendable {

    let id: String
    let provider: String
    let modelName: String

    // USD per million tokens
    let inputPrice: Double
    let cachedInputPrice: Double
    let outputPrice: Double

    init(
        id: String,
        provider: String,
        modelName: String,
        inputPrice: Double,
        cachedInputPrice: Double,
        outputPrice: Double
    ) {
        self.id = id
        self.provider = provider
        self.modelName = modelName
        self.inputPrice = inputPrice
        self.cachedInputPrice = cachedInputPrice
        self.outputPrice = outputPrice
    }
}
