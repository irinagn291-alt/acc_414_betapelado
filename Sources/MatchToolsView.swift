import SwiftUI

struct LineupEditor: View {
    @EnvironmentObject private var model: qN
    @Environment(\.dismiss) private var dismiss
    let matchID: String
    @State private var size = 6
    @State private var formationID = "2-1-2"
    @State private var plan = MatchRotation()
    @State private var drag: MagnetDrag?

    private struct MagnetDrag {
        let player: RotationPlayer
        let location: CGPoint
    }

    private var formations: [Formation] { Formation.catalog.filter { $0.size == size } }
    private var formation: Formation? { formations.first { $0.id == formationID } }

    var body: some View {
        VStack(spacing:0) {
            ScrollView {
                if let match = model.match(matchID) {
                    VStack(alignment: .leading, spacing: 15) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(kL("captain_tactics")).font(.system(.largeTitle, design: .serif).weight(.black))
                                .accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 4)
                            Text("\(size) × \(size)").font(.system(.headline, design: .monospaced))
                                .foregroundStyle(CaptainPalette.brass)
                        }
                        Text(kL("captain_drag_hint")).font(.subheadline).foregroundStyle(CaptainPalette.muted)
                        controls(match)
                        if let formation { pitch(match, formation: formation) }
                        teamStrip(match, away: false)
                        teamStrip(match, away: true)
                        Divider().overlay(CaptainPalette.brass.opacity(0.28))
                        Stepper("\(kL("sub_interval")) · \(plan.interval) \(kL("minutes"))", value: $plan.interval, in: 1...45)
                            .font(.subheadline)
                        Text(kL("balance_detail")).font(.caption).foregroundStyle(CaptainPalette.muted)
                    }
                    .padding(18).frame(maxWidth: 850).frame(maxWidth: .infinity)
                    .foregroundStyle(CaptainPalette.chalk)
                }
            }
            Button {
                model.saveLineup(matchID, rotation: plan)
                dismiss()
            } label: {
                Label(kL("save_lineup"), systemImage: "checkmark").frame(maxWidth: 650)
            }
            .buttonStyle(CaptainButtonStyle(filled: true))
            .disabled(plan.players.isEmpty)
            .accessibilityIdentifier("save-lineup")
            .padding(.horizontal, 18).padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(CaptainPalette.charcoal)
        }
        .background(CaptainPalette.charcoal)
        .toolbar(.hidden, for:.tabBar)
        .navigationTitle(kL("balance_lineup"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .onChange(of: size) { _, _ in
            guard let match = model.match(matchID), let first = formations.first, formation?.id != plan.formationID else { return }
            if formation == nil { formationID = formations.first { $0.lines[1] > 0 }?.id ?? first.id }
            rebalance(match)
        }
        .onChange(of: formationID) { _, id in
            if plan.formationID != id, let match = model.match(matchID) { rebalance(match) }
        }
    }

    private func controls(_ match: vM) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { controlItems(match) }
            VStack(alignment: .leading, spacing: 8) { controlItems(match) }
        }
    }

    private func controlItems(_ match: vM) -> some View {
        Group {
            Picker(kL("side_size"), selection: $size) {
                ForEach(4...8, id: \.self) { Text("\($0) × \($0)").tag($0) }
            }
            .labelsHidden().pickerStyle(.menu)
            Picker(kL("formation"), selection: $formationID) {
                ForEach(formations) { Text($0.id).tag($0.id) }
            }
            .labelsHidden().pickerStyle(.menu)
            Spacer(minLength: 4)
            Button { rebalance(match) } label: { Label(kL("balance_again"), systemImage: "arrow.trianglehead.clockwise") }
                .buttonStyle(CaptainButtonStyle())
        }
        .tint(CaptainPalette.brass)
    }

    private func pitch(_ match: vM, formation: Formation) -> some View {
        let roster = model.matchPlayers(match)
        return GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack(alignment: .topLeading) {
                ChalkPitch()
                ForEach([true, false], id: \.self) { away in
                    let rows = starterRows(away: away, formation: formation)
                    ForEach(rows.indices, id: \.self) { row in
                        ForEach(Array(rows[row].enumerated()), id: \.element.id) { index, player in
                            let x = 0.074 + 0.686 * Double(index + 1) / Double(rows[row].count + 1)
                            let y = [0.112, 0.223, 0.332, 0.439][row]
                            if let person = roster.first(where: { $0.id == player.id }) {
                                magnet(player, person: person, roster: roster, compact: w < 440, size: proxy.size, formation: formation)
                                    .frame(width: min(94, w * 0.145))
                                    .position(x: w * x, y: h * (away ? y : 1 - y))
                            }
                        }
                    }
                    reserveLane(away: away, roster: roster, size: proxy.size, formation: formation)
                }
                if let drag, let person = roster.first(where: { $0.id == drag.player.id }) {
                    PlayerMagnet(player: person, away: drag.player.away)
                        .position(drag.location)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .coordinateSpace(name: "captain-pitch")
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(2)
            .background(CaptainPalette.brass.opacity(0.52), in: RoundedRectangle(cornerRadius: 12))
        }
        .aspectRatio(0.88, contentMode: .fit)
        .frame(maxWidth: 550).frame(maxWidth: .infinity)
    }

    private func reserveLane(away: Bool, roster: [vP], size: CGSize, formation: Formation) -> some View {
        let bench = plan.players.filter { $0.away == away && !$0.starter }
        return VStack(spacing: 0) {
            Text(kL("bench")).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.58)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(CaptainPalette.kit(away)).padding(.top, 6)
            if bench.count > 3 {
                ScrollView {
                    reserveMagnets(bench, roster:roster, size:size, formation:formation)
                }
                .scrollIndicators(.hidden)
            } else {
                reserveMagnets(bench, roster:roster, size:size, formation:formation)
                Spacer(minLength:0)
            }
        }
        .frame(width: size.width * 0.135, height: size.height * 0.417)
        .position(x: size.width * 0.90, y: size.height * (away ? 0.278 : 0.722))
    }

    private func reserveMagnets(_ bench: [RotationPlayer], roster: [vP], size: CGSize, formation: Formation) -> some View {
        VStack(spacing:4) {
            ForEach(bench) { player in
                if let person = roster.first(where: { $0.id == player.id }) {
                    Button { _ = putOnField(player) } label: {
                        PlayerMagnet(player:person, away:player.away, reserve:true, compact:true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(person.name + " · " + kL("bench"))
                    .accessibilityIdentifier("lineup-player-" + player.id)
                    .opacity(drag?.player.id == player.id ? 0.27 : 1)
                    .highPriorityGesture(magnetDrag(player, size:size, formation:formation))
                }
            }
        }
        .frame(maxWidth:.infinity)
    }

    private func starterRows(away: Bool, formation: Formation) -> [[RotationPlayer]] {
        var roster = plan.players.filter { $0.away == away && $0.starter }
        var rows: [[RotationPlayer]] = [[], [], [], []]
        for (index, role) in ["gk", "def", "mid", "fwd"].enumerated() {
            let places = ([1] + formation.lines)[index]
            for _ in 0..<places {
                if let player = roster.firstIndex(where: { $0.role == role }) { rows[index].append(roster.remove(at: player)) }
            }
        }
        for index in rows.indices {
            while rows[index].count < ([1] + formation.lines)[index], !roster.isEmpty {
                rows[index].append(roster.removeFirst())
            }
        }
        return rows
    }

    private func magnet(_ player: RotationPlayer, person: vP, roster: [vP], compact: Bool, size: CGSize, formation: Formation) -> some View {
        Menu {
            Button(kL(player.starter ? "move_bench" : "captain_put_on")) {
                if player.starter, let index = plan.players.firstIndex(where: { $0.id == player.id }) { plan.players[index].starter = false }
                else { _ = putOnField(player) }
            }
            ForEach(plan.players.filter { other in
                other.id != player.id && (other.away != player.away ? plan.split : other.starter != player.starter)
            }) { other in
                Button(kFormat("swap_with", roster.first { $0.id == other.id }?.name ?? "")) { swap(player, other) }
            }
        } label: {
            PlayerMagnet(player: person, away: player.away, reserve: !player.starter, compact: compact)
        }
        .accessibilityLabel(person.name + " · " + kL(player.starter ? "starter" : "bench"))
        .accessibilityIdentifier("lineup-player-" + player.id)
        .opacity(drag?.player.id == player.id ? 0.27 : 1)
        .highPriorityGesture(magnetDrag(player, size:size, formation:formation))
    }

    private func magnetDrag(_ player: RotationPlayer, size: CGSize, formation: Formation) -> some Gesture {
        DragGesture(minimumDistance:6, coordinateSpace:.named("captain-pitch"))
            .onChanged { gesture in
                guard abs(gesture.translation.width) > 4 || drag != nil else { return }
                drag = MagnetDrag(player:player,location:gesture.location)
            }
            .onEnded { gesture in
                guard drag?.player.id == player.id else { return }
                drag = nil
                finishDrag(player, at:gesture.location, size:size, formation:formation)
            }
    }

    private func finishDrag(_ player: RotationPlayer, at location: CGPoint, size: CGSize, formation: Formation) {
        let x = location.x / size.width
        let y = location.y / size.height
        guard (0.055...0.955).contains(x), (0.065...0.94).contains(y), (y < 0.5) == player.away else { return }
        if player.starter, x > 0.825, let index = plan.players.firstIndex(where: { $0.id == player.id }) {
            withAnimation(.easeInOut(duration: 0.22)) { plan.players[index].starter = false }
        } else if !player.starter, x < 0.79 {
            let rows = starterRows(away:player.away,formation:formation)
            for (row, group) in rows.enumerated() {
                let baseY = [0.112,0.223,0.332,0.439][row]
                for (index, outgoing) in group.enumerated() {
                    let centerX = 0.074 + 0.686 * Double(index + 1) / Double(group.count + 1)
                    let centerY = player.away ? baseY : 1 - baseY
                    if abs(x - centerX) < 0.068 && abs(y - centerY) < 0.047 {
                        swap(player,outgoing)
                        return
                    }
                }
            }
            _ = putOnField(player)
        }
    }

    private func teamStrip(_ match: vM, away: Bool) -> some View {
        let roster = model.matchPlayers(match)
        let side = plan.players.filter { $0.away == away }
        let starters = side.filter(\.starter).count
        let target = side.isEmpty ? 0 : match.minutes * starters / side.count
        let name = match.fixture == nil ? (away ? (match.rival.isEmpty ? kL("yellow_side") : match.rival) : kL("green_side")) : model.sideName(match, away: away)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Circle().fill(CaptainPalette.kit(away)).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(name).font(.headline)
                Spacer()
                Text("\(starters)/\(size)").monospacedDigit().foregroundStyle(CaptainPalette.kit(away))
            }
            if side.isEmpty { Text(kL("no_confirmed_players")).font(.caption).foregroundStyle(CaptainPalette.muted) }
            else { Text(kFormat("target_minutes", target)).font(.caption).foregroundStyle(CaptainPalette.muted) }
            ForEach(side.filter { !$0.starter }) { player in
                if let person = roster.first(where: { $0.id == player.id }) {
                    HStack {
                        Text(person.name).font(.subheadline.bold())
                        Spacer()
                        Button(kL("captain_put_on")) { _ = putOnField(player) }
                            .buttonStyle(CaptainButtonStyle(colour: CaptainPalette.kit(away)))
                            .accessibilityLabel(kL("captain_put_on") + " · " + person.name)
                            .accessibilityIdentifier("put-on-field-" + player.id)
                    }
                }
            }
        }
        .padding(.vertical, 9)
        .overlay(alignment: .top) { Rectangle().fill(CaptainPalette.kit(away).opacity(0.31)).frame(height: 1) }
    }

    private func putOnField(_ player: RotationPlayer) -> Bool {
        guard let index = plan.players.firstIndex(where: { $0.id == player.id && !$0.starter }) else { return false }
        let team = plan.players.filter { $0.away == player.away && $0.starter }
        if team.count < size {
            withAnimation(.easeInOut(duration: 0.22)) { plan.players[index].starter = true }
        } else if let outgoing = team.first(where: { $0.role == player.role }) ?? team.first(where: { $0.role != "gk" }) ?? team.first {
            swap(player, outgoing)
        }
        return true
    }

    private func load() {
        guard let match = model.match(matchID) else { return }
        if let saved = match.rotation, let shape = Formation.catalog.first(where: { $0.id == saved.formationID }),
           Set(saved.players.map(\.id)) == Set(model.confirmed(match).map(\.id)) {
            size = shape.size
            formationID = shape.id
            plan = saved
        } else {
            if let fixture = match.fixture, let template = model.leagues.first(where: { $0.id == fixture.seasonID })?.template,
               let shape = Formation.catalog.first(where: { $0.size == template.sideSize && $0.lines[1] > 0 }) {
                size = shape.size
                formationID = shape.id
            } else if model.confirmed(match).count < 12 {
                size = 4
                formationID = "1-1-1"
            }
            rebalance(match)
        }
    }

    private func rebalance(_ match: vM) {
        guard let formation else { return }
        let interval = plan.formationID == nil ? match.rotation?.interval ?? plan.interval : plan.interval
        plan = model.balancedRotation(match, formation: formation)
        plan.interval = interval
    }

    private func swap(_ first: RotationPlayer, _ second: RotationPlayer) {
        guard let left = plan.players.firstIndex(where: { $0.id == first.id }),
              let right = plan.players.firstIndex(where: { $0.id == second.id }) else { return }
        withAnimation(.easeInOut(duration: 0.24)) {
            plan.players[left].away = second.away
            plan.players[left].starter = second.starter
            plan.players[right].away = first.away
            plan.players[right].starter = first.starter
        }
    }
}

struct SubstitutionQueueView: View {
    @EnvironmentObject private var model: qN
    let match: vM
    let rotation: MatchRotation

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(kL("sub_queue")).font(.system(.title3, design: .serif).weight(.black))
                Spacer()
                Image(systemName: "arrow.left.arrow.right").foregroundStyle(CaptainPalette.brass)
                    .accessibilityHidden(true)
            }
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let elapsed = match.clock(context.date)
                let queue = rotation.queue(at: elapsed)
                if let due = rotation.nextDue, due < Double(match.minutes * 60) {
                    let wait = max(0, Int(ceil(due - elapsed)))
                    Label(wait == 0 ? kL("sub_due") : kFormat("sub_countdown", clockLabel(wait)),
                          systemImage: wait == 0 ? "bell.fill" : "timer")
                        .foregroundStyle(wait == 0 ? qYellow : .secondary)
                        .accessibilityIdentifier("sub-reminder")
                }
                if queue.isEmpty { Text(kL("sub_no_bench")).foregroundStyle(.secondary) }
                ForEach(queue) { swap in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(model.sideName(match, away: swap.away)).font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Text(name(swap.outgoing) + " → " + name(swap.incoming))
                            Spacer()
                            if model.isHost { actions(swap) }
                        }
                    }
                    .padding(.vertical, 4)
                }
                if model.isHost, !queue.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack { reminderActions }
                        VStack(alignment: .leading) { reminderActions }
                    }
                    .font(.subheadline)
                }
            }
        }
        .padding(13).frame(maxWidth: .infinity, alignment: .leading)
        .background(CaptainPalette.casework)
        .overlay(alignment: .leading) { Rectangle().fill(CaptainPalette.brass.opacity(0.55)).frame(width: 3) }
    }

    private func actions(_ swap: Substitution) -> some View {
        Menu {
            Button(kL("sub_apply")) { model.substitute(match.id, outgoing: swap.outgoing, incoming: swap.incoming) }
            Button(kL("sub_move_first")) { model.prioritizeSub(match.id, player: swap.incoming) }
            Menu(kL("sub_choose_out")) {
                ForEach(rotation.players.filter { $0.away == swap.away && rotation.active.contains($0.id) }) { player in
                    Button(name(player.id)) { model.substitute(match.id, outgoing: player.id, incoming: swap.incoming) }
                }
            }
        } label: {
            Image(systemName: "arrow.left.arrow.right.circle.fill").font(.title2).frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(kFormat("sub_for", name(swap.incoming)))
        .accessibilityIdentifier("substitute-" + swap.incoming)
    }

    private var reminderActions: some View {
        Group {
            Button(kL("sub_delay")) { model.delaySub(match.id) }
            Button(kL(rotation.alertsEnabled == true ? "sub_alerts_off" : "sub_alerts")) { Task { await model.toggleSubReminders(match.id) } }
        }
    }

    private func name(_ id: String) -> String {
        model.matchPlayers(match).first { $0.id == id }?.name ?? kL("unassigned")
    }
}

func clockLabel(_ seconds: Int) -> String {
    String(format: "%02d:%02d", seconds / 60, seconds % 60)
}

struct PublicScoreboard: View {
    @EnvironmentObject private var model: qN
    @Environment(\.dismiss) private var dismiss
    let matchID: String
    @State private var previousIdleTimerSetting = false

    var body: some View {
        if let match = model.match(matchID) {
            ScrollView {
                VStack(spacing: 30) {
                    HStack {
                        Text(betapeladoName)
                            .font(.system(.title2, design: .serif).weight(.black))
                        Spacer()
                        Button(kL("done")) { dismiss() }.buttonStyle(CaptainButtonStyle())
                    }
                    StadiumScoreboard(match: match, homeName: model.sideName(match, away: false),
                                      awayName: model.sideName(match, away: true),
                                      heading: kL(match.phase), expanded: true)
                }
                .frame(maxWidth: 780)
                .padding(24).frame(maxWidth: .infinity)
            }
            .foregroundStyle(CaptainPalette.chalk)
            .background(CaptainPalette.charcoal)
            .onAppear {
                previousIdleTimerSetting = UIApplication.shared.isIdleTimerDisabled
                UIApplication.shared.isIdleTimerDisabled = true
            }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = previousIdleTimerSetting }
        }
    }
}
