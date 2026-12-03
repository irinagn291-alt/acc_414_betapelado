import Foundation
import UserNotifications

extension qN {
    var leagues: [LeagueSeason] {
        list(LeagueSeason.self, "league").sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var organizerClubs: [vT] { teams.filter { own.contains($0.organizer) } }

    func createLeague(name: String, template: TournamentTemplate, clubIDs: Set<String>,
                      extraNames: [String], kickoff: Date, venue: String) -> String? {
        guard isHost else { return nil }
        let existing = organizerClubs.filter { clubIDs.contains($0.id) }.map { LeagueClub(id: $0.id, name: $0.name) }
        let new = extraNames.map { LeagueClub(id: kID(), name: $0) }
        let clubs = existing + new
        guard (2...16).contains(clubs.count),
              Set(clubs.map { $0.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) }).count == clubs.count else {
            error = kL("league_unique_teams")
            return nil
        }
        let league = LeagueSeason(id: kID(), name: name, templateID: template.id, clubs: clubs)
        let fixtures = league.schedule(firstKickoff: kickoff, venue: venue)
        // One persisted write keeps the season, its new clubs and all fixtures together.
        let author = me
        let clubEntries = new.map { club in
            vE(vT(id: club.id, name: club.name, organizer: author), id: club.id, team: club.id, kind: "team", author: author)
        }
        let fixtureEntries = fixtures.map { vE($0, id: $0.id, team: a.selected, kind: "match", author: author) }
        let entries = clubEntries + fixtureEntries + [vE(league, id: league.id, team: a.selected, kind: "league", author: author)]
        a.zones += new.map { vZ(id: $0.id) }
        a.entries += entries
        a.dirty += entries.map(\.id)
        save()
        return league.id
    }

    func matchPlayers(_ match: vM) -> [vP] {
        guard let fixture = match.fixture else { return players }
        let roster = [fixture.home.id, fixture.away.id].flatMap { values(vP.self, "player", team: $0) }
        return roster.sorted { ($0.number, $0.name, $0.id) < ($1.number, $1.name, $1.id) }
    }

    func sideName(_ match: vM, away: Bool) -> String {
        if let fixture = match.fixture { return away ? fixture.away.name : fixture.home.name }
        if match.rotation?.split == true {
            return away ? (match.rival.isEmpty ? kL("yellow_side") : match.rival) : kL("green_side")
        }
        return away ? (match.rival.isEmpty ? kL("opponent") : match.rival) : team?.name ?? betapeladoName
    }

    func confirmed(_ match: vM) -> [vP] {
        let going = Set(replies.filter { $0.match == match.id && $0.answer == "going" }.map(\.player))
        return matchPlayers(match).filter { $0.active && going.contains($0.id) }
    }

    func balancedRotation(_ match: vM, formation: Formation) -> MatchRotation {
        let roster = confirmed(match)
        let starters = Set(roster.filter { response(match, $0).starter }.map(\.id))
        let fixedAway = match.fixture.map { Set(values(vP.self, "player", team: $0.away.id).map(\.id)) }
        var previous: [String: Double] = [:]
        for game in matches where game.phase == "final" && game.id != match.id
            && (match.fixture == nil ? game.fixture == nil : game.fixture?.seasonID == match.fixture?.seasonID) {
            for stint in game.rotation?.stints ?? [] {
                previous[stint.player, default: 0] += stint.seconds(at: game.elapsed)
            }
        }
        var rotation = MatchRotation.plan(players: roster, starters: starters, fixedAway: fixedAway,
                                          priorSeconds: previous, formation: formation)
        rotation.interval = match.rotation?.interval ?? 10
        return rotation
    }

    func initialRotation(_ match: vM) -> MatchRotation {
        if let fixture = match.fixture, let rules = leagues.first(where: { $0.id == fixture.seasonID })?.template,
           let formation = Formation.catalog.first(where: { $0.size == rules.sideSize && $0.lines[1] > 0 }) {
            return balancedRotation(match, formation: formation)
        }
        return MatchRotation(players: confirmed(match).map {
            RotationPlayer(id: $0.id, role: $0.role, away: false, starter: response(match, $0).starter)
        })
    }

    func saveLineup(_ id: String, rotation: MatchRotation) {
        guard isHost, var match = match(id), match.phase == "planned",
              Set(rotation.players.map(\.id)) == Set(confirmed(match).map(\.id)) else { return }
        match.rotation = rotation
        put(match, id, "match")
    }

    func substitute(_ matchID: String, outgoing: String, incoming: String) {
        guard isHost, var match = match(matchID), match.phase == "live", var rotation = match.rotation,
              rotation.substitute(out: outgoing, in: incoming, at: match.clock()) else { return }
        match.rotation = rotation
        put(match, match.id, "match")
    }

    func prioritizeSub(_ matchID: String, player: String) {
        guard isHost, var match = match(matchID), match.phase == "live", var rotation = match.rotation,
              rotation.queue(at: match.clock()).contains(where: { $0.incoming == player }) else { return }
        rotation.priority.removeAll { $0 == player }
        rotation.priority.insert(player, at: 0)
        match.rotation = rotation
        put(match, match.id, "match")
    }

    func delaySub(_ matchID: String) {
        guard isHost, var match = match(matchID), match.phase == "live", var rotation = match.rotation else { return }
        rotation.schedule(at: match.clock())
        match.rotation = rotation
        put(match, match.id, "match")
    }

    func toggleSubReminders(_ id: String) async {
        #if DEBUG && targetEnvironment(simulator)
        if ScreenshotScreen.requested != nil { return }
        #endif
        guard isHost, let match = match(id), match.phase == "live", let rotation = match.rotation else { return }
        let enable = rotation.alertsEnabled != true
        if enable {
            do {
                guard try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) else {
                    error = kL("notifications_denied")
                    return
                }
            } catch {
                self.error = kL("notifications_denied")
                return
            }
        }
        guard isHost, var latest = self.match(id), latest.phase == "live" else { return }
        latest.rotation?.alertsEnabled = enable
        put(latest, id, "match")
    }

    func refreshSubReminder(_ id: String) {
        #if DEBUG && targetEnvironment(simulator)
        if ScreenshotScreen.requested != nil { return }
        #endif
        let previous = subReminderJobs[id]
        subReminderJobs[id] = Task { [weak self] in
            await previous?.value
            await self?.updateSubReminder(id)
        }
    }

    private func updateSubReminder(_ id: String) async {
        let center = UNUserNotificationCenter.current()
        let identifier = "betapelado-sub-" + id
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
        guard let entry = a.entries.first(where: { $0.id == id && !$0.deleted }),
              let match = entry.get(vM.self), match.phase == "live", match.running,
              let organizer = values(vT.self, "team", team: entry.team).first?.organizer, own.contains(organizer),
              match.rotation?.alertsEnabled == true, let due = match.rotation?.nextDue else { return }
        let remaining = due - match.clock()
        guard remaining > 0, due < Double(match.minutes * 60) else { return }
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = kL("sub_due")
        content.body = kL("sub_open_queue")
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, remaining), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    func correctAttendance(_ id: String, player: vP, attended: Bool) {
        guard isHost, var match = match(id), match.phase == "final",
              matchPlayers(match).contains(where: { $0.id == player.id }) else { return }
        if attended {
            guard !match.attendance.contains(player.id) else { return }
            match.attendance.append(player.id)
            if let rotation = match.rotation, !rotation.players.contains(where: { $0.id == player.id }) {
                let away = match.fixture.map { values(vP.self, "player", team: $0.away.id).contains { $0.id == player.id } }
                    ?? (rotation.split && rotation.players.filter(\.away).count < rotation.players.filter { !$0.away }.count)
                match.rotation?.players.append(RotationPlayer(id: player.id, role: player.role, away: away, starter: false))
            }
        } else {
            guard (match.rotation?.seconds(for: player.id, at: match.elapsed) ?? 0) == 0 else { return }
            match.attendance.removeAll { $0 == player.id }
            match.rotation?.closedOnField?.removeAll { $0 == player.id }
        }
        var overrides = match.attendanceOverrides ?? [:]
        overrides[player.id] = attended
        match.attendanceOverrides = overrides
        match.attendance.sort()
        put(match, id, "match")
    }

    func goalPlayers(_ match: vM, away: Bool) -> [vP] {
        let roster = matchPlayers(match)
        if let rotation = match.rotation, rotation.split || match.fixture != nil {
            let ids = Set(rotation.players.filter { $0.away == away }.map(\.id))
            return roster.filter { ids.contains($0.id) }
        }
        if let fixture = match.fixture { return values(vP.self, "player", team: away ? fixture.away.id : fixture.home.id) }
        return away ? [] : roster
    }

    @discardableResult
    func saveGoal(_ id: String, eventID: String?, scorer: String, assist: String, away: Bool, minute: Int) -> Bool {
        guard isHost, var match = match(id),
              match.phase == "live" || (match.phase == "final" && eventID != nil),
              (0...240).contains(minute) else { return false }
        let valid = Set(goalPlayers(match, away: away).map(\.id))
        let goal = vG(id: eventID ?? kID(), minute: minute, scorer: valid.contains(scorer) ? scorer : "",
                      assist: valid.contains(assist) ? assist : "", away: away)
        guard kQ.validGoal(goal) else { error = kL("same_assist"); return false }
        if let eventID {
            guard let index = match.events.firstIndex(where: { $0.id == eventID }) else { return false }
            match.events[index] = goal
        } else { match.events.append(goal) }
        put(match, id, "match")
        return true
    }

    func removeGoal(_ id: String, eventID: String) {
        guard isHost, var match = match(id), match.phase == "live" || match.phase == "final" else { return }
        match.events.removeAll { $0.id == eventID }
        put(match, id, "match")
    }
}

#if DEBUG && targetEnvironment(simulator)
extension qN {
    func seedScreenshot(_ screen: ScreenshotScreen) {
        switch screen {
        case .leagueStandings, .attendanceAwards:
            leagueFixture()
        case .teamRoom:
            fixture()
            if post("Meet by the main gate at Parque do Piqueri."), let firstPost = messages.first {
                moderate(firstPost, true)
            }
            post("Bring a light shirt and a dark shirt.")
        default:
            captainFixture()
        }

        if screen == .liveMatch, let match = next,
           let shape = Formation.catalog.first(where: { $0.id == "1-1-1" }) {
            saveLineup(match.id, rotation: balancedRotation(match, formation: shape))
            setPhase(match.id, "live")
            goal(match.id, "", "", false, 1)
            goal(match.id, "", "", true, 2)
            goal(match.id, "", "", false, 3)
            if var live = self.match(match.id), let started = live.started {
                live.started = started.addingTimeInterval(-210)
                put(live, live.id, "match")
            }
        }
    }
}
#endif

#if DEBUG
extension qN {
    func rotationFixture() {
        createTeam("Friday Players")
        let roles = ["gk","gk","def","def","mid","mid","fwd","fwd","fwd","fwd"]
        for (index, role) in roles.enumerated() { addPlayer("Player \(index + 1)", index + 1, role) }
        addMatch("", Date().addingTimeInterval(3600), "Local Field", 20, 12, "")
        if let game = next {
            for player in players { rsvp(game, player, "going") }
        }
    }

    func brandFixture() {
        createTeam("Vila Verde")
        addPlayer("Nina", 8, "mid")
        addPlayer("Caio", 9, "fwd")
        addMatch("Ponte FC", Date().addingTimeInterval(3600), "Quadra da Vila", 40, 2, "")
        if let match = next, let player = players.first(where: { $0.name == "Caio" }) {
            rsvp(match, player, "going")
        }
    }

    func captainFixture() {
        createTeam("Vila Verde")
        let team = [("Rafa",1,"gk"),("Bia",2,"def"),("Nina",8,"mid"),("Caio",9,"fwd"),
                    ("Ivo",13,"fwd"),("Lia",12,"gk"),("Davi",4,"def"),("Leo",6,"mid"),
                    ("Mari",10,"fwd"),("Tom",17,"fwd")]
        for (name, number, role) in team { addPlayer(name, number, role) }
        let friday = Calendar.current.nextDate(after:.now, matching:DateComponents(hour:19,weekday:6), matchingPolicy:.nextTime)
            ?? Date().addingTimeInterval(12_600)
        addMatch("Vila Laranja", friday, "Quadra da Vila", 40, 12, "")
        if let match = next {
            for player in players { rsvp(match, player, "going") }
        }
        let previous = friday.addingTimeInterval(-8 * 86_400)
        addMatch("Ponte FC", previous, "Quadra da Vila", 40, 12, "")
        guard let match = matches.first(where: { $0.rival == "Ponte FC" }) else { return }
        let players = players
        for player in players.prefix(6) { rsvp(match, player, "going") }
        setPhase(match.id, "live")
        guard var live = self.match(match.id) else { return }
        live.started = Date().addingTimeInterval(-2_400)
        put(live, live.id, "match")
        func playerID(_ name: String) -> String { players.first { $0.name == name }?.id ?? "" }
        goal(match.id, playerID("Nina"), playerID("Bia"), false, 6)
        goal(match.id, "", "", true, 12)
        goal(match.id, playerID("Caio"), playerID("Nina"), false, 21)
        goal(match.id, playerID("Davi"), playerID("Nina"), false, 28)
        goal(match.id, "", "", true, 34)
        setPhase(match.id, "final")
    }

    func leagueFixture() {
        createTeam("Friday Organizers")
        let organizerID = a.selected
        guard let template = TournamentTemplate.catalog.first(where: { $0.id == "cup_friday-1" }),
              let id = createLeague(name: "Friday Six", template: template, clubIDs: [],
                                    extraNames: ["Alba", "Beco", "Costa", "Duna", "Estrela", "Fonte"],
                                    kickoff: Date().addingTimeInterval(-30 * 86400), venue: "Local Field"),
              let alba = leagues.first(where: { $0.id == id })?.clubs.first else { return }
        select(alba.id)
        addPlayer("Alex", 10, "fwd")
        addPlayer("Rafa", 8, "mid")
        let squad = players
        select(organizerID)
        let games = matches.filter { $0.fixture?.seasonID == id }
        let albaGames = games.filter { $0.fixture?.home.id == alba.id || $0.fixture?.away.id == alba.id }
        let assistedIDs = Set(albaGames.prefix(2).map(\.id))
        for game in games {
            if game.id == games.last?.id { continue }
            if assistedIDs.contains(game.id) {
                for player in squad { rsvp(game, player, "going") }
            }
            setPhase(game.id, "live")
            guard var live = match(game.id) else { continue }
            live.started = Date().addingTimeInterval(-1_860)
            put(live, live.id, "match")
            if assistedIDs.contains(game.id) {
                goal(game.id, squad.first(where: { $0.name == "Alex" })?.id ?? "",
                     squad.first(where: { $0.name == "Rafa" })?.id ?? "", game.fixture?.away.id == alba.id, 12)
            }
            setPhase(game.id, "final")
        }
    }
}
#endif
