import SwiftUI

struct CaptainIntro: View {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    let finish: (Bool) -> Void
    @State private var page = 0
    @State private var progress = 0.0

    private var reduceMotion: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-qa-intro-reduce-motion") { return true }
        #endif
        return systemReduceMotion
    }

    private let titles = ["intro_magnet_title", "intro_lineups_title", "intro_score_title"]
    private let details = ["intro_magnet_detail", "intro_lineups_detail", "intro_score_detail"]

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.height < 630
            let height = min(660, proxy.size.height * (compact ? 0.47 : 0.57))
            ScrollView {
                VStack(spacing: compact ? 12 : 20) {
                    HStack {
                        Text(betapeladoName)
                            .font(.system(.title2, design: .serif).weight(.black))
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("intro-brand")
                        Spacer()
                        Button(kL("intro_skip")) { finish(false) }
                            .buttonStyle(CaptainButtonStyle())
                            .accessibilityIdentifier("intro-skip")
                    }
                    IntroStage(progress: reduceMotion ? Double(page) : progress)
                        .frame(height: max(180, height))
                        .frame(maxWidth: 700)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .contentShape(Rectangle())
                        .coordinateSpace(name: "captain-intro-art")
                        .gesture(swipe(width: max(130, min(proxy.size.width, 700) * 0.75)))
                        .accessibilityHidden(true)
                    VStack(spacing: 7) {
                        Text(kL(titles[page]))
                            .font(.system(compact ? .title2 : .largeTitle, design: .serif).weight(.black))
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("intro-page-" + String(page))
                        Text(kL(details[page]))
                            .font(.body).foregroundStyle(CaptainPalette.muted)
                            .frame(maxWidth: 500)
                    }
                    .multilineTextAlignment(.center)
                    pageControls
                }
                .frame(maxWidth: 760).padding(.horizontal, 22).padding(.bottom, 12)
                .frame(minHeight: proxy.size.height, alignment: .center)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(CaptainPalette.charcoal.ignoresSafeArea())
        .foregroundStyle(CaptainPalette.chalk)
    }

    private var pageControls: some View {
        VStack(spacing: 2) {
            HStack(spacing: 0) {
                ForEach(titles.indices, id: \.self) { index in
                    Button { turn(to: index) } label: {
                        Capsule().fill(index == page ? CaptainPalette.brass : CaptainPalette.muted.opacity(0.35))
                            .frame(width: index == page ? 25 : 8, height: 7)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(kL(titles[index]))
                    .accessibilityAddTraits(index == page ? .isSelected : [])
                    .accessibilityIdentifier("intro-dot-" + String(index))
                }
            }
            HStack {
                if page > 0 {
                    Button { turn(to: page - 1) } label: {
                        Label(kL("intro_back"), systemImage: "chevron.left").labelStyle(.iconOnly)
                    }
                    .buttonStyle(CaptainButtonStyle())
                    .accessibilityIdentifier("intro-back")
                }
                Button {
                    if page == titles.count - 1 { finish(true) } else { turn(to: page + 1) }
                } label: {
                    Label(kL(page == titles.count - 1 ? "intro_open" : "intro_next"), systemImage: "arrow.right")
                        .frame(maxWidth: 400)
                }
                .buttonStyle(CaptainButtonStyle(filled: true))
                .accessibilityIdentifier("intro-next")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if page < titles.count - 1 { turn(to: page + 1) }
            case .decrement: if page > 0 { turn(to: page - 1) }
            @unknown default: break
            }
        }
    }

    private func swipe(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .named("captain-intro-art"))
            .onChanged { gesture in
                guard !reduceMotion, abs(gesture.translation.width) > abs(gesture.translation.height) else { return }
                progress = min(2, max(0, Double(page) - Double(gesture.translation.width / width)))
            }
            .onEnded { gesture in
                guard abs(gesture.translation.width) > abs(gesture.translation.height) else { turn(to: page); return }
                let delta = gesture.translation.width
                let estimate = gesture.predictedEndTranslation.width
                let threshold = width * 0.27
                let step = (delta < -threshold || (delta < -24 && estimate < -threshold * 1.65)) ? 1 :
                    ((delta > threshold || (delta > 24 && estimate > threshold * 1.65)) ? -1 : 0)
                if page == titles.count - 1, step == 1 { finish(true) }
                else { turn(to: min(titles.count - 1, max(0, page + step))) }
            }
    }

    private func turn(to index: Int) {
        page = index
        if reduceMotion { progress = Double(index) }
        else { withAnimation(.easeOut(duration: 0.34)) { progress = Double(index) } }
    }
}

private struct IntroStage: View, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private struct Pigment {
        let red: Double
        let green: Double
        let blue: Double
        var color: Color { Color(red: red, green: green, blue: blue) }
        func blended(with other: Self, by fraction: Double) -> Self {
            Self(red: red + (other.red - red) * fraction,
                 green: green + (other.green - green) * fraction,
                 blue: blue + (other.blue - blue) * fraction)
        }
    }

    private let ground = [
        Pigment(red: 0.14, green: 0.32, blue: 0.24),
        Pigment(red: 0.33, green: 0.24, blue: 0.16),
        Pigment(red: 0.19, green: 0.18, blue: 0.30)
    ]
    private let enamel = [
        Pigment(red: 0.98, green: 0.52, blue: 0.33),
        Pigment(red: 0.97, green: 0.82, blue: 0.58),
        Pigment(red: 0.10, green: 0.23, blue: 0.20)
    ]

    var body: some View {
        Canvas { context, size in
            let cursor = max(0, min(2, progress))
            let index = min(1, Int(cursor))
            let mix = cursor - Double(index)
            let bg = ground[index].blended(with: ground[index + 1], by: mix).color
            let metal = enamel[index].blended(with: enamel[index + 1], by: mix).color
            let frame = CGRect(origin: .zero, size: size)
            context.fill(Path(frame), with: .linearGradient(
                Gradient(colors: [bg, CaptainPalette.charcoal]), startPoint: CGPoint(x:size.width,y:0),
                endPoint: CGPoint(x:0,y:size.height * 1.16)
            ))
            grain(in: frame, context: context)
            markings(at: cursor, size: size, context: context)
            let artWidth = min(size.width * 0.78, size.height * 0.90)
            let center = CGPoint(x: size.width * 0.50, y: size.height * (0.50 - 0.018 * sin(cursor * .pi / 2)))
            let outline = hero(at: cursor, center: center, width: artWidth)
            let chalk = 1 - abs(cursor - 1)
            context.fill(outline.offsetBy(dx:4,dy:8), with:.color(.black.opacity(0.30 * (1 - chalk))))
            context.fill(outline, with:.color(metal.opacity(1 - chalk * 0.86)))
            context.stroke(outline, with:.color(CaptainPalette.chalk.opacity(0.50 + chalk * 0.42)),
                           style:StrokeStyle(lineWidth:2 + chalk * 2,lineCap:.round,lineJoin:.round))
            magnetPoles(at: cursor, center: center, width: artWidth, context: context)
            magnets(at: cursor, size: size, context: context)
            if cursor > 1 { score(at: cursor - 1, center: center, width: artWidth, context: context) }
        }
    }

    private func grain(in frame: CGRect, context: GraphicsContext) {
        var grain = Path()
        for index in 0..<900 {
            let x = Double((index * 1777 + index * index * 13) % 1471) / 1471 * frame.width
            let y = Double((index * 971 + index * index * 17) % 1987) / 1987 * frame.height
            grain.move(to:CGPoint(x:x,y:y))
            grain.addLine(to:CGPoint(x:x+Double(index % 3 + 1),y:y+0.65))
        }
        context.stroke(grain,with:.color(CaptainPalette.chalk.opacity(0.16)),lineWidth:0.65)
    }

    private func markings(at progress: Double, size: CGSize, context: GraphicsContext) {
        let inset = size.width * (0.08 + 0.025 * abs(progress - 1))
        let field = CGRect(x:inset,y:size.height * 0.105,width:size.width - 2*inset,height:size.height * 0.79)
        var pitch = Path(roundedRect:field,cornerRadius:4)
        pitch.move(to:CGPoint(x:field.minX,y:field.midY))
        pitch.addLine(to:CGPoint(x:field.maxX,y:field.midY))
        for top in [true,false] {
            pitch.addRect(CGRect(x:field.midX - field.width * 0.245,
                                 y:top ? field.minY : field.maxY - field.height * 0.15,
                                 width:field.width * 0.49,height:field.height * 0.15))
        }
        context.stroke(pitch,with:.color(CaptainPalette.chalk.opacity(0.33 - progress * 0.10)),
                       style:StrokeStyle(lineWidth:1,lineCap:.round,dash:[8,3]))
    }

    private func hero(at progress: Double, center: CGPoint, width: CGFloat) -> Path {
        let magnet: [CGPoint] = [
            .init(x:-0.33,y:-0.40), .init(x:-0.16,y:-0.38), .init(x:-0.16,y:-0.12), .init(x:-0.11,y:0.015),
            .init(x:0,y:0.065), .init(x:0.11,y:0.015), .init(x:0.16,y:-0.12), .init(x:0.16,y:-0.38),
            .init(x:0.32,y:-0.40), .init(x:0.34,y:-0.12), .init(x:0.29,y:0.12), .init(x:0.16,y:0.27),
            .init(x:0,y:0.32), .init(x:-0.16,y:0.28), .init(x:-0.29,y:0.12), .init(x:-0.34,y:-0.12)
        ]
        let radius = 0.30
        let points = magnet.indices.map { index in
            let theta = -.pi + Double(index) * .pi * 2 / Double(magnet.count)
            let ring = CGPoint(x: radius * cos(theta), y: radius * sin(theta))
            let panel = CGPoint(x: 0.50 * copysign(pow(abs(cos(theta)),0.34),cos(theta)),
                                y: 0.29 * copysign(pow(abs(sin(theta)),0.32),sin(theta)))
            let start = progress <= 1 ? magnet[index] : ring
            let end = progress <= 1 ? ring : panel
            let amount = progress <= 1 ? progress : progress - 1
            let point = between(start,end,amount)
            return CGPoint(x:center.x+point.x*width,y:center.y+point.y*width)
        }
        var result = Path()
        for index in points.indices {
            let corner = points[index]
            let previous = points[(index + points.count - 1) % points.count]
            let next = points[(index + 1) % points.count]
            let incoming = between(corner,previous,0.27)
            let outgoing = between(corner,next,0.27)
            if index == 0 { result.move(to:incoming) } else { result.addLine(to:incoming) }
            result.addQuadCurve(to:outgoing,control:corner)
        }
        result.closeSubpath()
        return result
    }

    private func magnetPoles(at progress: Double, center: CGPoint, width: CGFloat, context: GraphicsContext) {
        let opacity = max(0, 1 - progress * 1.6)
        guard opacity > 0 else { return }
        for side in [-1.0,1.0] {
            let x = center.x + side * width * 0.246
            let y = center.y - width * 0.365 + width * progress * 0.12
            let cap = CGRect(x:x-width * 0.064,y:y,width:width * 0.128,height:width * 0.085)
            context.fill(Path(roundedRect:cap,cornerRadius:4),with:.color(CaptainPalette.chalk.opacity(opacity)))
        }
    }

    private func magnets(at progress: Double, size: CGSize, context: GraphicsContext) {
        let gathered = [CGPoint(x:0.35,y:0.74),CGPoint(x:0.43,y:0.78),CGPoint(x:0.52,y:0.77),
                        CGPoint(x:0.61,y:0.74),CGPoint(x:0.68,y:0.70),CGPoint(x:0.56,y:0.86)]
        let squads = [CGPoint(x:0.26,y:0.30),CGPoint(x:0.49,y:0.22),CGPoint(x:0.72,y:0.30),
                      CGPoint(x:0.26,y:0.70),CGPoint(x:0.49,y:0.78),CGPoint(x:0.72,y:0.70)]
        let bezels = [CGPoint(x:0.12,y:0.23),CGPoint(x:0.25,y:0.15),CGPoint(x:0.39,y:0.15),
                      CGPoint(x:0.60,y:0.84),CGPoint(x:0.75,y:0.84),CGPoint(x:0.88,y:0.75)]
        let diameter = max(17,min(33,size.width * 0.082)) * (1 - max(0,progress-1) * 0.17)
        for index in squads.indices {
            let spot = progress <= 1 ? between(gathered[index],squads[index],progress) :
                between(squads[index],bezels[index],progress - 1)
            let rect = CGRect(x:spot.x*size.width-diameter/2,y:spot.y*size.height-diameter/2,width:diameter,height:diameter)
            let colour = CaptainPalette.kit(index < 3)
            context.fill(Path(ellipseIn:rect.offsetBy(dx:1,dy:3)),with:.color(.black.opacity(0.48)))
            context.fill(Path(ellipseIn:rect),with:.color(colour))
            context.stroke(Path(ellipseIn:rect.insetBy(dx:2.5,dy:2.5)),with:.color(CaptainPalette.charcoal.opacity(0.45)),lineWidth:1)
            let number = Text(["7","10","4","5","8","9"][index])
                .font(.system(size: diameter * 0.39,weight:.black,design:.monospaced))
                .foregroundStyle(CaptainPalette.charcoal)
            context.draw(context.resolve(number),at:CGPoint(x:rect.midX,y:rect.midY))
        }
    }

    private func score(at progress: Double, center: CGPoint, width: CGFloat, context: GraphicsContext) {
        let opacity = min(1,max(0,(progress - 0.20) * 1.4))
        for (text, offset, away) in [("2",-0.25,false),(":",0,false),("1",0.25,true)] {
            let digit = Text(text).font(.system(size:width * 0.21,weight:.black,design:.monospaced))
                .foregroundStyle(CaptainPalette.kit(away).opacity(opacity))
            context.draw(context.resolve(digit),at:CGPoint(x:center.x + width * offset,y:center.y + width * (1-progress) * 0.06))
        }
    }

    private func between(_ first: CGPoint, _ second: CGPoint, _ amount: Double) -> CGPoint {
        CGPoint(x:first.x+(second.x-first.x)*amount,y:first.y+(second.y-first.y)*amount)
    }
}
