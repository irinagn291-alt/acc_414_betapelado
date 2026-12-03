import SwiftUI
import WidgetKit
import UserNotifications
import CoreLocation
import EventKit
import ActivityKit
import UIKit

@MainActor final class qN:ObservableObject {
 @Published var a=vA(); @Published var error=""; @Published var syncKey="local_mode"; @Published var busy=false
 @Published var cloudReady=false; @Published var share:PitchAttachment?; @Published var showShare=false
 @Published var nearby:CLLocation?; @Published var locationKey="location_hint"
 var subReminderJobs: [String: Task<Void, Never>] = [:]
 var delayed:Task<Void,Never>?;var noticeJob:Task<Void,Never>?;var noticeEpoch=0; lazy var bridge=qC(self); var geo:qLoc?; let cal=EKEventStore()
 let folder:URL; let file:URL
 init() {
  #if DEBUG && targetEnvironment(simulator)
  if let screenshot = ScreenshotScreen.requested {
   folder = FileManager.default.temporaryDirectory.appendingPathComponent("BetapeladoScreenshotDemo", isDirectory: true)
   file = folder.appendingPathComponent("teambook.json")
   try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
   seedScreenshot(screenshot)
   return
  }
  #endif
  folder=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("LumePitch",isDirectory:true)
  file=folder.appendingPathComponent("teambook.json")
  try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
  if let d=try? Data(contentsOf:file) {
   do { a=try JSONDecoder().decode(vA.self,from:d) }
   catch { self.error=kL("restore_error"); if let b=try? Data(contentsOf:folder.appendingPathComponent("previous.json")),let r=try? JSONDecoder().decode(vA.self,from:b) {a=r} }
  }
  // A QA fixture is loaded only on an explicit debug launch. A normal first launch has no invented team.
  #if DEBUG
  if ProcessInfo.processInfo.arguments.contains("-qa-clean") {a=vA();error="";save(schedule:false)}
  if ProcessInfo.processInfo.arguments.contains("-qa-fixture") && a.entries.isEmpty { fixture() }
  if ProcessInfo.processInfo.arguments.contains("-qa-rotation") && a.entries.isEmpty { rotationFixture() }
  if ProcessInfo.processInfo.arguments.contains("-qa-captain") && a.entries.isEmpty { captainFixture() }
  if ProcessInfo.processInfo.arguments.contains("-qa-brand") && a.entries.isEmpty { brandFixture() }
  if ProcessInfo.processInfo.arguments.contains("-qa-league") && a.entries.isEmpty { leagueFixture() }
  #endif
  updateWidget()
 }
 var me:String {if zone?.shared==true,let key=try? PitchMail.keyForDevice(){return "pitch-"+key.publicKey.rawRepresentation.base64EncodedString()};return a.cloudIdentity.isEmpty ? a.identity:a.cloudIdentity }
 var own:Set<String>{Set([a.identity,me])}
 var team:vT? { list(vT.self,"team").first }
 var teams:[vT] { a.entries.filter{$0.kind=="team" && !$0.deleted}.compactMap{$0.get(vT.self)}.sorted{$0.name<$1.name} }
 var players:[vP] { list(vP.self,"player").sorted{$0.number == $1.number ? $0.name<$1.name:$0.number<$1.number} }
 var matches:[vM] { list(vM.self,"match").sorted{$0.date<$1.date} }
 var replies:[vR] { list(vR.self,"reply") }
 var messages:[vH] { list(vH.self,"chat").sorted{$0.date<$1.date} }
 var reports:[vF] { list(vF.self,"report") }
 var isHost:Bool { team.map{own.contains($0.organizer)} ?? false }
 var myPlayer:vP? { players.first{own.contains($0.person)} }
 var zone:vZ? {a.zones.first{$0.id==a.selected}}
 var cloudOn:Bool {zone?.enabled == true}
 var next:vM? { matches.first{ $0.phase=="planned" && $0.date>Date() } }
 func list<T:Decodable>(_ t:T.Type,_ kind:String)->[T] {a.entries.filter{$0.team==a.selected && $0.kind==kind && !$0.deleted}.compactMap{$0.get(t)}}
 func values<T:Decodable>(_ t:T.Type,_ kind:String,team:String)->[T] {a.entries.filter{$0.team==team && $0.kind==kind && !$0.deleted}.compactMap{$0.get(t)}}
 func put<T:Encodable>(_ val:T,_ id:String,_ kind:String,team:String?=nil) {
  let previous = kind == "match" ? a.entries.first { $0.id == id }?.get(vM.self) : nil
  let e=vE(val,id:id,team:team ?? a.selected,kind:kind,author:me)
  a.entries.removeAll{$0.id==id}; a.entries.append(e); if !a.dirty.contains(id){a.dirty.append(id)}; save()
  if kind == "match", let updated = val as? vM,
     updated.running != previous?.running || updated.started != previous?.started
        || updated.rotation?.nextDue != previous?.rotation?.nextDue
        || updated.rotation?.alertsEnabled != previous?.rotation?.alertsEnabled {
   refreshSubReminder(id)
  }
 }
 func erase(_ id:String) {
  guard let i=a.entries.firstIndex(where:{$0.id==id}) else{return}
  a.entries[i].deleted=true; a.entries[i].stamp=Date(); a.entries[i].author=me
  if !a.dirty.contains(id){a.dirty.append(id)}; save()
 }
 func save(schedule:Bool=true) {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  do {
   let d=try JSONEncoder().encode(a)
   if FileManager.default.fileExists(atPath:file.path) { let b=try Data(contentsOf:file); try b.write(to:folder.appendingPathComponent("previous.json"),options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication]) }
   try d.write(to:file,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
   updateWidget()
  } catch { self.error=kL("save_error") }
  Task{await reconcile()}
  if schedule && a.notifications {Task{await notices()}}
 }
 func createTeam(_ name:String) {
  let s=name.trimmingCharacters(in:.whitespacesAndNewlines); guard !s.isEmpty else{return}
  let t=vT(name:String(s.prefix(60)),organizer:me); a.selected=t.id; a.zones.append(vZ(id:t.id)); put(t,t.id,"team")
 }
 func select(_ id:String) {a.selected=id;save(schedule:false)}
 func addPlayer(_ name:String,_ number:Int,_ role:String) {
  guard isHost,!name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{return}
  let p=vP(name:String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(50)),number:number,role:role); put(p,p.id,"player")
 }
 func identify(_ player:vP) {
  guard player.person.isEmpty || own.contains(player.person) else{error=kL("claimed");return}
  for var p in players where own.contains(p.person) {p.person="";put(p,p.id,"player")}
  var p=player;p.person=me;put(p,p.id,"player")
 }
 func removePlayer(_ p:vP) {guard isHost else{return};var p=p;p.active=false;put(p,p.id,"player")}
 func addMatch(_ rival:String,_ date:Date,_ venue:String,_ minutes:Int,_ capacity:Int,_ notes:String) {
  guard isHost else{return}; let m=vM(rival:rival.trimmingCharacters(in:.whitespacesAndNewlines),date:date,venue:venue,minutes:minutes,capacity:capacity,notes:notes)
  put(m,m.id,"match")
 }
 func editMatch(_ id:String,_ rival:String,_ date:Date,_ venue:String,_ minutes:Int,_ capacity:Int,_ notes:String) {
  guard isHost,var m=match(id),m.phase=="planned" else{return}
  guard capacity>=replies.filter({$0.match==id && $0.answer=="going"}).count else{error=kL("capacity_small");return}
  if m.fixture == nil {m.rival=rival};m.date=date;m.venue=venue;m.minutes=minutes;m.capacity=capacity;m.notes=notes;put(m,m.id,"match")
 }
 func response(_ m:vM,_ p:vP)->vR { replies.first{$0.match==m.id && $0.player==p.id} ?? vR(id:m.id+"_"+p.id,match:m.id,player:p.id) }
 func rsvp(_ m:vM,_ p:vP,_ answer:String,starter:Bool?=nil) {
  guard var current=match(m.id),current.phase=="planned" || current.phase=="live",isHost || own.contains(p.person),
        matchPlayers(current).contains(where: {$0.id == p.id && $0.active}),vR.answers.contains(answer) else{return}
  var r=response(current,p)
  if answer=="going",r.answer != "going",replies.filter({$0.match==m.id && $0.answer=="going"}).count>=current.capacity {error=kL("roster_full");return}
  r.answer=answer;if let starter{r.starter=starter};put(r,r.id,"reply")
  guard current.phase == "live", isHost, var rotation = current.rotation else { return }
  if answer == "going", !rotation.players.contains(where: { $0.id == p.id }) {
   let away = current.fixture.map { values(vP.self, "player", team: $0.away.id).contains { $0.id == p.id } }
       ?? (rotation.split && rotation.players.filter(\.away).count < rotation.players.filter { !$0.away }.count)
   rotation.players.append(RotationPlayer(id:p.id, role:p.role, away:away, starter:false))
  } else if answer != "going", !rotation.stints.contains(where: { $0.player == p.id }) {
   rotation.players.removeAll { $0.id == p.id }
   rotation.priority.removeAll { $0 == p.id }
  }
  guard rotation != current.rotation else { return }
  if rotation.queue(at: current.clock()).isEmpty { rotation.nextDue = nil }
  else if rotation.nextDue == nil { rotation.schedule(at: current.clock()) }
  current.rotation = rotation
  put(current, current.id, "match")
 }
 func match(_ id:String)->vM? {matches.first{$0.id==id}}
 func setPhase(_ id:String,_ phase:String) {
  guard isHost,var m=match(id) else{return}
  switch (m.phase, phase) {
  case ("planned", "live"):
   let confirmedIDs = Set(confirmed(m).map(\.id))
   if let saved = m.rotation, Set(saved.players.map(\.id)) == confirmedIDs {
    m.rotation = saved
   } else if let formation = Formation.catalog.first(where: { $0.id == m.rotation?.formationID }) {
    m.rotation = balancedRotation(m, formation: formation)
   } else { m.rotation = initialRotation(m) }
   m.rotation?.begin(at: m.elapsed)
   m.started=Date();m.running=true
  case ("final", "live"):
   m.rotation?.resumeAfterFinal(at: m.elapsed)
   // Keep the clock paused when reopening a completed protocol.
  case ("live", "final"):
   m.elapsed=m.clock();m.running=false;m.started=nil
   m.rotation?.close(at: m.elapsed)
   let played = Set((m.rotation?.stints ?? []).filter { $0.seconds(at:m.elapsed) > 0 }.map(\.player))
   var attendance = Set(confirmed(m).map(\.id)).union(played)
   for (player, present) in m.attendanceOverrides ?? [:] {
    if present { attendance.insert(player) }
    else if !played.contains(player) { attendance.remove(player) }
   }
   m.attendance = attendance.sorted()
  case ("planned", "cancelled"): break
  default: return
  }
  m.phase=phase;put(m,m.id,"match")
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:["pelada-"+id,"pelada-full-"+id])
  Task{await endCountdown()}
 }
 func clock(_ id:String) {
  guard isHost,var m=match(id),m.phase=="live" else{return}
  if m.running {m.elapsed=m.clock();m.running=false;m.started=nil} else{m.started=Date();m.running=true}
  put(m,m.id,"match")
 }
 func goal(_ id:String,_ scorer:String,_ assist:String,_ away:Bool,_ minute:Int) {
  saveGoal(id,eventID:nil,scorer:scorer,assist:assist,away:away,minute:minute)
 }
 func undo(_ id:String) {
  guard let match=match(id),match.phase=="live",let last=match.events.last else{return}
  removeGoal(id,eventID:last.id)
 }
 func deleteMatch(_ id:String){
  guard isHost else{return}
  let ids=["pelada-"+id,"pelada-full-"+id,"betapelado-sub-"+id]
  UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:ids)
  UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers:ids)
  erase(id);for r in replies where r.match==id {erase(r.id)}
  refreshSubReminder(id)
 }
 @discardableResult func post(_ text:String)->Bool {
  guard let t=team,!t.bans.contains(me) else{error=kL("chat_unavailable");return false}
  guard !a.profile.isEmpty else{error=kL("profile_required");return false}
  guard kQ.safe(text) else{error=kL("chat_filter");return false}
  let h=vH(author:me,name:a.profile,text:text.trimmingCharacters(in:.whitespacesAndNewlines));put(h,h.id,"chat");return true
 }
 func moderate(_ h:vH,_ approve:Bool) {
  guard isHost else{return};var h=h;h.status=approve ? "approved":"rejected";put(h,h.id,"chat")
 }
 func report(_ h:vH,_ reason:String) {
  guard !reports.contains(where:{$0.message==h.id && own.contains($0.author) && !$0.resolved}) else{return}
  let f=vF(message:h.id,author:me,reason:reason);put(f,f.id,"report");a.hidden.append(h.id);save()
 }
 func resolve(_ f:vF,remove:Bool) {guard isHost else{return};if remove,let h=messages.first(where:{$0.id==f.message}) {moderate(h,false)};var f=f;f.resolved=true;put(f,f.id,"report")}
 func alias(_ id:String)->String {a.entries.filter{$0.kind=="chat" && !$0.deleted}.compactMap{$0.get(vH.self)}.filter{$0.author==id}.max(by:{$0.date<$1.date})?.name ?? kL("blocked_person")}
 func block(_ h:vH) {if !a.blocked.contains(h.author){a.blocked.append(h.author)};save(schedule:false)}
 func addVenue(_ name:String,_ address:String,_ city:String) {guard !name.isEmpty else{return};a.venues.append(vV(name:name,address:address,city:city));save(schedule:false)}
 var venues:[vV] { (Self.bundled+a.venues).sorted { x,y in
  if let p=nearby {
   let dx=x.lat.flatMap{lat in x.lon.map{p.distance(from:CLLocation(latitude:lat,longitude:$0))}} ?? .greatestFiniteMagnitude
   let dy=y.lat.flatMap{lat in y.lon.map{p.distance(from:CLLocation(latitude:lat,longitude:$0))}} ?? .greatestFiniteMagnitude
   if dx != dy{return dx<dy}
  };return x.name == y.name ? x.id<y.id:x.name<y.name
 } }
 static let bundled:[vV] = [
  vV(id:"ceret",name:"Parque Esportivo dos Trabalhadores",address:"Rua Canuto de Abreu, s/n · Tatuapé",city:"São Paulo",lat:-23.5678,lon:-46.5636,source:"https://prefeitura.sp.gov.br/web/comunicacao/w/noticias/107408"),
  vV(id:"piqueri",name:"Parque do Piqueri",address:"Rua Tuiuti, 515 · Tatuapé",city:"São Paulo",lat:-23.5290,lon:-46.5742,source:"https://drive.prefeitura.sp.gov.br/cidade/secretarias/upload/meio_ambiente/clipping%2007%20junho.pdf"),
  vV(id:"juventude",name:"Parque da Juventude",address:"Av. Zaki Narchi, 1309 · Santana",city:"São Paulo",lat:-23.5080,lon:-46.6210,source:"https://drive.prefeitura.sp.gov.br/cidade/secretarias/upload/meio_ambiente/imagens/clipping%20extra.pdf")]
 func locate() {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  geo=qLoc(self);geo?.start()
 }
 func updateWidget() {
  var w=vW();w.team=team?.name ?? betapeladoName
  let finals=matches.filter{$0.phase=="final" && $0.fixture == nil}; if let m=finals.last {w.lastHome=m.home;w.lastAway=m.away;w.lastRival=m.rival;w.lastDate=m.date}
  if let n=next {w.nextDate=n.date;w.nextRival=n.rival;w.venue=n.venue;w.going=replies.filter{$0.match==n.id && $0.answer=="going"}.count;w.capacity=n.capacity}
  let year=Calendar.current.component(.year,from:Date());let season=finals.filter{Calendar.current.component(.year,from:$0.date)==year}
  w.games=season.count;w.wins=season.filter{$0.home>$0.away}.count;w.draws=season.filter{$0.home==$0.away}.count;w.losses=w.games-w.wins-w.draws;w.streak=kQ.streak(finals)
  w.leaders=kQ.ranks(players,season).prefix(3).map{"\($0.name) · \($0.goals) ⚽ · \($0.assists) ↗"}
  if let d=try? JSONEncoder().encode(w) {UserDefaults(suiteName:kG)?.set(d,forKey:"pitch-cache");WidgetCenter.shared.reloadAllTimelines()}
 }
 func allowNotices() async {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  do {a.notifications=try await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound]);save(schedule:false);if a.notifications{await notices()}else{error=kL("notifications_denied")}}catch{self.error=kL("notifications_denied")}
 }
 func notices() async {
  noticeEpoch += 1;let epoch=noticeEpoch;let previous=noticeJob
  let job=Task{[weak self] in await previous?.value;guard let self,self.noticeEpoch==epoch else{return};await self.writeNotices(epoch)}
  noticeJob=job;await job.value
 }
 func writeNotices(_ epoch:Int) async {
  let c=UNUserNotificationCenter.current();let existing=await c.pendingNotificationRequests();guard epoch==noticeEpoch else{return};c.removePendingNotificationRequests(withIdentifiers:existing.filter{$0.identifier.hasPrefix("pelada-") && !$0.identifier.hasPrefix("pelada-full-")}.map(\.identifier))
  guard a.notifications else{return}
  let upcoming=teams.flatMap{t in values(vM.self,"match",team:t.id).map{(t,$0)}}.filter{$0.1.phase=="planned" && $0.1.date>Date()}.sorted{$0.1.date<$1.1.date}.prefix(24)
  for (t,m) in upcoming {
   guard epoch==noticeEpoch else{return}
   let teamReplies=values(vR.self,"reply",team:t.id)
   let when=m.date.addingTimeInterval(-86400)
   if when>Date() {let n=UNMutableNotificationContent();n.title=kL("tomorrow");n.body="\(t.name) · \(m.rival) · \(m.venue)";n.sound = ProcessInfo.processInfo.arguments.contains("-qa-silent") ? nil : .default
    let tr=UNCalendarNotificationTrigger(dateMatching:Calendar.current.dateComponents([.year,.month,.day,.hour,.minute],from:when),repeats:false)
    try? await c.add(UNNotificationRequest(identifier:"pelada-"+m.id,content:n,trigger:tr));if epoch != noticeEpoch{c.removePendingNotificationRequests(withIdentifiers:["pelada-"+m.id]);c.removeDeliveredNotifications(withIdentifiers:["pelada-"+m.id]);return}
   }
   if teamReplies.filter({$0.match==m.id && $0.answer=="going"}).count>=m.capacity,!a.notified.contains(m.id) {
    let n=UNMutableNotificationContent();n.title=kL("lineup_confirmed");n.body="\(t.name) · \(m.rival)";n.sound = ProcessInfo.processInfo.arguments.contains("-qa-silent") ? nil : .default
    try? await c.add(UNNotificationRequest(identifier:"pelada-full-"+m.id,content:n,trigger:UNTimeIntervalNotificationTrigger(timeInterval:2,repeats:false)));if epoch != noticeEpoch{c.removePendingNotificationRequests(withIdentifiers:["pelada-full-"+m.id]);c.removeDeliveredNotifications(withIdentifiers:["pelada-full-"+m.id]);return};a.notified.append(m.id)
   }
  };save(schedule:false)
 }
 func addCalendar(_ m:vM) async {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  do {
   let ok=try await cal.requestWriteOnlyAccessToEvents();guard ok else{error=kL("calendar_denied");return}
   let e=EKEvent(eventStore:cal);e.title="\(team?.name ?? betapeladoName) × \(m.rival.isEmpty ? kL("open_game"):m.rival)";e.startDate=m.date;e.endDate=m.date.addingTimeInterval(Double(m.minutes*60));e.location=m.venue;e.notes=m.notes;e.calendar=cal.defaultCalendarForNewEvents;e.addAlarm(EKAlarm(relativeOffset:-3600))
   try cal.save(e,span:.thisEvent);a.calendar.append(m.id);save(schedule:false);error=kL("calendar_saved")
  }catch{self.error=kL("calendar_denied")}
 }
 func startCountdown(_ m:vM) async {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  guard m.phase=="planned",m.date>Date(),m.date.timeIntervalSinceNow<8*3600 else{error=kL("activity_window");return}
  guard ActivityAuthorizationInfo().areActivitiesEnabled else{error=kL("activity_denied");return}
  await endCountdown()
  guard let entry=a.entries.first(where:{$0.id==m.id && !$0.deleted}),let current=entry.get(vM.self),current.phase=="planned",current.date>Date(),current.date.timeIntervalSinceNow<8*3600 else{return}
  let title=a.entries.first{$0.id==entry.team && $0.kind=="team" && !$0.deleted}?.get(vT.self)?.name ?? betapeladoName
  do {_ = try Activity<vCount>.request(attributes:vCount(team:title,match:current.id),content:ActivityContent(state:vCount.ContentState(date:current.date,rival:current.rival,venue:current.venue),staleDate:current.date),pushType:nil)}catch{self.error=kL("activity_denied")}
 }
 func reconcile() async {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  guard UIApplication.shared.applicationState == .active else{return}
  for ac in Activity<vCount>.activities {
   guard let id=ac.attributes.match,let entry=a.entries.first(where:{$0.id==id && $0.kind=="match" && !$0.deleted}),let m=entry.get(vM.self),m.phase=="planned",m.date>Date(),m.date.timeIntervalSinceNow<8*3600 else{await ac.end(nil,dismissalPolicy:.immediate);continue}
   let state=vCount.ContentState(date:m.date,rival:m.rival,venue:m.venue)
   if state != ac.content.state{await ac.update(ActivityContent(state:state,staleDate:m.date))}
  }
 }
 func endCountdown() async {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  for ac in Activity<vCount>.activities {await ac.end(nil,dismissalPolicy:.immediate)}
 }
 func export()->URL? {let u=folder.appendingPathComponent(betapeladoName + "-export.json");do{try JSONEncoder().encode(a).write(to:u,options:[.atomic,.completeFileProtection]);return u}catch{self.error=kL("save_error");return nil}}
 func purgeCopies() {
  for name in ["previous.json", betapeladoName + "-export.json", "Pelada-export.json"] {
   try? FileManager.default.removeItem(at:folder.appendingPathComponent(name))
  }
 }
 func resetLocal() {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { a = vA(); purgeCopies(); return }
  #endif
  UserDefaults(suiteName:kG)?.removeObject(forKey:"cloud-cooldown");noticeEpoch += 1;delayed?.cancel();a=vA();try? FileManager.default.removeItem(at:file);purgeCopies();save(schedule:false);Task{await endCountdown()};UNUserNotificationCenter.current().removeAllPendingNotificationRequests();UNUserNotificationCenter.current().removeAllDeliveredNotifications()
 }
 #if DEBUG
 func fixture() {
  createTeam("Vila Verde FC");a.profile="Rafa";let names=["Rafa","Caio","Léo","Davi","Bruno","Gui","Pedro","Enzo"]
  for (n,name) in names.enumerated(){addPlayer(name,n+1,n==0 ? "gk":(n<3 ? "def":"mid"))}
  if let p=players.first{identify(p)}
  addMatch("Amigos da Vila",Date().addingTimeInterval(7200),"Parque do Piqueri",60,8,"")
  if let m=next {for p in players.prefix(6){rsvp(m,p,"going")}}
  addMatch("Bola na Rua",Date().addingTimeInterval(-86400*3),"Parque do Piqueri",60,8,"")
  if let m=matches.first {for p in players.prefix(5){rsvp(m,p,"going")};setPhase(m.id,"live");goal(m.id,players[0].id,players[1].id,false,12);goal(m.id,players[2].id,"",false,24);goal(m.id,"","",true,32);goal(m.id,players[2].id,players[1].id,false,48);setPhase(m.id,"final")}
 }
 #endif
}

@MainActor final class qLoc:NSObject,@preconcurrency CLLocationManagerDelegate {
 weak var q:qN?;let m=CLLocationManager();init(_ q:qN){self.q=q;super.init();m.delegate=self;m.desiredAccuracy=kCLLocationAccuracyKilometer}
 func start(){switch m.authorizationStatus{case .authorizedAlways,.authorizedWhenInUse:m.requestLocation();case .notDetermined:m.requestWhenInUseAuthorization();default:q?.locationKey="location_denied"}}
 func locationManagerDidChangeAuthorization(_ manager:CLLocationManager){if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways{manager.requestLocation()}else if manager.authorizationStatus == .denied{q?.locationKey="location_denied"}}
 func locationManager(_ manager:CLLocationManager,didUpdateLocations locations:[CLLocation]){q?.nearby=locations.last;q?.locationKey="location_approx"}
 func locationManager(_ manager:CLLocationManager,didFailWithError error:Error){q?.locationKey="location_denied"}
}
