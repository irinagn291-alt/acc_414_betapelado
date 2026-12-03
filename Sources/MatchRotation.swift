import Foundation

struct Formation: Identifiable {
    let lines: [Int]
    var id: String { lines.map(String.init).joined(separator: "-") }
    var size: Int { lines.reduce(1, +) }
    var roles: [String] {
        ["gk"] + zip(["def", "mid", "fwd"], lines).flatMap { Array(repeating: $0.0, count: $0.1) }
    }
    static let catalog = [
        [1,0,2], [1,1,1], [2,0,1],
        [1,0,3], [1,1,2], [1,2,1], [2,0,2], [2,1,1], [3,0,1],
        [1,1,3], [1,2,2], [1,3,1], [2,0,3], [2,1,2], [2,2,1], [3,1,1], [4,0,1],
        [1,2,3], [1,3,2], [1,4,1], [2,1,3], [2,2,2], [2,3,1], [3,1,2], [3,2,1], [4,1,1],
        [1,3,3], [1,4,2], [2,1,4], [2,2,3], [2,3,2], [2,4,1], [3,1,3], [3,2,2], [3,3,1], [4,2,1]
    ].map { Self(lines: $0) }
}

struct RotationPlayer: Codable, Equatable, Identifiable {
    let id: String
    let role: String
    var away: Bool
    var starter: Bool
}

struct PlayingStint: Codable, Equatable {
    let player: String
    let away: Bool
    let start: Double
    var end: Double?

    func seconds(at time: Double) -> Double { max(0, (end ?? time) - start) }
}

struct Substitution: Identifiable {
    let outgoing: String
    let incoming: String
    let away: Bool
    var id: String { incoming }
}

struct MatchRotation: Codable, Equatable {
    var formationID: String?
    var split = false
    var interval = 10
    var players: [RotationPlayer] = []
    var stints: [PlayingStint] = []
    var priority: [String] = []
    var nextDue: Double?
    var closedOnField: [String]?
    var alertsEnabled: Bool?

    static func plan(players: [vP], starters: Set<String>, fixedAway: Set<String>?,
                     priorSeconds: [String: Double], formation: Formation) -> Self {
        let roles = ["gk", "def", "mid", "fwd"]
        let ordered = players.sorted {
            let first = priorSeconds[$0.id, default: 0]
            let second = priorSeconds[$1.id, default: 0]
            return first == second ? $0.id < $1.id : first < second
        }
        var result = Self(formationID: formation.id, split: fixedAway == nil)
        var used: Set<String> = []
        let slots = formation.roles.flatMap { role in [false, true].map { (role, $0) } }
        var assigned: [Int: RotationPlayer] = [:]
        for exact in [true, false] {
            for (index, slot) in slots.enumerated() where assigned[index] == nil {
                let (role, away) = slot
                let available = ordered.filter { player in
                    !used.contains(player.id) && (fixedAway.map { $0.contains(player.id) == away } ?? true)
                        && (!exact || player.role == role)
                }
                guard let candidate = available.first(where: { starters.contains($0.id) }) ?? available.first else { continue }
                used.insert(candidate.id)
                assigned[index] = RotationPlayer(id: candidate.id, role: candidate.role, away: away, starter: true)
            }
        }
        result.players = slots.indices.compactMap { assigned[$0] }
        for player in ordered.filter({ !used.contains($0.id) }).sorted(by: {
            (roles.firstIndex(of: $0.role) ?? 4) < (roles.firstIndex(of: $1.role) ?? 4)
        }) {
            let homeCount = result.players.filter { !$0.away }.count
            let awayCount = result.players.count - homeCount
            let sameRoleHome = result.players.filter { !$0.away && $0.role == player.role }.count
            let sameRoleAway = result.players.filter { $0.away && $0.role == player.role }.count
            let away = fixedAway?.contains(player.id) ?? (homeCount == awayCount ? sameRoleHome > sameRoleAway : awayCount < homeCount)
            result.players.append(RotationPlayer(id: player.id, role: player.role, away: away, starter: false))
        }
        return result
    }

    var active: Set<String> { Set(stints.filter { $0.end == nil }.map(\.player)) }

    func seconds(for player: String, at time: Double) -> Double {
        stints.filter { $0.player == player }.reduce(0) { $0 + $1.seconds(at: time) }
    }

    mutating func begin(at time: Double) {
        stints = players.filter(\.starter).map { PlayingStint(player: $0.id, away: $0.away, start: time) }
        schedule(at: time)
    }

    mutating func close(at time: Double) {
        closedOnField = Array(active).sorted()
        for index in stints.indices where stints[index].end == nil { stints[index].end = time }
        nextDue = nil
    }

    mutating func resumeAfterFinal(at time: Double) {
        let wasOn = Set(closedOnField ?? [])
        stints += players.filter { wasOn.contains($0.id) }.map { PlayingStint(player: $0.id, away: $0.away, start: time) }
        closedOnField = nil
        schedule(at: time)
    }

    func queue(at time: Double) -> [Substitution] {
        let onField = active
        let timeByPlayer = stints.reduce(into: [String: Double]()) { times, stint in
            times[stint.player, default: 0] += stint.seconds(at: time)
        }
        return [false, true].flatMap { away -> [Substitution] in
            let bench = players.filter { $0.away == away && !onField.contains($0.id) }.sorted {
                let first = priority.firstIndex(of: $0.id) ?? .max
                let second = priority.firstIndex(of: $1.id) ?? .max
                if first != second { return first < second }
                return (timeByPlayer[$0.id, default: 0], $0.id) < (timeByPlayer[$1.id, default: 0], $1.id)
            }
            var on = players.filter { $0.away == away && onField.contains($0.id) }.sorted {
                let first = timeByPlayer[$0.id, default: 0]
                let second = timeByPlayer[$1.id, default: 0]
                return first == second ? $0.id < $1.id : first > second
            }
            var result: [Substitution] = []
            for player in bench {
                guard !on.isEmpty else { break }
                let index = on.firstIndex { $0.role == player.role }
                    ?? on.firstIndex { $0.role != "gk" }
                    ?? 0
                let outgoing = on.remove(at: index)
                result.append(Substitution(outgoing: outgoing.id, incoming: player.id, away: away))
            }
            return result
        }
    }

    mutating func substitute(out: String, in incoming: String, at time: Double) -> Bool {
        guard !active.contains(incoming), let incomingPlayer = players.first(where: { $0.id == incoming }),
              let stint = stints.firstIndex(where: { $0.player == out && $0.end == nil && $0.away == incomingPlayer.away }) else { return false }
        let wasDue = nextDue.map { $0 <= time } ?? false
        stints[stint].end = time
        stints.append(PlayingStint(player: incoming, away: incomingPlayer.away, start: time))
        priority.removeAll { $0 == incoming }
        if wasDue || nextDue == nil { schedule(at: time) }
        return true
    }

    mutating func schedule(at time: Double) {
        nextDue = queue(at: time).isEmpty ? nil : time + Double(interval * 60)
    }

    func completedHalfChallenge(at time: Double, matchMinutes: Int, participants: [String]) -> Int {
        participants.filter { seconds(for: $0, at: time) >= Double(matchMinutes * 30) }.count
    }

}

struct PairChemistry: Identifiable {
    struct Key: Hashable {
        let first: String
        let second: String
        init(_ first: String, _ second: String) {
            self.first = min(first, second)
            self.second = max(first, second)
        }
    }

    let id: Key
    var games = 0
    var seconds: Double = 0
    var combinations = 0
    var achievement: Bool { games >= 2 && combinations >= 2 }

    static func report(_ matches: [vM]) -> [Self] {
        var pairs: [Key: Self] = [:]
        for match in matches where match.phase == "final" {
            var together: [Key: Double] = [:]
            let stints = match.rotation?.stints ?? []
            for (index, first) in stints.enumerated() {
                for second in stints.dropFirst(index + 1) where first.away == second.away && first.player != second.player {
                    let end = min(first.end ?? match.elapsed, second.end ?? match.elapsed)
                    let overlap = end - max(first.start, second.start)
                    if overlap > 0 { together[Key(first.player, second.player), default: 0] += overlap }
                }
            }
            for (key, duration) in together {
                pairs[key, default: Self(id: key)].games += 1
                pairs[key]?.seconds += duration
            }
            for goal in match.events where !goal.scorer.isEmpty && !goal.assist.isEmpty && goal.scorer != goal.assist {
                let key = Key(goal.scorer, goal.assist)
                pairs[key, default: Self(id: key)].combinations += 1
            }
        }
        return pairs.values.sorted {
            if $0.achievement != $1.achievement { return $0.achievement }
            if $0.combinations != $1.combinations { return $0.combinations > $1.combinations }
            if $0.seconds != $1.seconds { return $0.seconds > $1.seconds }
            return ($0.id.first, $0.id.second) < ($1.id.first, $1.id.second)
        }
    }
}
