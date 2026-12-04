import SwiftUI
import UserNotifications
@MainActor final class qC {
 unowned let q:qN
 init(_ model:qN){q=model}
 func invite() async {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  guard let team=q.team else{return}
  do{
   let rows=q.a.entries.filter{e in
    guard e.team==team.id,!e.deleted else{return false}
    if q.isHost{return ["team","player","match","reply"].contains(e.kind) || (e.kind=="chat" && e.get(vH.self)?.status=="approved")}
    return q.own.contains(e.author) && ["player","reply","chat","report"].contains(e.kind)
   }
   let u=try PitchMail.export(rows,group:team.id,kind:q.isHost ? "host":"guest")
   q.share=PitchAttachment(url:u);q.showShare=true
  }catch{q.error=kL("save_error")}
 }
 func receive(_ u:URL) {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  do{
   let (packet,origin)=try PitchMail.open(u);let source=try JSONDecoder().decode([vE].self,from:packet.body)
   guard source.count<=7000,source.allSatisfy({$0.team==packet.group && !$0.deleted && $0.id.count<180}),Set(source.map(\.id)).count==source.count else{throw CocoaError(.fileReadCorruptFile)}
   let checkpoint="pitch.received."+packet.group+"."+origin
   guard packet.version>UserDefaults.standard.integer(forKey:checkpoint) else{return}
   if packet.kind=="host" {
    guard let t=source.first(where:{$0.kind=="team" && $0.id==packet.group})?.get(vT.self),t.id==packet.group,!t.name.isEmpty,
     q.a.zones.first(where:{$0.id==t.id}).map({$0.shared && $0.owner==origin}) ?? true else{throw CocoaError(.fileReadNoPermission)}
    let key=try PitchMail.keyForDevice().publicKey.rawRepresentation.base64EncodedString()
    let peer="pitch-"+key
    let ownRows=q.a.entries.filter{$0.team==t.id && $0.author==peer && ["chat","report","reply","player"].contains($0.kind)}
    var verified=source.filter{["team","player","match","reply"].contains($0.kind) || ($0.kind=="chat" && $0.get(vH.self)?.status=="approved")}
    if let i=verified.firstIndex(where:{$0.kind=="team"}){var team=t;team.organizer="host-"+origin;verified[i]=vE(team,id:team.id,team:team.id,kind:"team",author:team.organizer)}
    let ids=Set(verified.map(\.id));q.a.entries.removeAll{$0.team==t.id};q.a.entries+=verified+ownRows.filter{!ids.contains($0.id)}
    q.a.zones.removeAll{$0.id==t.id};q.a.zones.append(vZ(id:t.id,owner:origin,shared:true));q.a.selected=t.id
   }else{
    guard q.a.zones.contains(where:{$0.id==packet.group && !$0.shared}),
     let team=q.values(vT.self,"team",team:packet.group).first,!team.bans.contains("pitch-"+origin) else{throw CocoaError(.fileReadNoPermission)}
    q.a.selected=team.id;let peer="pitch-"+origin
    for e in source where e.kind=="player"{
     guard let wanted=e.get(vP.self),wanted.id==e.id,wanted.person==peer,let i=q.players.firstIndex(where:{$0.id==e.id}),q.players[i].person.isEmpty || q.players[i].person==peer else{continue}
     if let old=q.players.first(where:{$0.person==peer && $0.id != e.id}){var z=old;z.person="";q.put(z,z.id,"player")}
     var player=q.players[i];player.person=peer;q.put(player,player.id,"player")
    }
    for e in source {
     if e.kind=="reply",let v=e.get(vR.self),let p=q.players.first(where:{$0.person==peer && $0.id==v.player}),let m=q.match(v.match),vR.answers.contains(v.answer){q.rsvp(m,p,v.answer)}
     if e.kind=="chat",var m=e.get(vH.self),kQ.safe(m.text),m.name.count<=40 {m.id=peer+"/"+m.id;guard !q.messages.contains(where:{$0.id==m.id}) else{continue};m.author=peer;m.status="pending";q.put(m,m.id,"chat")}
     if e.kind=="report",var r=e.get(vF.self),r.reason.count<=500{r.id=peer+"/"+r.id;guard !q.reports.contains(where:{$0.id==r.id}) else{continue};r.author=peer;r.resolved=false;q.put(r,r.id,"report")}
    }
   }
   q.save(schedule:false);if q.error.isEmpty{UserDefaults.standard.set(packet.version,forKey:checkpoint)}
  }catch{q.error=kL("shared_file_error")}
 }
 func ban(_ h:vH) async{guard q.isHost,var t=q.team else{return};if !t.bans.contains(h.author){t.bans.append(h.author)};q.put(t,t.id,"team");for msg in q.messages where msg.author==h.author{q.moderate(msg,false)}}
 func deleteTeam() async{guard q.isHost,let t=q.team else{return};drop(t.id)}
 func leave() async{guard !q.isHost,let t=q.team else{return};drop(t.id)}
 func drop(_ id:String,notify:Bool=true) {
  q.noticeEpoch += 1
  let notificationIDs=q.a.entries.filter{$0.team==id && $0.kind=="match"}.flatMap{["pelada-"+$0.id,"pelada-full-"+$0.id,"betapelado-sub-"+$0.id]};UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:notificationIDs);UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers:notificationIDs)
  let ids=Set(q.a.entries.filter{$0.team==id}.map(\.id));q.a.entries.removeAll{$0.team==id};q.a.dirty.removeAll{ids.contains($0)};q.a.zones.removeAll{$0.id==id}
  q.a.selected=q.teams.first?.id ?? "";q.save(schedule:false);q.purgeCopies();if notify{Task{await q.endCountdown();if q.a.notifications{await q.notices()}}}
 }
 func deleteProfile() async{q.resetLocal();await q.endCountdown()}
}

import CryptoKit
struct PitchMail:Codable {
 struct Contents:Codable {let format:String;let group:String;let kind:String;let body:Data;let version:Int}
 let signed:Data
 let key:Data
 let signature:Data
 static func keyForDevice() throws -> Curve25519.Signing.PrivateKey {
  let root=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
  try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
  var url=root.appendingPathComponent("PeladaTeam.identity")
  if FileManager.default.fileExists(atPath:url.path){return try Curve25519.Signing.PrivateKey(rawRepresentation:Data(contentsOf:url))}
  let key=Curve25519.Signing.PrivateKey()
  try key.rawRepresentation.write(to:url,options:[.atomic,.completeFileProtection])
  var flags=URLResourceValues();flags.isExcludedFromBackup=true;try url.setResourceValues(flags);return key
 }
 static func export<T:Encodable>(_ item:T,group:String,kind:String) throws ->URL {
  let key=try keyForDevice()
  let counter="PeladaTeam.sequence";let version=UserDefaults.standard.integer(forKey:counter)+1
  let content=Contents(format:"PeladaTeam/1",group:group,kind:kind,body:try JSONEncoder().encode(item),version:version)
  let raw=try JSONEncoder().encode(content)
  let envelope=Self(signed:raw,key:key.publicKey.rawRepresentation,signature:try key.signature(for:raw))
  let url=FileManager.default.temporaryDirectory.appendingPathComponent(betapeladoName + "-team-" + kind + "-" + String(version) + ".json")
  try JSONEncoder().encode(envelope).write(to:url,options:[.atomic,.completeFileProtection]);UserDefaults.standard.set(version,forKey:counter);return url
 }
 static func open(_ url:URL)throws ->(Contents,String) {
  let scoped=url.startAccessingSecurityScopedResource();defer{if scoped{url.stopAccessingSecurityScopedResource()}}
  guard try url.resourceValues(forKeys:[.fileSizeKey]).fileSize.map({$0>0 && $0<=8_000_000})==true else{throw CocoaError(.fileReadTooLarge)}
  let envelope=try JSONDecoder().decode(Self.self,from:Data(contentsOf:url))
  let key=try Curve25519.Signing.PublicKey(rawRepresentation:envelope.key)
  guard key.isValidSignature(envelope.signature,for:envelope.signed) else{throw CocoaError(.fileReadCorruptFile)}
  let c=try JSONDecoder().decode(Contents.self,from:envelope.signed)
  guard c.format=="PeladaTeam/1",UUID(uuidString:c.group) != nil,c.version>0,["host","guest"].contains(c.kind) else{throw CocoaError(.fileReadCorruptFile)}
  return(c,envelope.key.base64EncodedString())
 }
}

struct PitchAttachment: Identifiable{let id=UUID();let url:URL}
struct PitchAttachmentPanel:UIViewControllerRepresentable{
 let item:PitchAttachment
 func makeUIViewController(context:Context)->UIActivityViewController{UIActivityViewController(activityItems:[item.url],applicationActivities:nil)}
 func updateUIViewController(_ vc:UIActivityViewController,context:Context){}
}

@MainActor final class qD:NSObject,UIApplicationDelegate,UNUserNotificationCenterDelegate {
 func application(_ application:UIApplication,didFinishLaunchingWithOptions launchOptions:[UIApplication.LaunchOptionsKey:Any]?=nil)->Bool {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { UIView.setAnimationsEnabled(false) }
  #endif
  UNUserNotificationCenter.current().delegate=self
  return true
 }

 nonisolated func userNotificationCenter(_ center:UNUserNotificationCenter,willPresent notification:UNNotification,withCompletionHandler completionHandler:@escaping(UNNotificationPresentationOptions)->Void) {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { completionHandler([]);return }
  #endif
  completionHandler([.banner,.list,.sound])
 }
}

#if DEBUG && targetEnvironment(simulator)
enum ScreenshotScreen: String, CaseIterable {
 case matchDay = "match-day"
 case tacticsBoard = "tactics-board"
 case liveMatch = "live-match"
 case publicScoreboard = "public-scoreboard"
 case goalCorrection = "goal-correction"
 case squad
 case season
 case leagueStandings = "league-standings"
 case attendanceAwards = "attendance-awards"
 case teamRoom = "team-room"

 static let requested: ScreenshotScreen? = {
  let process = ProcessInfo.processInfo
  let arguments = process.arguments
  let environment = process.environment
  func value(after flag: String) -> String? {
   guard let position = arguments.firstIndex(of: flag) else { return nil }
   return arguments.dropFirst(position + 1).first
  }
  if arguments.contains("-ReviewScreen") {
   return value(after: "-ReviewScreen").flatMap(ScreenshotScreen.init(rawValue:))
  }
  let usesArguments = arguments.contains("-AppStoreScreenshots")
  let usesEnvironment = environment["APPSTORE_SCREENSHOTS"] == "1"
  guard usesArguments || usesEnvironment else { return nil }
  let index = (usesArguments ? value(after: "-AppStoreScreenshotScreen") : nil)
   ?? (usesEnvironment ? environment["APPSTORE_SCREENSHOT_SCREEN"] : nil)
   ?? "0"
  guard let number = Int(index), allCases.indices.contains(number) else { return nil }
  return allCases[number]
 }()
}
#endif

@main struct qLaunch: App {
 @UIApplicationDelegateAdaptor(qD.self) var d
 @StateObject private var q = qN()
 @Environment(\.scenePhase) private var phase
 @AppStorage("captainIntroCompleted") private var introCompleted = false
 @State private var beginCaptainAction = false

 init() {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil { return }
  #endif
  #if DEBUG
  if ProcessInfo.processInfo.arguments.contains("-qa-intro-reset") {
   UserDefaults.standard.removeObject(forKey:"captainIntroCompleted")
  }
  #endif
 }

 private var bypassIntroForExistingQATests: Bool {
  #if DEBUG
  let arguments = ProcessInfo.processInfo.arguments
  return arguments.contains("-qa-silent") && !arguments.contains("-qa-intro")
  #else
  return false
  #endif
 }

 var body: some Scene {
  WindowGroup {
   LaunchContent {
    launchContent
     .environmentObject(q).environment(\.locale,kLocale).preferredColorScheme(.dark)
     .task { if q.a.notifications { await q.notices() }; await q.reconcile() }
     .onChange(of:phase) { _, value in if value == .active { Task { await q.reconcile() } } }
   }
  }
 }

 @ViewBuilder private var launchContent: some View {
  #if DEBUG && targetEnvironment(simulator)
  if let screenshot = ScreenshotScreen.requested {
   qRoot(beginCaptainAction: $beginCaptainAction, screenshot: screenshot, model: q)
    .transaction {
     $0.animation = nil
     $0.disablesAnimations = true
    }
  } else {
   normalContent
  }
  #else
  normalContent
  #endif
 }

 @ViewBuilder private var normalContent: some View {
  if introCompleted || bypassIntroForExistingQATests {
   qRoot(beginCaptainAction:$beginCaptainAction)
  } else {
   CaptainIntro { start in
    beginCaptainAction = start
    introCompleted = true
   }
  }
 }
}
