// swift-tools-version:5.9
import PackageDescription

// MARK: - Version Configuration
// These values are updated automatically by CI when publishing a release
let version = "0.25.0"
let checksum = "635567d6fc29037767347851da63a26b7e88ea81e6421ce981a39bc4d4cc6841"

let package = Package(
    name: "AmplySDK",
    platforms: [
        .iOS(.v14)
    ],
    products: [
        .library(
            name: "AmplySDK",
            targets: ["AmplySDK"]
        ),
        // Optional: which Apple Ads campaign brought the install.
        .library(
            name: "AmplyAppleAds",
            targets: ["AmplyAppleAds"]
        ),
    ],
    targets: [
        .binaryTarget(
            name: "AmplySDK",
            url: "https://github.com/amply-tools/amply-sdk-ios/releases/download/\(version)/AmplySDK.xcframework.zip",
            checksum: checksum
        ),
        .target(
            name: "AmplyAppleAds",
            dependencies: ["AmplySDK"]
        ),
    ]
)
