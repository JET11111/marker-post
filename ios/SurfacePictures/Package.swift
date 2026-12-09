// swift-tools-version: 5.9
import PackageDescription

// Pictures of the Live Activity, drawn from its real SwiftUI views.
//
// The Lock Screen and the CarPlay Dashboard cannot be reached in a simulator
// from the command line, so scripts/smoke-ios.mjs cannot photograph them. This
// package compiles the same Swift files as the widget extension (copied into
// Sources/SurfaceViews by scripts/surface-pictures.mjs, never edited here),
// draws them for sample posts at the sizes iOS gives them, and fails if a Lock
// Screen card is taller than iOS allows.
//
//   node scripts/surface-pictures.mjs      (on a Mac with Xcode; the "ios" workflow runs it)
//
// The pictures land in ios/SurfacePictures/out.
let package = Package(
    name: "SurfacePictures",
    // iOS 18 is written as text: the named constant only exists from package
    // format 6.0 (the same as native/marker-post-plugin/Package.swift).
    platforms: [.iOS("18.0")],
    products: [
        .library(name: "SurfaceViews", targets: ["SurfaceViews"])
    ],
    targets: [
        .target(name: "SurfaceViews", path: "Sources/SurfaceViews"),
        .testTarget(
            name: "SurfacePicturesTests",
            dependencies: ["SurfaceViews"],
            path: "Tests/SurfacePicturesTests")
    ]
)
