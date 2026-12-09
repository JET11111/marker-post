import ActivityKit
import SwiftUI
import WidgetKit

// The Live Activity: the live surface. It shows the nearest marker post on the
// Lock Screen, in the Dynamic Island, and (through the "small" family) on the
// CarPlay Dashboard and the Apple Watch Smart Stack.
//
// These views cannot read location or the network. They draw exactly what the
// app last sent, so the time of the fix is always on screen and a stale post
// is dimmed and labelled. Nothing here is a button: it is seen while driving,
// and CarPlay ignores controls anyway.
//
// Three rules shape every layout below:
//   * The time is never the part that gets cut. It has a line to itself, the
//     full width of the surface, and shrinks to fit.
//   * The line under the post can be long ("Link M27B/M3B · survey date
//     unknown"). It also gets a full-width line, shrinks a little to fit, and
//     if it still cannot fit it is cut at the end. It is never reworded.
//   * A post that is no longer current says so in words, or with a symbol
//     where there is no room for words. Never by brightness alone.

// MARK: - What to show

/// Everything the views need from one update, worked out once.
struct LivePost {
    /// Nil while waiting for the first GPS fix.
    let snapshot: PostSnapshot?
    /// A short problem from the app ("Precise Location is off"), or nil.
    let problem: String?
    /// True when the post must not be read as current: either the app said so,
    /// or iOS did because no update arrived by the date the app promised one.
    /// The second catches the app being stopped without the chance to say so.
    let stale: Bool
    /// When this Live Activity started; shown while there is no fix to time.
    let startedAt: Date
    /// When these views were drawn. iOS draws them again each time the app
    /// sends an update and when the post goes out of date, not in between.
    let now: Date

    init(_ context: ActivityViewContext<MarkerPostActivityAttributes>) {
        let state = context.state
        snapshot = state.snapshot
        if let text = state.problem, !text.isEmpty {
            problem = text
        } else {
            problem = nil
        }
        if let current = state.snapshot {
            stale = current.stale || context.isStale
        } else {
            stale = false
        }
        startedAt = context.attributes.startedAt
        now = Date()
    }

    /// The same values without a running Live Activity: for the pictures that
    /// ios/SurfacePictures draws of these views, which a simulator cannot show.
    init(snapshot: PostSnapshot?, problem: String?, stale: Bool, startedAt: Date, now: Date) {
        self.snapshot = snapshot
        self.problem = problem
        self.stale = snapshot == nil ? false : stale
        self.startedAt = startedAt
        self.now = now
    }

    /// "Updated 14:32", "No GPS since 14:32", or "Started 14:02" before the
    /// first fix. Always 24-hour. A time that is not from the day the views
    /// were drawn on carries its day: "No GPS since 21 Nov, 14:32".
    var timeText: String {
        if let snapshot {
            let words = SurfaceText.liveWords(stale: stale)
            return "\(words) \(SurfaceText.time(snapshot.fixTime, now: now))"
        }
        return "Started \(SurfaceText.time(startedAt, now: now))"
    }

    /// The time on CarPlay and the watch, where every point of width goes to
    /// the post: the clock time alone while the post is current ("14:32"),
    /// "No GPS 14:32" once it is not, and for a post from an earlier day its
    /// day alone ("No GPS 8 Dec"), the hour mattering less by then.
    /// "Started 14:02" before the first fix. The same short words as
    /// SurfaceText's shortest one-line forms.
    var shortTimeText: String {
        if let snapshot {
            let fix = snapshot.fixTime
            if stale && SurfaceText.isAnotherDay(fix, now: now) {
                return "No GPS \(SurfaceText.day(fix, now: now))"
            }
            let when = SurfaceText.time(fix, now: now)
            return stale ? "No GPS \(when)" : when
        }
        return "Started \(SurfaceText.time(startedAt, now: now))"
    }
}

// MARK: - Configuration

struct MarkerPostLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MarkerPostActivityAttributes.self) { context in
            // Lock Screen and banner; also CarPlay and Apple Watch, which ask
            // for the "small" family declared at the bottom.
            LiveActivityContent(post: LivePost(context))
                .activityBackgroundTint(PostPalette.nightSurface)
                .activitySystemActionForegroundColor(PostPalette.nightText)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    IslandLeading(post: LivePost(context))
                }
                DynamicIslandExpandedRegion(.center) {
                    IslandCentre(post: LivePost(context))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    IslandBottom(post: LivePost(context))
                }
            } compactLeading: {
                IslandCompactLeading(post: LivePost(context))
            } compactTrailing: {
                IslandCompactTrailing(post: LivePost(context))
            } minimal: {
                IslandMinimal(post: LivePost(context))
            }
            .keylineTint(PostPalette.amberOnDark)
        }
        .supplementalActivityFamilies([.small])
    }
}

// MARK: - Shared pieces

/// The time line, in the warning colour when the post is stale.
private struct LiveTime: View {
    let post: LivePost
    let size: CGFloat

    private var colour: Color { post.stale ? PostPalette.warning : PostPalette.nightSecondary }

    var body: some View {
        PostTimeLine(text: post.timeText, size: size, colour: colour, emphasised: post.stale)
    }
}

/// The line under the post: the problem, in the warning colour, when there is
/// one; otherwise the context line ("J4 – J5"); otherwise nothing.
///
/// It is always given a line of its own, the full width of the surface. The
/// context is shown word for word on one line: it shrinks a little to fit,
/// and if it still cannot fit it is cut at the end.
private struct LiveContext: View {
    let post: LivePost
    let snapshot: PostSnapshot
    let contextSize: CGFloat
    let problemSize: CGFloat
    /// A problem is a short sentence, so where there is height for it, it may
    /// wrap onto a second line instead of shrinking.
    let problemLines: Int
    /// How a problem that wraps is lined up: centred in the Dynamic Island,
    /// where everything under the post is centred.
    var alignment: TextAlignment = .leading

    private var contextColour: Color { post.stale ? PostPalette.nightSecondary : PostPalette.nightText }

    var body: some View {
        if let problem = post.problem {
            Text(verbatim: problem)
                .font(.system(size: problemSize, weight: .semibold))
                .foregroundStyle(PostPalette.warning)
                .multilineTextAlignment(alignment)
                .lineLimit(problemLines)
                .minimumScaleFactor(0.6)
        } else if !snapshot.context.isEmpty {
            Text(verbatim: snapshot.context)
                .font(.system(size: contextSize, weight: .semibold))
                .foregroundStyle(contextColour)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}

/// Before the first fix: say so, with any problem underneath.
private struct LiveWaiting: View {
    let post: LivePost
    let titleSize: CGFloat
    let detailSize: CGFloat
    /// Lines the problem may take: two where there is height for them.
    let detailLines: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Waiting for GPS…")
                .font(.system(size: titleSize, weight: .bold))
                .foregroundStyle(PostPalette.nightText)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if let problem = post.problem {
                Text(verbatim: problem)
                    .font(.system(size: detailSize, weight: .semibold))
                    .foregroundStyle(PostPalette.warning)
                    .multilineTextAlignment(.leading)
                    .lineLimit(detailLines)
                    .minimumScaleFactor(0.6)
            }
        }
    }
}

/// A symbol for the narrow Dynamic Island slots, where there is no room for
/// words: a warning triangle for a problem, a struck-out location arrow for a
/// post that is no longer current, and a plain location arrow while waiting
/// for the first fix.
private struct IslandGlyph: View {
    let post: LivePost

    var body: some View {
        if let problem = post.problem {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(PostPalette.warning)
                .accessibilityLabel(Text(verbatim: problem))
        } else if post.stale {
            Image(systemName: "location.slash.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(PostPalette.warning)
                .accessibilityLabel(Text("No GPS"))
        } else {
            Image(systemName: "location")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(PostPalette.nightSecondary)
                .accessibilityLabel(Text("Waiting for GPS"))
        }
    }
}

/// The chainage alone, in amber, scaled to fit the narrowest slots. It has no
/// carriageway letter: where there is no room for the chip, which shows
/// whether the letter is confirmed, the letter is left out altogether.
private struct IslandChainage: View {
    let snapshot: PostSnapshot
    /// Stale: the number loses its amber.
    let dimmed: Bool

    var body: some View {
        Text(verbatim: snapshot.km.isEmpty ? snapshot.ref : snapshot.km)
            .font(.system(size: 13, weight: .heavy).monospacedDigit())
            .foregroundStyle(dimmed ? PostPalette.nightSecondary : PostPalette.amberOnDark)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            // The narrowest slot is a circle 28 pt across. Kept a little
            // clear of its edge, so the first and last digits are never
            // clipped by the curve.
            .padding(.horizontal, 2)
    }
}

// MARK: - Lock Screen, CarPlay and Apple Watch

/// Chooses the layout for where the Live Activity is being shown.
struct LiveActivityContent: View {
    @Environment(\.activityFamily) private var activityFamily

    let post: LivePost

    var body: some View {
        switch activityFamily {
        case .small:
            LiveActivitySmall(post: post)
        default:
            LiveActivityLockScreen(post: post)
        }
    }
}

/// Lock Screen and banner. Three lines, each the full width of the card: the
/// road and the post, the line under them, and the time. The post is as large
/// as the 160 pt height iOS allows will take: about 151 pt tall with the post
/// at its largest. ios/SurfacePictures checks every sample against the 160.
///
/// Not private: ios/SurfacePictures draws it (and checks that 160).
struct LiveActivityLockScreen: View {
    let post: LivePost

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let snapshot = post.snapshot {
                HStack(alignment: .center, spacing: 10) {
                    RoadBadge(road: snapshot.road, roadClass: snapshot.roadClass, fontSize: 19,
                              style: PostStyle.night, dimmed: post.stale)
                    // The number is given its room first. A long interchange
                    // name wraps inside its badge before the number steps
                    // down a size.
                    FittedPostNumber(snapshot: snapshot, large: 66, medium: 56, small: 46,
                                     style: PostStyle.night, dimmed: post.stale)
                        .layoutPriority(1)
                }
                // One line for a problem too: every problem the app sends fits
                // on one at the narrowest phone, and a second line would take
                // the card over 160 pt now that the post is this large.
                LiveContext(post: post, snapshot: snapshot, contextSize: 16, problemSize: 15,
                            problemLines: 1)
            } else {
                Text("Marker Post")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(PostPalette.nightSecondary)
                    .lineLimit(1)
                LiveWaiting(post: post, titleSize: 26, detailSize: 15, detailLines: 2)
            }
            LiveTime(post: post, size: 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

/// CarPlay Dashboard and Apple Watch Smart Stack. Apple's sizes for this
/// family are 240 x 78, 240 x 100 and 170 x 78 pt in CarPlay, and from
/// 152 x 69.5 pt (40 mm) to 198 x 81.5 pt (49 mm) on Apple Watch.
///
/// The post is what is read here, at a glance from the driving seat, so it is
/// drawn as large as the panel allows. Layouts are tried from the largest post
/// down, and the first that fits the panel in both directions is used. Two
/// arrangements are tried at each size:
///   * Tall: the post alone on the top line, across the whole panel; under it
///     one small line with the road, the section and the time. This wins on
///     the taller panel (240 x 100) and the narrow one (170 x 78).
///   * Side: road, section and time in a slim column on the left, the post at
///     the full height of the panel beside it. This wins on the short, wide
///     panel (240 x 78).
/// The time is written short here ("14:32", "No GPS 14:32") so that the width
/// goes to the post.
///
/// A problem ("Precise Location is off") is never cut short: it takes the place
/// of the section where it fits there in full, and otherwise has a line of its
/// own, the post stepping down a size to make room. Side is not used with a
/// problem: its column is too narrow to read one.
///
/// Not private: ios/SurfacePictures draws it at each of those sizes.
struct LiveActivitySmall: View {
    let post: LivePost

    /// Post sizes to try, largest first. 76 is the most the tallest panel
    /// (240 x 100) has height for, with a short number beside the column.
    static let postSizes: [CGFloat] = [76, 74, 72, 70, 68, 66, 64, 62, 60, 58, 56, 54, 52, 50,
                                       48, 46, 44, 42, 40, 38, 36, 34, 32, 30, 28, 26, 24, 22]

    var body: some View {
        Group {
            if let snapshot = post.snapshot {
                ViewThatFits {
                    ForEach(Self.postSizes, id: \.self) { size in
                        LiveSmallTall(post: post, snapshot: snapshot, size: size, problemLine: false)
                        if post.problem == nil {
                            LiveSmallSide(post: post, snapshot: snapshot, size: size)
                        } else {
                            LiveSmallTall(post: post, snapshot: snapshot, size: size, problemLine: true)
                        }
                    }
                    // Used only if nothing above fits at full size, which none
                    // of Apple's sizes needs: the smallest, left to shrink.
                    LiveSmallTall(post: post, snapshot: snapshot, size: 20, problemLine: post.problem != nil)
                }
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    LiveWaiting(post: post, titleSize: 17, detailSize: 12, detailLines: 1)
                    LiveTime(post: post, size: 10)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The lettering here is light whatever the car's or the watch's
        // appearance, so this layout brings its own navy card rather than
        // trusting what the system puts behind it.
        .background(PostPalette.nightSurface)
    }
}

/// The short time, in the warning colour once the post is no longer current.
/// It is never the part that gets cut: the line it is on cuts the section
/// first.
private struct LiveSmallTime: View {
    let post: LivePost
    let size: CGFloat

    var body: some View {
        PostTimeLine(text: post.shortTimeText, size: size,
                     colour: post.stale ? PostPalette.warning : PostPalette.nightSecondary,
                     emphasised: post.stale)
    }
}

/// The section ("J4 – J5"). It asks for no width of its own, so it never
/// makes the post smaller: it takes what is left on its line, shrinks a
/// little, and is then cut at the end.
private struct LiveSmallSection: View {
    let post: LivePost
    let snapshot: PostSnapshot
    let size: CGFloat

    var body: some View {
        Text(verbatim: snapshot.context)
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(post.stale ? PostPalette.nightSecondary : PostPalette.nightText)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
    }
}

/// A problem, in the warning colour. Beside the road it asks for its full
/// width, so that arrangement is only chosen where the whole of it can be
/// read. On a line of its own it has the width of the panel, and shrinks a
/// little if it must.
private struct LiveSmallProblem: View {
    let text: String
    let size: CGFloat
    let ownLine: Bool

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(PostPalette.warning)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(minWidth: 0, idealWidth: ownLine ? 0 : nil, maxWidth: .infinity, alignment: .leading)
    }
}

/// The post alone across the top, the road, section and time under it. A
/// problem goes beside the road in place of the section, or with
/// `problemLine` on a line of its own between the post and the road.
private struct LiveSmallTall: View {
    let post: LivePost
    let snapshot: PostSnapshot
    let size: CGFloat
    let problemLine: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PostNumber(snapshot: snapshot, size: size, style: PostStyle.night, dimmed: post.stale)
            if problemLine, let problem = post.problem {
                LiveSmallProblem(text: problem, size: 12, ownLine: true)
            }
            HStack(alignment: .center, spacing: 6) {
                RoadBadge(road: snapshot.road, roadClass: snapshot.roadClass, fontSize: 12,
                          style: PostStyle.night, dimmed: post.stale)
                    .fixedSize()
                if let problem = post.problem, !problemLine {
                    LiveSmallProblem(text: problem, size: 12, ownLine: false)
                } else {
                    LiveSmallSection(post: post, snapshot: snapshot, size: 12)
                }
                LiveSmallTime(post: post, size: 11)
                    .layoutPriority(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Road, section and time in a slim column; the post beside them at the full
/// height of the panel, against its right-hand edge.
private struct LiveSmallSide: View {
    let post: LivePost
    let snapshot: PostSnapshot
    let size: CGFloat

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                RoadBadge(road: snapshot.road, roadClass: snapshot.roadClass, fontSize: 14,
                          style: PostStyle.night, dimmed: post.stale)
                LiveSmallSection(post: post, snapshot: snapshot, size: 12)
                LiveSmallTime(post: post, size: 11)
            }
            // The column takes what the post leaves, so the post is never
            // squeezed: this layout is only chosen where both fit.
            .frame(maxWidth: .infinity, alignment: .leading)
            PostNumber(snapshot: snapshot, size: size, style: PostStyle.night, dimmed: post.stale)
                .fixedSize()
        }
    }
}

// MARK: - Dynamic Island, expanded

/// The road, beside the camera. Before the first fix, a symbol.
private struct IslandLeading: View {
    let post: LivePost

    var body: some View {
        if let snapshot = post.snapshot {
            RoadBadge(road: snapshot.road, roadClass: snapshot.roadClass, fontSize: 16,
                      style: PostStyle.night, dimmed: post.stale)
        } else {
            IslandGlyph(post: post)
        }
    }
}

private struct IslandCentre: View {
    let post: LivePost

    var body: some View {
        if let snapshot = post.snapshot {
            FittedPostNumber(snapshot: snapshot, large: 40, medium: 32, small: 26,
                             style: PostStyle.night, dimmed: post.stale)
        } else {
            Text("Waiting for GPS…")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(PostPalette.nightText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}

/// Under the post, the full width of the island: the line under the post (or
/// a problem), then the time. Before the first fix: any problem, and when the
/// Live Activity started.
///
/// One line each while there is a post above them: iOS may cut off an island
/// taller than 160 pt, and the time is the bottom line.
private struct IslandBottom: View {
    let post: LivePost

    var body: some View {
        VStack(spacing: 2) {
            if let snapshot = post.snapshot {
                LiveContext(post: post, snapshot: snapshot, contextSize: 15, problemSize: 13,
                            problemLines: 1, alignment: .center)
            } else if let problem = post.problem {
                Text(verbatim: problem)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PostPalette.warning)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
            }
            LiveTime(post: post, size: 13)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Dynamic Island, compact and minimal

/// The road, small. A problem takes its place, and so does the symbol for a
/// post that is no longer current: neither is ever hidden in the compact form,
/// and a stale post never differs from a current one in brightness alone.
private struct IslandCompactLeading: View {
    let post: LivePost

    var body: some View {
        if let snapshot = post.snapshot, post.problem == nil, !post.stale {
            if RoadBadge.hasLongName(roadClass: snapshot.roadClass) {
                // An interchange name wraps and shrinks inside its own badge,
                // and must not push the post off the other side.
                RoadBadge(road: snapshot.road, roadClass: snapshot.roadClass, fontSize: 12,
                          style: PostStyle.night)
                    .frame(maxWidth: 62, alignment: .leading)
            } else {
                // A smaller badge for when iOS gives this slot very little
                // width, so that "A3(M)" is not cut short there.
                ViewThatFits(in: .horizontal) {
                    RoadBadge(road: snapshot.road, roadClass: snapshot.roadClass, fontSize: 12,
                              style: PostStyle.night)
                    RoadBadge(road: snapshot.road, roadClass: snapshot.roadClass, fontSize: 9,
                              style: PostStyle.night)
                }
            }
        } else {
            IslandGlyph(post: post)
        }
    }
}

/// The chainage and the carriageway chip (filled when confirmed, outlined
/// when chosen by position only), or "GPS…" before the first fix.
///
/// iOS sometimes gives this slot very little width (the phone on its side, or
/// a second Live Activity sharing the island). So the post is offered at two
/// sizes, and last of all as the chainage alone, which fits a 28 pt slot. A
/// chainage must never be cut off part of the way through.
///
/// ViewThatFits only takes a choice whose full width fits: it makes no
/// allowance for the number shrinking. So each size is offered twice. First
/// as it is. Then counted as narrower than it is (its `idealWidth`), so that
/// it is taken in any slot of that width or more and drawn across the whole
/// slot with its number shrunk to fit. Without the second of each, a post a
/// point too wide for the slot would drop a size, or lose its carriageway
/// letter altogether, in the ordinary island. With them, every slot of 40 pt
/// or more shows the letter.
///
/// The plain choice stays first. Asked how wide it would like to be, with no
/// width on offer, ViewThatFits answers for its first choice, and that
/// answer has to be the real width of the post.
private struct IslandCompactTrailing: View {
    let post: LivePost

    var body: some View {
        if let snapshot = post.snapshot {
            ViewThatFits(in: .horizontal) {
                number(snapshot, size: 15, chip: 16)
                // From 46 pt. In the usual 52 pt slot a chainage of 100.0 or
                // more comes out at about four fifths of its size.
                number(snapshot, size: 15, chip: 16)
                    .frame(idealWidth: 46)
                number(snapshot, size: 12, chip: 14)
                // From 40 pt. In less than that the number would be too
                // small to read beside its chip.
                number(snapshot, size: 12, chip: 14)
                    .frame(idealWidth: 40)
                IslandChainage(snapshot: snapshot, dimmed: post.stale)
            }
        } else {
            Text("GPS…")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(PostPalette.nightSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    /// The post with its chip at one size, in the island's colours.
    private func number(_ snapshot: PostSnapshot, size: CGFloat, chip: CGFloat) -> PostNumber {
        PostNumber(snapshot: snapshot, size: size, style: PostStyle.night,
                   dimmed: post.stale, chipHeight: chip)
    }
}

/// The smallest form: the chainage alone, in amber. There is no room for a
/// time or for words here, so a post that is no longer current is not shown
/// at all: the struck-out location symbol takes its place.
private struct IslandMinimal: View {
    let post: LivePost

    var body: some View {
        if let snapshot = post.snapshot, !post.stale {
            IslandChainage(snapshot: snapshot, dimmed: false)
        } else {
            IslandGlyph(post: post)
        }
    }
}
