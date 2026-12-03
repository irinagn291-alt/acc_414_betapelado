import SwiftUI

struct LeagueDirectory: View {
    @EnvironmentObject private var model: qN
    @State private var creating = false
    @State private var route: String?

    var body: some View {
        List {
            if model.leagues.isEmpty {
                ContentUnavailableView(kL("league_empty"), systemImage: "trophy",
                                       description: Text(kL("league_empty_detail")))
            }
            ForEach(model.leagues) { league in
                NavigationLink { LeagueOverview(id: league.id) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(league.name).font(.headline)
                        Text(kFormat("league_club_count", league.clubs.count))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("open-league-" + league.name)
            }
        }
        .navigationTitle(kL("leagues"))
        .navigationDestination(item: $route) { LeagueOverview(id: $0) }
        .toolbar {
            if model.isHost {
                ToolbarItem(placement: .primaryAction) {
                    Button { creating = true } label: { Label(kL("league_new"), systemImage: "plus") }
                        .accessibilityIdentifier("new-league")
                }
            }
        }
        .sheet(isPresented: $creating) {
            NavigationStack {
                LeagueEditor { leagueID in
                    creating = false
                    route = leagueID
                }
            }
            .tint(qYellow)
        }
    }
}

private struct LeagueEditor: View {
    @EnvironmentObject private var model: qN
    @Environment(\.dismiss) private var dismiss
    var onCreate: (String) -> Void

    @State private var name = ""
    @State private var templateID = "cup_friday-1"
    @State private var clubIDs: Set<String> = []
    @State private var clubNames = ""
    @State private var kickoff = Calendar.current.nextDate(
        after: .now, matching: DateComponents(hour:19, weekday:6), matchingPolicy:.nextTime
    ) ?? Date().addingTimeInterval(3600)
    @State private var venue = ""

    private var template: TournamentTemplate {
        TournamentTemplate.catalog.first { $0.id == templateID } ?? TournamentTemplate.catalog[0]
    }

    private var extraNames: [String] {
        clubNames.split(whereSeparator: \.isNewline).map {
            String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        }.filter { !$0.isEmpty }
    }

    private var duplicateNames: Bool {
        let names = model.organizerClubs.filter { clubIDs.contains($0.id) }.map(\.name) + extraNames
        let normalized = names.map { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) }
        return Set(normalized).count != names.count
    }

    var body: some View {
        Form {
            Section {
                TextField(kL("league_name"), text: $name).accessibilityIdentifier("league-name")
                NavigationLink {
                    TemplateCatalog(selection: $templateID)
                } label: {
                    LabeledContent(kL("league_template"), value: templateName(template))
                }
                DatePicker(kL("league_first_kickoff"), selection: $kickoff)
                TextField(kL("venue_name"), text: $venue)
            } footer: {
                Text(templateDetail(template))
            }
            Section {
                ForEach(model.organizerClubs) { club in
                    Toggle(club.name, isOn: Binding(get: { clubIDs.contains(club.id) }, set: {
                        if $0 { clubIDs.insert(club.id) } else { clubIDs.remove(club.id) }
                    }))
                }
                TextField(kL("league_enter_clubs"), text: $clubNames, axis: .vertical)
                    .lineLimit(4...10)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("league-club-names")
            } header: {
                Text(kL("your_teams"))
            } footer: {
                Text(kL(duplicateNames ? "league_unique_teams" : "league_team_hint"))
            }
            Button(kL("league_create_schedule")) {
                if let id = model.createLeague(name: String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60)),
                                               template: template, clubIDs: clubIDs, extraNames: extraNames,
                                               kickoff: kickoff, venue: String(venue.prefix(120))) {
                    onCreate(id)
                }
            }
            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !(2...16).contains(clubIDs.count + extraNames.count) || duplicateNames)
            .accessibilityIdentifier("create-schedule")
        }
        .navigationTitle(kL("league_new"))
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(kL("cancel")) { dismiss() } } }
    }
}

private struct TemplateCatalog: View {
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(1...3, id: \.self) { legs in
                Section(kFormat("league_legs", legs)) {
                    ForEach(TournamentTemplate.catalog.filter { $0.legs == legs }) { template in
                        Button {
                            selection = template.id
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(kL(template.profile)).foregroundStyle(.primary)
                                    Text(templateDetail(template)).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selection == template.id { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(kL("league_templates"))
    }
}

private func templateName(_ template: TournamentTemplate) -> String {
    kL(template.profile) + " · " + kFormat("league_legs", template.legs)
}

private func templateDetail(_ template: TournamentTemplate) -> String {
    let cadence = template.daysBetweenRounds == 0 ? kL("league_same_day")
        : kFormat("league_round_cadence", template.daysBetweenRounds)
    return "\(template.sideSize) × \(template.sideSize) · \(template.minutes) \(kL("minutes")) · \(cadence) · "
        + kFormat("league_win_points", template.winPoints)
}

struct LeagueOverview: View {
    @EnvironmentObject private var model: qN
    let id: String

    private var matches: [vM] {
        model.matches.filter { $0.fixture?.seasonID == id }
    }

    var body: some View {
        if let league = model.leagues.first(where: { $0.id == id }) {
            List {
                Section {
                    Text(templateName(league.template)).foregroundStyle(.secondary)
                    let completed = matches.filter { $0.phase == "final" }.count
                    LabeledContent(kL("league_completed"), value: "\(completed) / \(matches.count)")
                        .accessibilityIdentifier("league-completed")
                    NavigationLink(kL("participation_awards")) {
                        ParticipationReport(league: league, model: model)
                    }
                    Button {
                        export(league)
                    } label: {
                        Label(kL("league_export"), systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("export-standings")
                }
                Section {
                    ForEach(Array(league.standings(matches).enumerated()), id: \.element.id) { index, row in
                        standingRow(index + 1, row)
                    }
                } header: {
                    Text(kL("league_standings"))
                } footer: {
                    Text(kL("league_tiebreak"))
                }
                let rounds = Dictionary(grouping: matches, by: { $0.fixture?.round ?? 1 })
                ForEach(rounds.keys.sorted(), id: \.self) { round in
                    Section(kFormat("league_round", round)) {
                        ForEach(rounds[round, default: []]) { fixtureRow($0) }
                    }
                }
            }
            .navigationTitle(league.name)
        } else {
            ContentUnavailableView(kL("league_empty"), systemImage: "trophy")
        }
    }

    private func standingRow(_ rank: Int, _ row: LeagueStanding) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(String(rank)).foregroundStyle(qYellow).monospacedDigit()
            VStack(alignment: .leading, spacing: 4) {
                Text(row.club.name).font(.headline)
                Text(kFormat("league_record_line", row.played, row.wins, row.draws, row.losses,
                            row.scored, row.conceded))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(kFormat("league_points_line", row.points)).bold().monospacedDigit()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("standing-" + row.club.name)
    }

    private func fixtureRow(_ match: vM) -> some View {
        NavigationLink {
            qMatch(id: match.id)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.sideName(match, away: false) + " × " + model.sideName(match, away: true))
                    Text(match.date, format: .dateTime.day().month().hour().minute())
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(match.phase == "live" || match.phase == "final" ? "\(match.home) : \(match.away)" : kL(match.phase))
                    .monospacedDigit().foregroundStyle(qYellow)
            }
        }
        .accessibilityIdentifier("fixture-" + match.id)
        .accessibilityValue(kL(match.phase))
    }

    private func export(_ league: LeagueSeason) {
        do {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(betapeladoName + "-standings.csv")
            try Data(league.csv(matches).utf8).write(to: url, options: [.atomic, .completeFileProtection])
            model.share = PitchAttachment(url: url)
        } catch { model.error = kL("save_error") }
    }
}

extension ParticipationReport {
    @MainActor init(league: LeagueSeason, model: qN) {
        self.init(matches: model.matches.filter { $0.fixture?.seasonID == league.id },
                  roster: league.clubs.flatMap { model.values(vP.self, "player", team: $0.id) })
    }
}

struct ParticipationReport: View {
    @EnvironmentObject private var model: qN
    let matches: [vM]
    let roster: [vP]
    #if DEBUG && targetEnvironment(simulator)
    private var showScreenshotMedal = false

    @MainActor init(screenshotLeague league: LeagueSeason, model: qN) {
        self.init(league: league, model: model)
        showScreenshotMedal = ScreenshotScreen.requested == .attendanceAwards
    }

    init(matches: [vM], roster: [vP]) {
        self.matches = matches
        self.roster = roster
    }
    #endif

    private var finals: [vM] { matches.filter { $0.phase == "final" } }

    @ViewBuilder var body: some View {
        let pairs = PairChemistry.report(finals)
        #if DEBUG && targetEnvironment(simulator)
        if showScreenshotMedal, let medal = pairs.first(where: \.achievement) {
            ScrollViewReader { proxy in
                report(pairs: pairs)
                    .task {
                        await Task.yield()
                        proxy.scrollTo(medal.id, anchor: .bottom)
                    }
            }
        } else {
            report(pairs: pairs)
        }
        #else
        report(pairs: pairs)
        #endif
    }

    private func report(pairs: [PairChemistry]) -> some View {
        List {
            if finals.isEmpty {
                ContentUnavailableView(kL("season_empty"), systemImage: "figure.soccer",
                                       description: Text(kL("finish_to_see")))
            } else {
                Section(kL("participation")) {
                    ForEach(roster.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { player in
                        playerRow(player)
                    }
                    if roster.isEmpty { Text(kL("add_players_hint")).foregroundStyle(.secondary) }
                }
                Section {
                    ForEach(finals.filter { $0.rotation != nil && !$0.attendance.isEmpty }) { match in
                        if let rotation = match.rotation {
                            challengeRow(match, rotation: rotation)
                        }
                    }
                    if !finals.contains(where: { $0.rotation != nil && !$0.attendance.isEmpty }) {
                        Text(kL("participation_untracked")).foregroundStyle(.secondary)
                    }
                } header: {
                    Text(kL("half_challenge"))
                } footer: {
                    Text(kL("half_challenge_detail"))
                }
                Section {
                    if pairs.isEmpty { Text(kL("pairs_empty")).foregroundStyle(.secondary) }
                    ForEach(pairs) { pair in
                        VStack(alignment: .leading, spacing: 5) {
                            Label(name(pair.id.first) + " & " + name(pair.id.second),
                                  systemImage: pair.achievement ? "medal.fill" : "person.2")
                                .foregroundStyle(pair.achievement ? qYellow : .primary)
                            Text(kFormat("pair_metrics", pair.games, Int(pair.seconds / 60), pair.combinations))
                                .font(.caption).foregroundStyle(.secondary)
                            if pair.achievement {
                                Text(kL("pair_achievement")).font(.caption.bold()).foregroundStyle(qYellow)
                            }
                        }
                    }
                } header: {
                    Text(kL("pair_chemistry"))
                } footer: {
                    Text(kL("pair_achievement_detail"))
                }
            }
        }
        .navigationTitle(kL("participation_awards"))
    }

    private func challengeRow(_ match: vM, rotation: MatchRotation) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(match.date, format: .dateTime.day().month().year()).font(.caption)
            ForEach(match.fixture != nil || rotation.split ? [false,true] : [false], id: \.self) { away in
                let participants = rotation.players.filter { $0.away == away && match.attendance.contains($0.id) }.map(\.id)
                if !participants.isEmpty {
                    let completed = rotation.completedHalfChallenge(at: match.elapsed, matchMinutes: match.minutes, participants: participants)
                    HStack(alignment: .firstTextBaseline) {
                        Text(model.sideName(match, away: away)).font(.subheadline.bold())
                        Spacer()
                        Label(kFormat("challenge_progress", completed, participants.count),
                              systemImage: completed == participants.count ? "checkmark.seal.fill" : "flag")
                            .font(.subheadline)
                            .foregroundStyle(completed == participants.count ? qYellow : .secondary)
                    }
                }
            }
        }
    }

    private func playerRow(_ player: vP) -> some View {
        let attended = finals.filter { $0.attendance.contains(player.id) }
        let minutes = attended.compactMap { $0.rotation?.seconds(for: player.id, at: $0.elapsed) }.reduce(0, +)
        let tracked = attended.filter { $0.rotation != nil }.count
        let goals = finals.flatMap(\.events).filter { $0.scorer == player.id }.count
        let assists = finals.flatMap(\.events).filter { $0.assist == player.id }.count
        return VStack(alignment: .leading, spacing: 5) {
            Text(player.name).font(.headline)
            Text(kFormat("appearance_metrics", attended.count, goals, assists))
                .font(.caption).foregroundStyle(.secondary)
            Text(tracked == 0 ? kL("participation_untracked") : kFormat("minute_metrics", Int(minutes / 60), tracked))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func name(_ id: String) -> String { roster.first { $0.id == id }?.name ?? kL("unassigned") }
}
