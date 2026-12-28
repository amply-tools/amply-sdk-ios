import AmplySDK
import Foundation

/// Apple's attribution record. Every value is text: ids are past 32 bits and must stay exact.
struct AppleAdsAnswer: Equatable {
    /// The source name and, for an attributed install, the network. Frozen: campaigns read it.
    static let source = "apple_ads"

    private static let sampleId = "1234567890"
    private static let extraKeys = [
        "orgId", "claimType", "countryOrRegion", "supplyPlacement", "clickDate", "impressionDate",
    ]

    /// Apple's words → the ones every source uses.
    private static let conversionTypes = ["Download": "install", "Redownload": "reinstall"]

    let isAttributed: Bool
    private let values: [String: String]

    /// Nil when the body is not an attribution record.
    init?(json: Data) {
        guard
            let record = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any],
            let attributed = record["attribution"] as? NSNumber,
            CFGetTypeID(attributed) == CFBooleanGetTypeID()
        else { return nil }
        isAttributed = attributed.boolValue
        values = record.compactMapValues(Self.text)
    }

    subscript(key: String) -> String? { values[key] }

    /// What a development build gets instead of a record. Kept, it would attribute
    /// every tester to a campaign that does not exist.
    var isSample: Bool {
        isAttributed && values["campaignId"] == Self.sampleId && values["adGroupId"] == Self.sampleId
    }

    /// `attribution: false` is NOT "organic": Apple also answers so when the ad group targets by age
    /// or gender, and it knows nothing of other networks.
    var attribution: AmplyAttribution {
        guard isAttributed else {
            return AmplyAttribution.Builder(source: Self.source, status: .notAttributed).build()
        }
        let builder = AmplyAttribution.Builder(source: Self.source, status: .attributed)
            .network(value: Self.source)
            .campaignId(value: values["campaignId"])
            .adGroupId(value: values["adGroupId"])
            .adId(value: values["adId"])
            .keywordId(value: values["keywordId"])
            .conversionType(value: values["conversionType"].map { Self.conversionTypes[$0] ?? $0 })
        for key in Self.extraKeys {
            _ = builder.extra(key: key, value: values[key])
        }
        return builder.build()
    }

    /// `NSNumber.stringValue` of a JSON integer is exact up to 64 bits; it never goes through a double.
    private static func text(_ value: Any) -> String? {
        switch value {
        case let string as String: return string
        case let number as NSNumber where CFGetTypeID(number) != CFBooleanGetTypeID(): return number.stringValue
        default: return nil
        }
    }
}
