import Foundation
import ActivityKit

let betapeladoName = "Betapelado"
let kG = "group.com.peladamanager.app"
let kC = "iCloud.com.peladamanager.app"
func kL(_ k:String)->String { NSLocalizedString(k, comment: "") }

var kLocale: Locale {
 let supported = Set(Bundle.main.localizations.compactMap { Locale(identifier: $0).language.languageCode?.identifier })
 let matches = Locale.preferredLanguages.contains { preference in
  Locale(identifier: preference).language.languageCode.map { supported.contains($0.identifier) } ?? false
 }
 return matches ? .autoupdatingCurrent : Locale(identifier: "en_US")
}

func kFormat(_ key: String, _ arguments: CVarArg...) -> String {
 String(format: kL(key), locale: kLocale, arguments: arguments)
}

func regionalMatchDate(_ date: Date) -> String {
 date.formatted(.dateTime.year().month(.abbreviated).day().hour().minute().locale(kLocale))
}

func regionalDistance(_ meters: Double) -> String {
 let formatter = MeasurementFormatter()
 formatter.locale = kLocale
 formatter.unitStyle = .short
 formatter.numberFormatter.maximumFractionDigits = 1
 return formatter.string(from: Measurement(value: meters / 1_000, unit: UnitLength.kilometers))
}

func regionalHours(_ hours: Int) -> String {
 let formatter = DateComponentsFormatter()
 formatter.allowedUnits = [.hour]
 formatter.unitsStyle = .abbreviated
 var calendar = Calendar.autoupdatingCurrent
 calendar.locale = kLocale
 formatter.calendar = calendar
 return formatter.string(from: DateComponents(hour:hours)) ?? String(hours)
}
func kID()->String { UUID().uuidString.lowercased() }

struct vP: Codable, Identifiable, Equatable {
 var id=kID(); var name:String; var number:Int=10; var role:String="mid"; var person:String=""; var active=true
}
struct vG: Codable, Identifiable, Equatable {
 var id=kID(); var minute:Int; var scorer:String=""; var assist:String=""; var away=false
}
struct vM: Codable, Identifiable, Equatable {
 var id=kID(); var rival:String; var date:Date; var venue:String; var minutes:Int=60; var capacity:Int=10
 var phase:String="planned"; var events:[vG]=[]; var started:Date?; var elapsed:Double=0; var running=false
 var attendance:[String]=[]; var notes:String=""
 var fixture: LeagueFixture?
 var rotation: MatchRotation?
 var attendanceOverrides: [String: Bool]?
 var home:Int { events.filter{ !$0.away }.count }; var away:Int { events.filter(\.away).count }
 func clock(_ now:Date=Date())->Double { max(0, elapsed + (running ? now.timeIntervalSince(started ?? now) : 0)) }
}
struct vR: Codable, Identifiable, Equatable {
 static let answers = ["going", "maybe", "declined"]
 var id:String; var match:String; var player:String; var answer:String="maybe"; var starter=true
}
struct vH: Codable, Identifiable, Equatable {
 var id=kID(); var author:String; var name:String; var text:String; var status:String="pending"; var date=Date()
}
struct vF: Codable, Identifiable, Equatable {
 var id=kID(); var message:String; var author:String; var reason:String; var resolved=false
}
struct vT: Codable, Identifiable, Equatable {
 var id=kID(); var name:String; var organizer:String; var bans:[String]=[]
}
struct vE: Codable, Identifiable, Equatable {
 var id:String; var team:String; var kind:String; var data:Data; var stamp=Date(); var deleted=false; var author:String
 init<T:Encodable>(_ value:T, id:String, team:String, kind:String, author:String, deleted:Bool=false) {
  self.id=id; self.team=team; self.kind=kind; self.data=(try? JSONEncoder().encode(value)) ?? Data(); self.author=author; self.deleted=deleted
 }
 func get<T:Decodable>(_ t:T.Type)->T? { try? JSONDecoder().decode(t,from:data) }
}
struct vZ: Codable, Identifiable, Equatable {
 var id:String; var owner:String="__defaultOwner__"; var shared=false; var enabled=false;var uploaded=false
}
extension vZ {
 init(from d:Decoder)throws {let c=try d.container(keyedBy:CodingKeys.self);id=try c.decode(String.self,forKey:.id);owner=try c.decode(String.self,forKey:.owner);shared=try c.decode(Bool.self,forKey:.shared);enabled=try c.decode(Bool.self,forKey:.enabled);uploaded=try c.decodeIfPresent(Bool.self,forKey:.uploaded) ?? false}
}
struct vV: Codable, Identifiable, Equatable {
 var id=kID(); var name:String; var address:String; var city:String; var lat:Double?; var lon:Double?; var source:String=""
}
struct vA: Codable {
 var entries:[vE]=[]; var zones:[vZ]=[]; var dirty:[String]=[]; var selected:String=""; var identity="local-"+kID()
 var cloudIdentity=""; var profile=""; var appleSubject=""; var blocked:[String]=[]; var hidden:[String]=[]
 var venues:[vV]=[]; var notifications=false; var notified:[String]=[]; var calendar:[String]=[]; var cloudUser=""
}
struct vS: Identifiable {
 var id:String; var name:String; var games:Int; var goals:Int; var assists:Int; var wins:Int
}
enum kQ {
 static func merge(_ a:[vE],_ b:[vE])->[vE] {
  var d=Dictionary(a.map{($0.id,$0)},uniquingKeysWith:{$0.stamp >= $1.stamp ? $0:$1})
  for v in b { if d[v.id] == nil || v.stamp > d[v.id]!.stamp || (v.stamp == d[v.id]!.stamp && v.deleted) { d[v.id]=v } }
  return d.values.sorted{$0.id<$1.id}
 }
 static func ranks(_ p:[vP],_ m:[vM])->[vS] {
  let f=m.filter{$0.phase=="final"}
  let events=f.flatMap { match in match.events.filter { !$0.away || match.rotation?.split == true || match.fixture != nil } }
  return p.map { a in
   let g=f.filter{$0.attendance.contains(a.id)}
   let wins=g.filter { match in
    let away = match.rotation?.players.first(where: { $0.id == a.id })?.away ?? false
    return away ? match.away > match.home : match.home > match.away
   }.count
   return vS(id:a.id,name:a.name,games:g.count,goals:events.filter{$0.scorer==a.id}.count,assists:events.filter{$0.assist==a.id}.count,wins:wins)
  }.sorted { $0.goals == $1.goals ? ($0.assists == $1.assists ? $0.name.localizedStandardCompare($1.name) == .orderedAscending : $0.assists>$1.assists) : $0.goals>$1.goals }
 }
 static func streak(_ matches:[vM],now:Date=Date())->Int {
  var c=Calendar(identifier:.iso8601); c.timeZone = .current
  let days=Set(matches.filter{$0.phase=="final"}.compactMap{c.dateInterval(of:.weekOfYear,for:$0.date)?.start})
  guard var d=c.dateInterval(of:.weekOfYear,for:now)?.start else{return 0}
  if !days.contains(d) { d=c.date(byAdding:.weekOfYear,value:-1,to:d)! }
  var n=0
  while days.contains(d) { n+=1; d=c.date(byAdding:.weekOfYear,value:-1,to:d)! }
  return n
 }
 static func safe(_ s:String)->Bool {
  let t=s.trimmingCharacters(in:.whitespacesAndNewlines)
  return !t.isEmpty && t.count<=500 && !t.contains("://") && !t.lowercased().contains("www.") && !t.contains("@") && !t.contains("<")
 }
 static func validGoal(_ g:vG)->Bool { g.scorer.isEmpty || g.assist.isEmpty || g.scorer != g.assist }
}
struct vW:Codable {
 var team:String=betapeladoName; var lastHome:Int=0; var lastAway:Int=0; var lastRival:String=""; var lastDate:Date?
 var nextDate:Date?; var nextRival:String=""; var venue:String=""; var going:Int=0; var capacity:Int=0
 var games:Int=0; var wins:Int=0; var draws:Int=0; var losses:Int=0; var streak:Int=0; var leaders:[String]=[]; var updated=Date()
 static func read()->vW { guard let d=UserDefaults(suiteName:kG)?.data(forKey:"pitch-cache"), let v=try? JSONDecoder().decode(vW.self,from:d) else{return vW()}; return v }
}
struct vCount:ActivityAttributes {
 public struct ContentState:Codable,Hashable { var date:Date; var rival:String; var venue:String }
 var team:String
 var match:String?=nil
}
