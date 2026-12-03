import Foundation

struct LeagueClub: Codable, Equatable, Identifiable {
    let id: String
    let name: String
}

struct LeagueFixture: Codable, Equatable {
    let seasonID: String
    let round: Int
    let home: LeagueClub
    let away: LeagueClub
}

struct LeagueSeason: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let templateID: String
    let clubs: [LeagueClub]

    var template: TournamentTemplate {
        TournamentTemplate.catalog.first { $0.id == templateID } ?? TournamentTemplate.catalog[0]
    }

    func schedule(firstKickoff: Date, venue: String, calendar: Calendar = .current) -> [vM] {
        guard clubs.count >= 2 else { return [] }
        var wheel = clubs.map(Optional.some)
        if wheel.count % 2 == 1 { wheel.append(nil) }
        var pairings: [[(LeagueClub, LeagueClub)]] = []
        for round in 0..<(wheel.count - 1) {
            var games: [(LeagueClub, LeagueClub)] = []
            for slot in 0..<(wheel.count / 2) {
                guard let front = wheel[slot], let back = wheel[wheel.count - slot - 1] else { continue }
                let reverse = slot == 0 ? round % 2 == 1 : slot % 2 == 1
                games.append(reverse ? (back, front) : (front, back))
            }
            pairings.append(games)
            wheel.insert(wheel.removeLast(), at: 1)
        }
        let rules = template
        return (0..<rules.legs).flatMap { leg in
            pairings.enumerated().flatMap { offset, games in
                let round = leg * pairings.count + offset
                let slotSeconds = Double((rules.minutes + 10) * 60)
                let date = rules.daysBetweenRounds == 0
                    ? firstKickoff.addingTimeInterval(Double(round * games.count) * slotSeconds)
                    : calendar.date(byAdding: .day, value: round * rules.daysBetweenRounds, to: firstKickoff) ?? firstKickoff
                return games.enumerated().map { slot, pairing in
                    let (first, second) = pairing
                    let (home, away) = leg.isMultiple(of: 2) ? (first, second) : (second, first)
                    let date = date.addingTimeInterval(Double(slot) * slotSeconds)
                    return vM(rival: away.name, date: date, venue: venue, minutes: rules.minutes, capacity: 40,
                              fixture: LeagueFixture(seasonID: id, round: round + 1, home: home, away: away))
                }
            }
        }
    }

    func standings(_ matches: [vM]) -> [LeagueStanding] {
        var table = Dictionary(clubs.map { ($0.id, LeagueStanding(club: $0)) }, uniquingKeysWith: { first, _ in first })
        for match in matches where match.phase == "final" {
            guard let fixture = match.fixture, fixture.seasonID == id, fixture.home.id != fixture.away.id else { continue }
            table[fixture.home.id]?.record(scored: match.home, conceded: match.away, winPoints: template.winPoints)
            table[fixture.away.id]?.record(scored: match.away, conceded: match.home, winPoints: template.winPoints)
        }
        return table.values.sorted {
            if $0.points != $1.points { return $0.points > $1.points }
            if $0.difference != $1.difference { return $0.difference > $1.difference }
            if $0.scored != $1.scored { return $0.scored > $1.scored }
            let order = $0.club.name.localizedStandardCompare($1.club.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }

    func csv(_ matches: [vM]) -> String {
        let header = ["position", "team", "matches", "wins", "draws", "losses",
                      "goals_for", "goals_against", "goal_difference", "league_points"]
            .map { kL($0) }
        let rows = standings(matches).enumerated().map { index, row in
            [String(index + 1), spreadsheetName(row.club.name), String(row.played), String(row.wins),
             String(row.draws), String(row.losses), String(row.scored), String(row.conceded),
             String(row.difference), String(row.points)]
        }
        return "\u{FEFF}" + ([header] + rows).map { row in
            row.map { value in "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\"" }
                .joined(separator: ",")
        }.joined(separator: "\r\n") + "\r\n"
    }
    private func spreadsheetName(_ name: String) -> String {
        guard let first = name.trimmingCharacters(in: .whitespacesAndNewlines).first,
              "=+-@".contains(first) else { return name }
        return "'" + name
    }

}

struct LeagueStanding: Identifiable {
    let club: LeagueClub
    var id: String { club.id }
    var wins = 0
    var draws = 0
    var losses = 0
    var scored = 0
    var conceded = 0
    var points = 0
    var played: Int { wins + draws + losses }
    var difference: Int { scored - conceded }

    mutating func record(scored: Int, conceded: Int, winPoints: Int) {
        self.scored += scored
        self.conceded += conceded
        if scored > conceded { wins += 1; points += winPoints }
        else if scored == conceded { draws += 1; points += 1 }
        else { losses += 1 }
    }
}

struct TournamentTemplate: Identifiable {
    let profile: String
    let legs: Int
    let daysBetweenRounds: Int
    let minutes: Int
    let sideSize: Int
    let winPoints: Int
    var id: String { "\(profile)-\(legs)" }

    private struct Profile {
        let key: String
        let days: Int
        let minutes: Int
        let players: Int
        var points = 3
    }

    static let catalog: [Self] = {
        let profiles = [
            Profile(key: "cup_festival", days: 0, minutes: 20, players: 4),
            Profile(key: "cup_weekend", days: 1, minutes: 30, players: 5),
            Profile(key: "cup_midweek", days: 3, minutes: 40, players: 6),
            Profile(key: "cup_friday", days: 7, minutes: 60, players: 6),
            Profile(key: "cup_saturday", days: 7, minutes: 70, players: 7),
            Profile(key: "cup_sunday", days: 7, minutes: 80, players: 8),
            Profile(key: "cup_fortnight", days: 14, minutes: 60, players: 7),
            Profile(key: "cup_classic", days: 7, minutes: 50, players: 5, points: 2)
        ]
        return profiles.flatMap { profile in
            (1...3).map { Self(profile: profile.key, legs: $0, daysBetweenRounds: profile.days,
                               minutes: profile.minutes, sideSize: profile.players, winPoints: profile.points) }
        }
    }()
}
