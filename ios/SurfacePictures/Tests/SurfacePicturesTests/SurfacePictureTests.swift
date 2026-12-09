import SwiftUI
import UIKit
import XCTest
@testable import SurfaceViews

// Draws the Live Activity's own views for sample posts, at the sizes iOS gives
// them, and writes contact sheets to ios/SurfacePictures/out:
//
//   lock-screen-<width>.png   the Lock Screen card, every sample, at one width
//   carplay.png               the CarPlay Dashboard panel, every sample, at
//                             Apple's three sizes
//   sizes.txt                 how tall each Lock Screen card came out
//
// It fails if a Lock Screen card is taller than 160 pt: iOS cuts off anything
// taller, and the time is the bottom line. What the pictures show is for a
// person to judge.

@MainActor
final class SurfacePictureTests: XCTestCase {

    // MARK: - Samples

    struct Sample {
        let name: String
        let post: LivePost
    }

    /// Fixed times, so every run draws the same thing. Built in the time zone
    /// the views use, so the clock reads 14:32 wherever this runs.
    private static func at(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private static let now = at(9, 14, 33)
    private static let fix = at(9, 14, 32)
    private static let started = at(9, 7, 2)

    private static func post(_ road: String, _ roadClass: String, _ km: String, _ letter: String,
                             _ context: String, confirmed: Bool = true, fixTime: Date? = nil,
                             stale: Bool = false) -> PostSnapshot {
        let tenth = km.split(separator: ".").map(String.init)
        let ref = "P\(tenth.first ?? km)/\(tenth.count > 1 ? tenth[1] : "0")\(letter)"
        return PostSnapshot(road: road, roadClass: roadClass, km: km, letter: letter, ref: ref,
                            context: context, confirmed: confirmed, fixTime: fixTime ?? fix, stale: stale,
                            tracking: true)
    }

    private static func live(_ snapshot: PostSnapshot?, problem: String? = nil) -> LivePost {
        LivePost(snapshot: snapshot, problem: problem, stale: snapshot?.stale ?? false,
                 startedAt: started, now: now)
    }

    /// The usual post, and the longest and oddest things the app can send
    /// (the longest chainages in the data are M3 118.4 and A303 122.7; the
    /// longest road name and line under the post come from the interchanges).
    static let samples: [Sample] = [
        Sample(name: "M27, the usual",
               post: live(post("M27", "M", "20.9", "A", "J4 – J5"))),
        Sample(name: "Letter not confirmed (outlined)",
               post: live(post("M3", "M", "118.4", "B", "J8 – J9", confirmed: false))),
        Sample(name: "A303, the longest number",
               post: live(post("A303", "A", "122.7", "A", "A34 jct · 1.24 km from post"))),
        Sample(name: "A3(M)",
               post: live(post("A3(M)", "A", "9.1", "B", "J2 – J3"))),
        Sample(name: "Interchange",
               post: live(post("Chilworth · M3 / M27", "O", "14.7", "J",
                               "Link M27A/M3B · survey date unknown", confirmed: false))),
        Sample(name: "No GPS for a while",
               post: live(post("M27", "M", "20.9", "A", "J4 – J5", stale: true))),
        Sample(name: "No GPS since yesterday",
               post: live(post("M27", "M", "20.9", "A", "J4 – J5", fixTime: at(8, 21, 47), stale: true))),
        Sample(name: "A problem",
               post: live(post("M27", "M", "20.9", "A", "J4 – J5"), problem: "Precise Location is off")),
        Sample(name: "Eight-hour notice",
               post: live(post("M27", "M", "20.9", "A", "J4 – J5"), problem: "Ends 14:32. Open Marker Post.")),
        Sample(name: "Waiting for GPS",
               post: live(nil)),
        Sample(name: "Waiting, with a problem",
               post: live(nil, problem: "Location permission needed")),
    ]

    // MARK: - Lock Screen

    /// Card widths in points: about the narrowest iPhone on iOS 18 (a 375 pt
    /// screen), the usual size (402 pt), and a Pro Max (440 pt).
    static let lockScreenWidths: [CGFloat] = [343, 370, 408]

    /// iOS cuts off a Lock Screen Live Activity taller than this.
    static let lockScreenLimit: CGFloat = 160

    func testLockScreen() throws {
        var report: [String] = []
        for width in Self.lockScreenWidths {
            var cells: [Cell] = []
            for sample in Self.samples {
                let card = LiveActivityLockScreen(post: sample.post)
                    .frame(width: width)
                    .background(PostPalette.nightSurface)
                let image = try draw(card, proposed: ProposedViewSize(width: width, height: nil))
                let height = image.size.height
                XCTAssertLessThanOrEqual(
                    height, Self.lockScreenLimit + 0.5,
                    "\(sample.name), \(Int(width)) pt wide, is \(height) pt tall: iOS cuts off anything over 160 pt")
                report.append(String(format: "lock screen  %3.0f pt wide  %5.1f pt tall  %@",
                                     width, height, sample.name))
                cells.append(Cell(label: sample.name, image: image,
                                  detail: String(format: "%.0f × %.0f pt (limit 160)", width, height),
                                  corner: 24))
            }
            let columns = 2
            let sheetWidth = CGFloat(columns) * width + CGFloat(columns - 1) * 24 + 48
            let sheet = contactSheet(
                title: "Lock Screen Live Activity, \(Int(width)) pt wide",
                note: "Drawn by the widget extension's own SwiftUI views. Dark grey around the cards is only the page.",
                cells: cells, columns: columns, width: sheetWidth)
            try write(draw(sheet, scale: 2, proposed: ProposedViewSize(width: sheetWidth, height: nil)),
                      "lock-screen-\(Int(width)).png")
            // The usual post on its own, at phone resolution.
            try write(cells[0].image, "lock-screen-\(Int(width))-usual.png")
        }
        try write(text: report.joined(separator: "\n") + "\n", "sizes.txt")
    }

    // MARK: - CarPlay

    /// Apple's sizes for the "small" Live Activity on the CarPlay Dashboard.
    static let carPlaySizes: [CGSize] = [
        CGSize(width: 240, height: 78), CGSize(width: 240, height: 100), CGSize(width: 170, height: 78),
    ]

    func testCarPlay() throws {
        try drawSmall(sizes: Self.carPlaySizes, file: "carplay",
                      title: "CarPlay Dashboard (iOS 26), Apple's three sizes",
                      note: "The same views at the sizes Apple gives the small Live Activity in CarPlay. The panel brings its own navy card.")
    }

    // MARK: - Apple Watch

    /// The same "small" Live Activity in the watch's Smart Stack: the 40 mm
    /// and 49 mm sizes, the smallest and largest.
    static let watchSizes: [CGSize] = [
        CGSize(width: 152, height: 69.5), CGSize(width: 198, height: 81.5),
    ]

    func testWatch() throws {
        try drawSmall(sizes: Self.watchSizes, file: "watch",
                      title: "Apple Watch Smart Stack, smallest and largest",
                      note: "The watch shows the same small layout as CarPlay.")
    }

    private func drawSmall(sizes: [CGSize], file: String, title: String, note: String) throws {
        var cells: [Cell] = []
        for sample in Self.samples {
            for (index, size) in sizes.enumerated() {
                let panel = LiveActivitySmall(post: sample.post)
                    .frame(width: size.width, height: size.height)
                let image = try draw(panel, proposed: ProposedViewSize(size))
                cells.append(Cell(label: index == 0 ? sample.name : "", image: image,
                                  detail: String(format: "%.0f × %.1f pt", size.width, size.height),
                                  corner: 12))
                if sample.name == Self.samples[0].name {
                    try write(image, String(format: "%@-%.0fx%.0f-usual.png", file, size.width, size.height))
                }
            }
        }
        let columns = sizes.count
        let sheetWidth = max(sizes.reduce(0) { $0 + $1.width } + CGFloat(columns - 1) * 24 + 48, 420)
        let sheet = contactSheet(title: title, note: note, cells: cells, columns: columns, width: sheetWidth)
        try write(draw(sheet, scale: 2, proposed: ProposedViewSize(width: sheetWidth, height: nil)), "\(file).png")
    }

    // MARK: - Drawing

    struct Cell {
        let label: String
        let image: UIImage
        let detail: String
        let corner: CGFloat
    }

    struct DrawFailure: Error, CustomStringConvertible {
        let description: String
    }

    /// ios/SurfacePictures/out. A simulator runs on the Mac itself, so the
    /// test can write straight into the checkout.
    private static let outDir = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // SurfacePicturesTests
        .deletingLastPathComponent()   // Tests
        .deletingLastPathComponent()   // SurfacePictures
        .appendingPathComponent("out", isDirectory: true)

    /// Draws a view at the given scale. The image's size is in points.
    private func draw<V: View>(_ view: V, scale: CGFloat = 3, proposed: ProposedViewSize) throws -> UIImage {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark))
        renderer.scale = scale
        renderer.proposedSize = proposed
        guard let cgImage = renderer.cgImage else {
            throw DrawFailure(description: "ImageRenderer drew nothing")
        }
        return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
    }

    private func contactSheet(title: String, note: String, cells: [Cell], columns: Int,
                              width: CGFloat) -> some View {
        let rows = stride(from: 0, to: cells.count, by: columns).map {
            Array(cells[$0..<min($0 + columns, cells.count)])
        }
        return VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: title)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.white)
            Text(verbatim: note)
                .font(.system(size: 13))
                .foregroundStyle(Color(white: 0.7))
                .fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .topLeading, horizontalSpacing: 24, verticalSpacing: 20) {
                ForEach(rows.indices, id: \.self) { r in
                    GridRow {
                        ForEach(rows[r].indices, id: \.self) { c in
                            self.cellView(rows[r][c])
                        }
                    }
                }
            }
        }
        .padding(24)
        .frame(width: width, alignment: .leading)
        .background(Color(red: 0.16, green: 0.17, blue: 0.19))
    }

    private func cellView(_ cell: Cell) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: cell.label.isEmpty ? " " : cell.label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(white: 0.92))
                .lineLimit(1)
            Image(uiImage: cell.image)
                .clipShape(RoundedRectangle(cornerRadius: cell.corner, style: .continuous))
            Text(verbatim: cell.detail)
                .font(.system(size: 11))
                .foregroundStyle(Color(white: 0.65))
        }
    }

    private func write(_ image: UIImage, _ name: String) throws {
        guard let data = image.pngData() else {
            throw DrawFailure(description: "No PNG for \(name)")
        }
        try FileManager.default.createDirectory(at: Self.outDir, withIntermediateDirectories: true)
        try data.write(to: Self.outDir.appendingPathComponent(name))
        print("picture: \(name)")
    }

    private func write(text: String, _ name: String) throws {
        try FileManager.default.createDirectory(at: Self.outDir, withIntermediateDirectories: true)
        try text.write(to: Self.outDir.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
}
