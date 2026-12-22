// swift-tools-version: 6.4
import PackageDescription

let typeCheckBudgetMS = Context.environment["AEMI_TYPECHECK_BUDGET_MS"].flatMap { Int($0) } ?? 100
let testTypeCheckBudgetMS = max(300, typeCheckBudgetMS)
let timingFlags: [SwiftSetting] = [
    .unsafeFlags([
        "-Xfrontend", "-warn-long-function-bodies=\(typeCheckBudgetMS)",
        "-Xfrontend", "-warn-long-expression-type-checking=\(typeCheckBudgetMS)"
    ])
]

let testTimingFlags: [SwiftSetting] = [
    .unsafeFlags([
        "-Xfrontend", "-warn-long-function-bodies=\(testTypeCheckBudgetMS)",
        "-Xfrontend", "-warn-long-expression-type-checking=\(testTypeCheckBudgetMS)",
        "-enable-actor-data-race-checks"
    ])
]

let strictSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .treatAllWarnings(as: .error),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault")
]

let kernelSettings: [SwiftSetting] = strictSettings + timingFlags + [.strictMemorySafety()]
let testSettings: [SwiftSetting] = strictSettings + testTimingFlags

let package = Package(
    name: "AemiLisp",
    platforms: [.macOS(.v15), .iOS(.v18), .tvOS(.v18), .watchOS(.v11), .visionOS(.v2)],
    products: [
        .library(name: "AemiLisp", targets: ["AemiLisp"])
    ],
    dependencies: [
        .package(url: "https://github.com/g-cqd/Aemi.git", from: "0.1.14"),
        .package(url: "https://github.com/g-cqd/AemiJSON.git", from: "0.2.12"),
        .package(url: "https://github.com/g-cqd/AemiRegex.git", from: "0.1.3"),
        .package(url: "https://github.com/g-cqd/Contracts.git", from: "0.2.8")
    ],
    targets: [
        .target(
            name: "AemiLisp",
            dependencies: [
                .product(name: "AemiKernel", package: "Aemi"),
                .product(name: "AemiKernels", package: "Aemi"),
                .product(name: "AemiText", package: "Aemi"),
                .product(name: "AemiInterner", package: "Aemi"),
                .product(name: "AemiJSON", package: "AemiJSON"),
                .product(name: "AemiRegex", package: "AemiRegex"),
                .product(name: "Contracts", package: "Contracts")
            ],
            swiftSettings: kernelSettings
        ),
        .testTarget(
            name: "AemiLispTests",
            dependencies: [
                "AemiLisp",
                .product(name: "AemiJSON", package: "AemiJSON")
            ],
            swiftSettings: testSettings
        )
    ]
)
