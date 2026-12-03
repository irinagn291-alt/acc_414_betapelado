import SwiftUI

enum CaptainPalette {
    static let charcoal = Color(red: 0.095, green: 0.11, blue: 0.09)
    static let casework = Color(red: 0.145, green: 0.158, blue: 0.116)
    static let grass = Color(red: 0.185, green: 0.31, blue: 0.22)
    static let chalk = Color(red: 0.98, green: 0.925, blue: 0.80)
    static let muted = Color(red: 0.78, green: 0.75, blue: 0.63)
    static let brass = Color(red: 0.96, green: 0.75, blue: 0.43)
    static let paper = Color(red: 0.96, green: 0.89, blue: 0.74)
    static let mint = Color(red: 0.71, green: 0.83, blue: 0.64)
    static let clay = Color(red: 0.95, green: 0.62, blue: 0.45)

    static func kit(_ away: Bool) -> Color { away ? clay : mint }
}

struct ChalkPitch: View {
    var hasSideline = true

    var body: some View {
        Canvas { context, canvas in
            let field = CGRect(x: canvas.width * 0.047, y: canvas.height * 0.059,
                               width: canvas.width * (hasSideline ? 0.742 : 0.906), height: canvas.height * 0.882)
            context.fill(Path(CGRect(origin: .zero, size: canvas)), with: .color(CaptainPalette.grass))
            for stripe in 0..<8 where stripe.isMultiple(of: 2) {
                let box = CGRect(x: field.minX, y: field.minY + CGFloat(stripe) * field.height / 8,
                                 width: field.width, height: field.height / 8)
                context.fill(Path(box), with: .color(.white.opacity(0.026)))
            }
            var noise = Path()
            for index in 0..<1200 {
                let x = CGFloat((index * 1291 + index * index * 13) % 4027) / 4027 * canvas.width
                let y = CGFloat((index * 817 + index * index * 7) % 3191) / 3191 * canvas.height
                noise.move(to: CGPoint(x: x, y: y))
                noise.addLine(to: CGPoint(x: x + CGFloat(index % 3 + 1), y: y + 0.7))
            }
            context.stroke(noise, with: .color(CaptainPalette.chalk.opacity(0.13)), lineWidth: 0.65)
            if hasSideline {
                let bench = CGRect(x: canvas.width * 0.827, y: field.minY, width: canvas.width * 0.146, height: field.height)
                context.fill(Path(roundedRect: bench, cornerRadius: 8), with: .color(CaptainPalette.charcoal.opacity(0.55)))
                var divide = Path()
                divide.move(to: CGPoint(x: bench.minX + 4, y: bench.midY))
                divide.addLine(to: CGPoint(x: bench.maxX - 4, y: bench.midY))
                context.stroke(divide, with: .color(CaptainPalette.chalk.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [3, 5]))
            }
            var lines = Path(field)
            lines.move(to: CGPoint(x: field.minX, y: field.midY))
            lines.addLine(to: CGPoint(x: field.maxX, y: field.midY))
            let circle = field.width * 0.25
            lines.addEllipse(in: CGRect(x: field.midX - circle / 2, y: field.midY - circle / 2, width: circle, height: circle))
            lines.addEllipse(in: CGRect(x: field.midX - 1.5, y: field.midY - 1.5, width: 3, height: 3))
            for top in [true, false] {
                for (width, depth) in [(0.51, 0.15), (0.25, 0.065)] {
                    lines.addRect(CGRect(x: field.midX - field.width * width / 2,
                                         y: top ? field.minY : field.maxY - field.height * depth,
                                         width: field.width * width, height: field.height * depth))
                }
                lines.addRect(CGRect(x: field.midX - field.width * 0.116,
                                     y: top ? field.minY - 7 : field.maxY,
                                     width: field.width * 0.232, height: 7))
            }
            context.stroke(lines.offsetBy(dx: 0.55, dy: -0.5), with: .color(CaptainPalette.chalk.opacity(0.25)), lineWidth: 2)
            context.stroke(lines, with: .color(CaptainPalette.chalk.opacity(0.67)), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

struct PlayerMagnet: View {
    let player: vP
    let away: Bool
    var reserve = false
    var compact = false

    var body: some View {
        let diameter: CGFloat = compact ? 27 : 34
        VStack(spacing: 3) {
            Circle()
                .fill(CaptainPalette.kit(away).gradient)
                .overlay {
                    Circle().inset(by: 3).strokeBorder(CaptainPalette.charcoal.opacity(0.35), lineWidth: 1)
                }
                .overlay {
                    Text(String(player.number))
                        .font(.system(size: compact ? 12 : 14, weight: .black, design: .monospaced))
                        .foregroundStyle(CaptainPalette.charcoal)
                }
                .frame(width: diameter, height: diameter)
                .shadow(color: .black.opacity(0.65), radius: 2, x: 1, y: 3)
            Text(player.name)
                .font(.system(size: compact ? 9 : 11, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.72)
                .padding(.horizontal, 3).padding(.vertical, 1)
                .foregroundStyle(CaptainPalette.chalk)
                .background(CaptainPalette.charcoal.opacity(0.84), in: RoundedRectangle(cornerRadius: 3))
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityRepresentation {
            Label(player.name, systemImage: reserve ? "arrow.right.to.line" : "circle.fill")
        }
    }
}

struct CaptainButtonStyle: ButtonStyle {
    var filled = false
    var colour = CaptainPalette.brass

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(minHeight: 44)
            .foregroundStyle(filled ? CaptainPalette.charcoal : colour)
            .background(filled ? colour : CaptainPalette.casework, in: RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(colour.opacity(filled ? 0.14 : 0.45)) }
            .opacity(configuration.isPressed ? 0.76 : 1)
    }
}

struct StadiumScoreboard: View {
    let match: vM
    let homeName: String
    let awayName: String
    let heading: String
    var expanded = false

    var body: some View {
        VStack(spacing: expanded ? 26 : 13) {
            HStack(spacing: 8) {
                Circle().fill(match.phase == "live" && match.running ? CaptainPalette.clay : CaptainPalette.mint)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(heading)
                    .font(.system(.caption, design: .monospaced).weight(.bold))
                    .textCase(.uppercase).tracking(2.2)
                Spacer(minLength: 4)
                if match.phase != "planned" {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(clockLabel(Int(match.clock(context.date))))
                            .font(.system(expanded ? .title2 : .headline, design: .monospaced).weight(.bold))
                            .monospacedDigit().foregroundStyle(CaptainPalette.brass)
                            .accessibilityIdentifier(expanded ? "public-clock" : "match-clock")
                    }
                }
            }
            .foregroundStyle(CaptainPalette.chalk)
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) { Rectangle().fill(CaptainPalette.chalk.opacity(0.22)).frame(height: 1) }

            HStack(alignment: .top, spacing: 12) {
                side(homeName, count: match.home, away: false)
                VStack(spacing: 9) {
                    ForEach(0..<2, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 1).fill(CaptainPalette.brass.opacity(0.72)).frame(width: 6, height: 6)
                    }
                }
                .padding(.top, expanded ? 32 : 18)
                .accessibilityHidden(true)
                side(awayName, count: match.away, away: true)
            }
        }
        .padding(expanded ? 28 : 15)
        .background {
            Canvas { context, size in
                let outer = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 11)
                context.fill(outer, with: .color(Color(red: 0.062, green: 0.072, blue: 0.056)))
                var texture = Path()
                for x in stride(from: 6.0, to: size.width - 4, by: 5.0) {
                    for y in stride(from: 6.0, to: size.height - 4, by: 5.0) {
                        texture.addEllipse(in: CGRect(x: x, y: y, width: 0.8, height: 0.8))
                    }
                }
                context.fill(texture, with: .color(CaptainPalette.chalk.opacity(0.095)))
                context.stroke(outer, with: .color(CaptainPalette.brass.opacity(0.45)), lineWidth: 1.4)
                for x in [7.0, size.width - 10] {
                    for y in [7.0, size.height - 10] {
                        context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 3, height: 3)), with: .color(CaptainPalette.brass.opacity(0.65)))
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func side(_ name: String, count: Int, away: Bool) -> some View {
        VStack(spacing: 8) {
            Text(name)
                .font(.system(.caption, design: .monospaced).weight(.bold))
                .textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.65)
                .foregroundStyle(CaptainPalette.kit(away))
                .padding(.horizontal, 5)
            LEDNumber(number: count, colour: CaptainPalette.kit(away), height: expanded ? 104 : 51)
                .accessibilityRepresentation {
                    Text(String(count))
                        .accessibilityIdentifier(expanded ? (away ? "public-away-score" : "public-home-score") : (away ? "away-score" : "home-score"))
                }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct LEDNumber: View {
    let number: Int
    let colour: Color
    let height: CGFloat

    private static let digits: [Set<Int>] = [
        [0, 1, 2, 4, 5, 6], [2, 5], [0, 2, 3, 4, 6], [0, 2, 3, 5, 6], [1, 2, 3, 5],
        [0, 1, 3, 5, 6], [0, 1, 3, 4, 5, 6], [0, 2, 5], [0, 1, 2, 3, 4, 5, 6], [0, 1, 2, 3, 5, 6]
    ]

    var body: some View {
        let digits = String(number).compactMap(\.wholeNumberValue)
        Canvas { context, size in
            let w = min(size.width / CGFloat(max(1, digits.count)), size.height * 0.58)
            let scale = min(w / 32, size.height / 58)
            let origin = (size.width - w * CGFloat(digits.count)) / 2
            let bar = scale * 4
            for (offset, digit) in digits.enumerated() {
                let x = origin + w * CGFloat(offset) + (w - 28 * scale) / 2
                let y = (size.height - scale * 56) / 2
                let segments = [
                    CGRect(x:x+5*scale,y:y,width:18*scale,height:bar),
                    CGRect(x:x,y:y+5*scale,width:bar,height:21*scale),
                    CGRect(x:x+24*scale,y:y+5*scale,width:bar,height:21*scale),
                    CGRect(x:x+5*scale,y:y+26*scale,width:18*scale,height:bar),
                    CGRect(x:x,y:y+30*scale,width:bar,height:21*scale),
                    CGRect(x:x+24*scale,y:y+30*scale,width:bar,height:21*scale),
                    CGRect(x:x+5*scale,y:y+52*scale,width:18*scale,height:bar)
                ]
                for (index, rect) in segments.enumerated() {
                    let lit = Self.digits[digit].contains(index)
                    context.fill(segment(rect), with: .color(colour.opacity(lit ? 1 : 0.13)))
                }
            }
        }
        .frame(height: height)
    }

    private func segment(_ rect: CGRect) -> Path {
        let inset = min(rect.width, rect.height) * 0.46
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + inset))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - inset))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + inset, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - inset))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + inset))
        path.closeSubpath()
        return path
    }
}
