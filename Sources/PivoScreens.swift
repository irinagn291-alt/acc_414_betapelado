import UniformTypeIdentifiers
import SwiftUI
import CoreLocation
import UserNotifications
import WidgetKit

let qDark=Color(red:0.039,green:0.165,blue:0.102)
let qGreen=Color(red:0,green:0.651,blue:0.314)
let qYellow=Color(red:1,green:0.875,blue:0)
let qInk=Color(red:0.026,green:0.07,blue:0.048)

struct qRoot:View {
 @EnvironmentObject var q:qN;@State var tab=0;@State var panel=""
 @Binding var beginCaptainAction: Bool

 init(beginCaptainAction: Binding<Bool>) {
  _beginCaptainAction = beginCaptainAction
 }

 #if DEBUG && targetEnvironment(simulator)
 @State private var matchPath: [ScreenshotDestination] = []
 @State private var seasonPath: [ScreenshotDestination] = []
 private var screenshotSeasonYear: Int?

 init(beginCaptainAction: Binding<Bool>, screenshot: ScreenshotScreen, model: qN) {
  self.init(beginCaptainAction: beginCaptainAction)
  let ponte = model.matches.first { $0.phase == "final" && $0.rival == "Ponte FC" }
  switch screenshot {
  case .matchDay:
   break
  case .tacticsBoard:
   if let match = model.next {
    _matchPath = State(initialValue: [.match(match.id), .lineup(match.id)])
   }
  case .liveMatch:
   if let match = model.matches.first(where: { $0.phase == "live" && $0.rival == "Vila Laranja" }) {
    _matchPath = State(initialValue: [.match(match.id)])
   }
  case .publicScoreboard:
   if let ponte { _matchPath = State(initialValue: [.match(ponte.id, .scoreboard)]) }
  case .goalCorrection:
   if let ponte, let goal = ponte.events.first(where: { !$0.away && $0.minute == 21 }) {
    _matchPath = State(initialValue: [.match(ponte.id, .correction(goal.id))])
   }
  case .squad:
   _tab = State(initialValue: 1)
  case .season:
   _tab = State(initialValue: 2)
   screenshotSeasonYear = ponte.map { Calendar.current.component(.year, from: $0.date) }
  case .leagueStandings, .attendanceAwards:
   _tab = State(initialValue: 2)
   if let league = model.leagues.first(where: { $0.name == "Friday Six" }) {
    var path: [ScreenshotDestination] = [.leagueDirectory, .league(league.id)]
    if screenshot == .attendanceAwards { path.append(.leagueAwards(league.id)) }
    _seasonPath = State(initialValue: path)
   }
  case .teamRoom:
   _tab = State(initialValue: 3)
  }
 }

 private func screenshotStack<Root: View>(path: Binding<[ScreenshotDestination]>, @ViewBuilder root: () -> Root) -> some View {
  let content = root()
  return NavigationStack(path: path) {
   content.navigationDestination(for: ScreenshotDestination.self) { destination in
    switch destination {
    case let .match(id, presentation):
     qMatch(id: id, presentation: presentation, match: q.match(id))
    case let .lineup(id):
     LineupEditor(matchID: id)
    case .leagueDirectory:
     LeagueDirectory()
    case let .league(id):
     LeagueOverview(id: id)
    case let .leagueAwards(id):
     if let league = q.leagues.first(where: { $0.id == id }) {
      ParticipationReport(screenshotLeague: league, model: q)
     }
    }
   }
  }
 }
 #endif

 @ViewBuilder private var matchStack: some View {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil {
   screenshotStack(path: $matchPath) { qHome(beginCaptainAction:$beginCaptainAction).toolbar{top} }
  } else {
   NavigationStack {qHome(beginCaptainAction:$beginCaptainAction).toolbar{top}}
  }
  #else
  NavigationStack {qHome(beginCaptainAction:$beginCaptainAction).toolbar{top}}
  #endif
 }

 @ViewBuilder private var seasonStack: some View {
  #if DEBUG && targetEnvironment(simulator)
  if ScreenshotScreen.requested != nil {
   screenshotStack(path: $seasonPath) {
    qSeason(year: screenshotSeasonYear ?? Calendar.current.component(.year, from: Date())).toolbar{top}
   }
  } else {
   NavigationStack {qSeason().toolbar{top}}
  }
  #else
  NavigationStack {qSeason().toolbar{top}}
  #endif
 }

 var body:some View {
  TabView(selection:$tab) {
   matchStack.tabItem{Label(kL("match_day"),systemImage:"soccerball")}.tag(0)
   NavigationStack {qSquad().toolbar{top}}.tabItem{Label(kL("squad"),systemImage:"person.3.fill")}.tag(1)
   seasonStack.tabItem{Label(kL("season"),systemImage:"chart.bar.xaxis")}.tag(2)
   NavigationStack {qChat().toolbar{top}}.tabItem{Label(kL("club"),systemImage:"bubble.left.and.bubble.right.fill")}.tag(3)
  }.tint(qYellow)
   .sheet(isPresented:Binding(get:{!panel.isEmpty},set:{if !$0{panel=""}})){NavigationStack{if panel=="settings"{qSettings()}else{qTeams()}}.tint(qYellow).preferredColorScheme(.dark)}
   .sheet(item:Binding(get:{panel.isEmpty ? q.share:nil},set:{q.share=$0})){PitchAttachmentPanel(item:$0)}
   .alert(kL("notice"),isPresented:Binding(get:{!q.error.isEmpty},set:{v in if !v,!q.error.isEmpty{let old=q.error;DispatchQueue.main.async{if q.error==old{q.error=""}}}})){Button(kL("ok")){q.error=""}}message:{Text(q.error)}
 }
 @ToolbarContentBuilder var top:some ToolbarContent {
  ToolbarItem(placement:.topBarLeading){Button{panel="teams"}label:{HStack(spacing:5){Image(systemName:"shield.lefthalf.filled").foregroundStyle(qGreen);Text(q.team?.name ?? betapeladoName).lineLimit(1);Image(systemName:"chevron.down").font(.caption2)}}.accessibilityIdentifier("teams")}
  ToolbarItem(placement:.topBarTrailing){Button{panel="settings"}label:{Image(systemName:"slider.horizontal.3")}.accessibilityLabel(kL("settings")).accessibilityIdentifier("settings")}
 }
}

#if DEBUG && targetEnvironment(simulator)
private enum ScreenshotDestination: Hashable {
 case match(String, ScreenshotMatchPresentation? = nil)
 case lineup(String)
 case leagueDirectory
 case league(String)
 case leagueAwards(String)
}

private enum ScreenshotMatchPresentation: Hashable {
 case scoreboard
 case correction(String)
}
#endif

struct qCard<C:View>:View {var color:Color=qDark;@ViewBuilder let content:()->C;var body:some View {VStack(alignment:.leading,spacing:14,content:content).padding(20).frame(maxWidth:.infinity,alignment:.leading).background(color,in:RoundedRectangle(cornerRadius:24))}}
struct qTag:View {let text:String;var icon:String="circle.fill";var body:some View{Label(text,systemImage:icon).font(.caption.weight(.bold)).foregroundStyle(qYellow).padding(.horizontal,10).padding(.vertical,7).background(qYellow.opacity(0.10),in:Capsule())}}
struct qButton:View {@Environment(\.isEnabled) var enabled;let key:String;let icon:String;var primary=true;let action:()->Void;var body:some View{Button(action:action){Label(kL(key),systemImage:icon).font(.headline).frame(maxWidth:.infinity).padding(.vertical,14).foregroundStyle(primary ? qInk:.white).background(primary ? qYellow:qGreen.opacity(0.28),in:RoundedRectangle(cornerRadius:15))}.buttonStyle(.plain).opacity(enabled ? 1:0.45)}}
struct qEmpty:View {let title:String;let detail:String;let icon:String;var body:some View{VStack(spacing:14){Image(systemName:icon).font(.system(size:36)).foregroundStyle(qGreen);Text(kL(title)).font(.title3.bold());Text(kL(detail)).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)}.frame(maxWidth:.infinity).padding(28)}}
struct qPitch:View {
 var names:[String]=[];var numbers:[Int]=[]
 var body:some View {
  GeometryReader {g in ZStack{
   RoundedRectangle(cornerRadius:20).fill(LinearGradient(colors:[qGreen.opacity(0.8),qDark],startPoint:.topLeading,endPoint:.bottomTrailing))
   Path{p in let r=CGRect(x:20,y:15,width:g.size.width-40,height:g.size.height-30);p.addRect(r);p.move(to:CGPoint(x:20,y:g.size.height/2));p.addLine(to:CGPoint(x:g.size.width-20,y:g.size.height/2));p.addEllipse(in:CGRect(x:g.size.width/2-27,y:g.size.height/2-27,width:54,height:54));p.addRect(CGRect(x:g.size.width/2-48,y:15,width:96,height:30));p.addRect(CGRect(x:g.size.width/2-48,y:g.size.height-45,width:96,height:30))}.stroke(.white.opacity(0.3),lineWidth:1.5)
   ForEach(0..<(names.isEmpty ? 5:min(names.count,7)),id:\.self){i in
    VStack(spacing:3){Circle().fill(i==0 ? qYellow:.white).frame(width:27,height:27).overlay{Text("\(numbers.indices.contains(i) ? numbers[i]:i+1)").font(.caption.bold()).foregroundStyle(qDark)};if names.indices.contains(i){Text(names[i]).font(.caption2.weight(.semibold)).lineLimit(1).frame(width:72)}}
     .position(x:g.size.width * [0.5,0.25,0.75,0.30,0.70,0.25,0.75][i],y:g.size.height * [0.82,0.61,0.61,0.38,0.38,0.19,0.19][i])
   }
  }}.frame(height:230).accessibilityLabel(kL("lineup_board"))
 }
}

struct qHome: View {
 @EnvironmentObject private var q: qN
 @Environment(\.horizontalSizeClass) private var width
 @State private var create = false
 @State private var kickoffMatch: String?
 @Binding var beginCaptainAction: Bool

 var body: some View {
  ScrollView {
   VStack(alignment:.leading, spacing:22) {
    HStack(alignment:.top) {
     VStack(alignment:.leading, spacing:6) {
      Text(betapeladoName).font(.system(.caption,design:.monospaced).weight(.bold))
       .tracking(1.7).foregroundStyle(CaptainPalette.brass)
       .accessibilityIdentifier("captain-brand")
      Text(kL("get_together"))
       .font(.system(.largeTitle,design:.serif).weight(.black))
       .accessibilityAddTraits(.isHeader)
      Text(kL("home_subtitle")).font(.subheadline).foregroundStyle(CaptainPalette.muted)
     }
     Spacer(minLength:6)
     if q.isHost {
      Button { create = true } label: { Image(systemName:"plus").font(.title3.bold()) }
       .buttonStyle(CaptainButtonStyle()).accessibilityLabel(kL("new_match")).accessibilityIdentifier("new-match")
     }
    }
    if q.team == nil {
     homePitch(nil)
     VStack(alignment:.leading,spacing:9) {
      Text(kL("first_team")).font(.title2.bold())
      Text(kL("first_team_detail")).foregroundStyle(CaptainPalette.muted)
      Button { create = true } label: { Label(kL("create_team"),systemImage:"plus") }
       .buttonStyle(CaptainButtonStyle(filled:true)).accessibilityIdentifier("create-team")
     }
    } else {
     if q.cloudOn,q.syncKey != "synced",q.syncKey != "cloud_ready" {
      Text(kL(q.syncKey)).font(.caption).foregroundStyle(CaptainPalette.muted)
     }
     if let live = q.matches.first(where:{ $0.phase == "live" }) {
      NavigationLink { qMatch(id:live.id) } label: { qScoreCard(m:live,title:"live_match") }.buttonStyle(.plain)
     }
     if let match = q.next {
      if width == .regular {
       HStack(alignment:.center, spacing:28) { homePitch(match); nextLink(match) }
      } else {
       homePitch(match)
       nextLink(match)
      }
     } else {
      VStack(alignment:.leading,spacing:8) {
       Text(kL("no_next")).font(.title2.bold())
       Text(kL("plan_next")).foregroundStyle(CaptainPalette.muted)
      }
     }
     journal
     if !q.matches.isEmpty {
      let weeks = kQ.streak(q.matches)
      Label {
       Text(kL("weekly_rhythm") + " · \(weeks) " + kL(weeks == 1 ? "week_one" : "weeks"))
      } icon: { Image(systemName:"flame") }
      .font(.subheadline.bold()).foregroundStyle(CaptainPalette.brass)
     }
    }
   }
   .padding(18).frame(maxWidth:930).frame(maxWidth:.infinity)
   .foregroundStyle(CaptainPalette.chalk)
  }
  .background(CaptainPalette.charcoal)
  .navigationBarTitleDisplayMode(.inline)
  .navigationDestination(item:$kickoffMatch) { id in
   if q.isHost { LineupEditor(matchID:id) } else { qMatch(id:id) }
  }
  .onAppear {
   guard beginCaptainAction else { return }
   beginCaptainAction = false
   if let match = q.next { kickoffMatch = match.id }
   else if q.team == nil || q.isHost { create = true }
  }
  .sheet(isPresented:$create) {
   NavigationStack { if q.team == nil { qNewTeam() } else { qNewMatch() } }
    .tint(CaptainPalette.brass).preferredColorScheme(.dark)
  }
 }

 private func homePitch(_ match: vM?) -> some View {
  let confirmed = match.map { q.confirmed($0) } ?? []
  let shape = Formation.catalog.first { $0.id == "1-1-1" }
  let rotation = match.flatMap { game in game.rotation ?? shape.map { q.balancedRotation(game,formation:$0) } }
  let positions: [[CGPoint]] = [
   [CGPoint(x:0.50,y:0.83),CGPoint(x:0.32,y:0.72),CGPoint(x:0.68,y:0.70),CGPoint(x:0.50,y:0.61)],
   [CGPoint(x:0.50,y:0.16),CGPoint(x:0.32,y:0.27),CGPoint(x:0.68,y:0.30),CGPoint(x:0.50,y:0.40)]
  ]
  return GeometryReader { proxy in
   ZStack {
    ChalkPitch(hasSideline:false)
    ForEach([false,true],id:\.self) { away in
     let starters = rotation?.players.filter { $0.away == away && $0.starter }.prefix(4) ?? []
     ForEach(Array(starters.enumerated()),id:\.element.id) { index, assignment in
      if let player = confirmed.first(where:{ $0.id == assignment.id }) {
       let point = positions[away ? 1 : 0][index]
       PlayerMagnet(player:player,away:away,compact:true)
        .position(x:point.x * proxy.size.width,y:point.y * proxy.size.height)
      }
     }
    }
   }
  }
  .aspectRatio(1.48,contentMode:.fit)
  .clipShape(RoundedRectangle(cornerRadius:10))
  .padding(2).background(CaptainPalette.brass.opacity(0.52),in:RoundedRectangle(cornerRadius:12))
  .accessibilityHidden(true)
 }

 private func nextLink(_ match: vM) -> some View {
  NavigationLink { qMatch(id:match.id) } label: {
   VStack(alignment:.leading, spacing:11) {
    HStack(spacing:8) {
     Text(kL("next_match")).textCase(.uppercase).tracking(1.5)
     Spacer()
     Text(match.date,format:.dateTime.weekday(.wide))
    }
    .font(.system(.caption,design:.monospaced).weight(.bold)).foregroundStyle(CaptainPalette.brass)
    Text(q.sideName(match,away:false)).font(.system(.title2,design:.serif).weight(.black))
    Text(match.fixture == nil && match.rotation?.split != true && match.rival.isEmpty ? kL("opponent_wanted") : q.sideName(match,away:true))
     .font(.headline).foregroundStyle(CaptainPalette.mint)
    Text(match.date,format:.dateTime.day().month().hour().minute()).font(.subheadline)
    Label(match.venue.isEmpty ? kL("venue_tbd") : match.venue,systemImage:"mappin")
     .font(.caption).foregroundStyle(CaptainPalette.muted)
    Divider().overlay(CaptainPalette.brass.opacity(0.27))
    HStack {
     Text("\(q.confirmed(match).count) / \(match.capacity) " + kL("confirmed")).font(.caption.bold())
     Spacer()
     Image(systemName:"arrow.up.right").font(.headline).foregroundStyle(CaptainPalette.brass)
    }
   }
   .padding(15)
   .background(CaptainPalette.casework)
   .overlay(alignment:.leading) { Rectangle().fill(CaptainPalette.brass).frame(width:3) }
  }
  .buttonStyle(.plain).accessibilityIdentifier("open-next-match")
 }

 private var journal: some View {
  VStack(alignment:.leading,spacing:0) {
   HStack(alignment:.firstTextBaseline) {
    Text(kL("match_book")).font(.system(.title2,design:.serif).weight(.heavy))
    Spacer()
    Text(String(q.matches.count)).font(.system(.headline,design:.monospaced))
   }
   .padding(.bottom,9)
   if q.matches.isEmpty { Text(kL("no_matches")).foregroundStyle(CaptainPalette.muted) }
   ForEach(q.matches.reversed()) { match in
    Divider().overlay(CaptainPalette.brass.opacity(0.20))
    NavigationLink { qMatch(id:match.id) } label: {
     HStack(spacing:13) {
      VStack {
       Text(match.date,format:.dateTime.day()).font(.system(.title3,design:.monospaced).weight(.black))
       Text(match.date,format:.dateTime.month(.abbreviated)).font(.caption)
      }
      .foregroundStyle(CaptainPalette.brass).frame(width:41)
      VStack(alignment:.leading,spacing:5) {
       Text(match.fixture.map { $0.home.name + " × " + $0.away.name } ?? (match.rival.isEmpty ? kL("open_game") : match.rival))
        .font(.headline)
       Text(match.venue.isEmpty ? kL("venue_tbd") : match.venue).font(.caption).foregroundStyle(CaptainPalette.muted)
      }
      Spacer(minLength:4)
      Text(match.phase == "final" || match.phase == "live" ? "\(match.home) : \(match.away)" : kL(match.phase))
       .font(.system(.caption,design:.monospaced).weight(.bold)).foregroundStyle(CaptainPalette.brass)
     }
     .padding(.vertical,12).contentShape(Rectangle())
    }
    .buttonStyle(.plain).accessibilityIdentifier("match-" + match.id)
   }
  }
 }
}

struct qScoreCard: View {
 @EnvironmentObject private var q: qN
 let m: vM
 let title: String

 var body: some View {
  StadiumScoreboard(match:m,homeName:q.sideName(m,away:false),awayName:q.sideName(m,away:true),heading:kL(title))
 }
}

struct qNewTeam:View {
 @EnvironmentObject var q:qN;@Environment(\.dismiss) var dismiss;@State var name=""
 var body:some View {Form{Section{TextField(kL("team_name"),text:$name).accessibilityIdentifier("team-name")}footer:{Text(kL("team_local"))};Section{Button(kL("create_team")){q.createTeam(name);dismiss()}.disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).accessibilityIdentifier("save-team")}}.navigationTitle(kL("create_team")).toolbar{ToolbarItem(placement:.cancellationAction){Button(kL("cancel")){dismiss()}}}}
}
struct qTeams:View {
 @EnvironmentObject var q:qN;@Environment(\.dismiss) var dismiss;@State var add=false
 var body:some View {List{Section{ForEach(q.teams){t in Button{q.select(t.id);dismiss()}label:{HStack{Image(systemName:"shield.lefthalf.filled").foregroundStyle(qGreen);Text(t.name).foregroundStyle(.primary);Spacer();if q.a.selected==t.id{Image(systemName:"checkmark.circle.fill")}}}}};Section{Button{add=true}label:{Label(kL("create_team"),systemImage:"plus")};NavigationLink(kL("accept_invite")){qJoin()}}}.navigationTitle(kL("your_teams")).toolbar{ToolbarItem(placement:.confirmationAction){Button(kL("done")){dismiss()}}}.sheet(isPresented:$add){NavigationStack{qNewTeam()}.tint(qYellow)}}
}
struct qNewMatch:View {
 @EnvironmentObject var q:qN;@Environment(\.dismiss) var dismiss
 var existing:String?=nil
 @State var rival="";@State var date=Date().addingTimeInterval(86400);@State var venue="";@State var minutes=60;@State var capacity=10;@State var notes=""
 var rivals:[String]{Array(Set(q.matches.map(\.rival).filter{!$0.isEmpty})).sorted()}
 var body:some View {Form{
  if existing.flatMap({ q.match($0)?.fixture }) == nil { Section{TextField(kL("opponent_optional"),text:$rival).accessibilityIdentifier("rival-name");if !rivals.isEmpty{Menu(kL("previous_opponents")){ForEach(rivals,id:\.self){r in Button(r){rival=r}}}}}header:{Text(kL("opponent"))}footer:{Text(kL("opponent_hint"))} }
  Section(kL("when_where")){DatePicker(kL("kickoff"),selection:$date);TextField(kL("venue_name"),text:$venue).accessibilityIdentifier("venue-name");NavigationLink(kL("choose_venue")){qVenues(selection:$venue)};Stepper("\(kL("duration")): \(minutes) \(kL("minutes"))",value:$minutes,in:10...180,step:5);Stepper("\(kL("roster_places")): \(capacity)",value:$capacity,in:2...40)}
  Section(kL("match_notes")){TextField(kL("notes_hint"),text:$notes,axis:.vertical).lineLimit(3...6)}
  Section{Button(kL(existing==nil ? "create_match":"save")){if let id=existing{q.editMatch(id,String(rival.prefix(60)),date,String(venue.prefix(120)),minutes,capacity,String(notes.prefix(500)))}else{q.addMatch(String(rival.prefix(60)),date,String(venue.prefix(120)),minutes,capacity,String(notes.prefix(500)))};dismiss()}.accessibilityIdentifier("save-match")}
 }.onAppear{if let id=existing,let m=q.match(id){rival=m.rival;date=m.date;venue=m.venue;minutes=m.minutes;capacity=m.capacity;notes=m.notes}}.navigationTitle(kL(existing==nil ? "new_match":"edit_match")).toolbar{ToolbarItem(placement:.cancellationAction){Button(kL("cancel")){dismiss()}}}}
}
struct qVenues:View {
 @EnvironmentObject var q:qN;@Binding var selection:String;@Environment(\.dismiss) var dismiss;@State var search="";@State var add=false
 var filtered:[vV]{q.venues.filter{search.isEmpty || ($0.name+" "+$0.city+" "+$0.address).localizedCaseInsensitiveContains(search)}}
 var body:some View {List{
  Section{Button{q.locate()}label:{Label(kL("nearby"),systemImage:"location.fill")};Text(kL(q.locationKey)).font(.caption).foregroundStyle(.secondary)}
  Section{ForEach(filtered){v in VStack(alignment:.leading,spacing:9){Button{selection=v.name;dismiss()}label:{VStack(alignment:.leading,spacing:4){Text(v.name).font(.headline);Text(v.address+" · "+v.city).font(.caption).foregroundStyle(.secondary)}.frame(maxWidth:.infinity,alignment:.leading)};if let p=q.nearby,let lat=v.lat,let lon=v.lon{Text(regionalDistance(p.distance(from:CLLocation(latitude:lat,longitude:lon)))).font(.caption)};if !v.source.isEmpty,let url=URL(string:v.source){Link(kL("venue_source"),destination:url).font(.caption)}}.padding(.vertical,7)}}footer:{Text(kL("venue_disclaimer"))}
  Section{Button{add=true}label:{Label(kL("add_venue"),systemImage:"plus")}}
 }.searchable(text:$search,prompt:kL("search_venues")).navigationTitle(kL("venues")).sheet(isPresented:$add){NavigationStack{qAddVenue()}}}
}
struct qAddVenue:View {
 @EnvironmentObject var q:qN;@Environment(\.dismiss) var dismiss;@State var name="";@State var address="";@State var city=""
 var body:some View{Form{TextField(kL("venue_name"),text:$name);TextField(kL("address"),text:$address);TextField(kL("city"),text:$city);Button(kL("save")){q.addVenue(name,address,city);dismiss()}.disabled(name.trimmingCharacters(in:.whitespaces).isEmpty)}.navigationTitle(kL("add_venue")).toolbar{ToolbarItem(placement:.cancellationAction){Button(kL("cancel")){dismiss()}}}}
}

struct qSquad:View {
 @EnvironmentObject var q:qN;@State var add=false;@State var editing:vP?
 var body:some View {ScrollView{VStack(alignment:.leading,spacing:20){
  HStack{VStack(alignment:.leading){Text(kL("your_lineup")).font(.largeTitle.bold());Text(kL("squad_hint")).foregroundStyle(.secondary)};Spacer();if q.isHost{Button{add=true}label:{Image(systemName:"person.badge.plus").font(.title2).frame(width:44,height:44)}.accessibilityLabel(kL("add_player")).accessibilityIdentifier("add-player")}}
  qPitch(names:Array(q.players.filter(\.active).prefix(7).map(\.name)),numbers:Array(q.players.filter(\.active).prefix(7).map(\.number)))
  if q.players.filter(\.active).count>7{Text(kL("lineup_preview")).font(.caption).foregroundStyle(.secondary)}
  if q.players.isEmpty{qEmpty(title:"no_players",detail:"add_players_hint",icon:"person.3.sequence.fill")}
  LazyVGrid(columns:[GridItem(.adaptive(minimum:290),spacing:14)],spacing:14){ForEach(q.players.filter(\.active)){p in qCard{HStack{Text(String(format:"%02d",p.number)).font(.system(size:35,weight:.heavy,design:.rounded)).foregroundStyle(qYellow).frame(width:62);VStack(alignment:.leading,spacing:5){Text(p.name).font(.title3.bold());Text(kL(p.role)).font(.caption).foregroundStyle(.secondary);if q.own.contains(p.person){Text(kL("this_is_you")).font(.caption2.bold()).foregroundStyle(qGreen)}};Spacer();Menu{if p.person.isEmpty{Button(kL("this_is_me")){q.identify(p)}};if q.isHost{Button(kL("edit_player")){editing=p};Button(kL("archive_player"),role:.destructive){q.removePlayer(p)}}}label:{Image(systemName:"ellipsis.circle").frame(width:44,height:44)}.accessibilityLabel(kL("player_actions")+" · "+p.name)}}}}
  if q.isHost,!q.players.filter({!$0.active}).isEmpty{DisclosureGroup(kL("archived_players")){ForEach(q.players.filter{!$0.active}){p in HStack{Text(p.name);Spacer();Button(kL("restore_player")){var b=p;b.active=true;q.put(b,b.id,"player")}}.padding(.vertical,10)}}}
  if q.team==nil {Text(kL("first_team_detail")).foregroundStyle(.secondary)}
 }.padding(20).frame(maxWidth:1100).frame(maxWidth:.infinity)}.background(qInk).navigationBarTitleDisplayMode(.inline).sheet(isPresented:$add){NavigationStack{qNewPlayer()}.tint(qYellow)}.sheet(item:$editing){p in NavigationStack{qNewPlayer(existing:p)}.tint(qYellow)}}
}
struct qNewPlayer:View {
 @EnvironmentObject var q:qN;@Environment(\.dismiss) var dismiss;@State var name="";@State var number=10;@State var role="mid";var existing:vP?=nil
 var body:some View {Form{TextField(kL("player_name"),text:$name).accessibilityIdentifier("player-name");Stepper("\(kL("shirt_number")): \(number)",value:$number,in:1...99);Picker(kL("position"),selection:$role){ForEach(["gk","def","mid","fwd"],id:\.self){r in Text(kL(r)).tag(r)}};Button(kL(existing==nil ? "add_player":"save")){if var p=existing,q.isHost{p.name=String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(50));p.number=number;p.role=role;q.put(p,p.id,"player")}else{q.addPlayer(name,number,role)};dismiss()}.disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).accessibilityIdentifier("save-player")}.onAppear{if let p=existing{name=p.name;number=p.number;role=p.role}}.navigationTitle(kL(existing==nil ? "add_player":"edit_player")).toolbar{ToolbarItem(placement:.cancellationAction){Button(kL("cancel")){dismiss()}}}}
}

struct qMatch:View {
 @EnvironmentObject var q:qN;@Environment(\.dismiss) var dismiss;let id:String
 @State var goal=false;@State var confirm="";@State var editing=false
 @State private var correction: vG?
 @State private var scoreboard = false

 init(id: String) {
  self.id = id
 }

 #if DEBUG && targetEnvironment(simulator)
 fileprivate init(id: String, presentation: ScreenshotMatchPresentation?, match: vM?) {
  self.init(id: id)
  switch presentation {
  case .scoreboard:
   _scoreboard = State(initialValue: true)
  case let .correction(goalID):
   _correction = State(initialValue: match?.events.first { $0.id == goalID })
  case nil:
   break
  }
 }
 #endif

 var body:some View {ScrollView {if let m=q.match(id){VStack(alignment:.leading,spacing:20){
  qScoreCard(m:m,title:m.phase=="planned" ? "next_match":(m.phase=="live" ? "live_match":"match_report"))
  if q.cloudOn{Text(kL(q.syncKey)).font(.caption).foregroundStyle(.secondary)}
  HStack{Label{Text(m.date,format:.dateTime.day().month().hour().minute())}icon:{Image(systemName:"calendar")};Spacer();Text("\(m.minutes) "+kL("minutes")).foregroundStyle(.secondary)}.font(.subheadline)
  Label(m.venue.isEmpty ? kL("venue_tbd"):m.venue,systemImage:"mappin.and.ellipse").foregroundStyle(.secondary)
  if !m.notes.isEmpty{Text(m.notes).font(.subheadline)}
  if m.phase == "live", q.isHost {
   LazyVGrid(columns:[GridItem(.adaptive(minimum:148),spacing:8)],alignment:.leading,spacing:8) {
    liveActions(m)
   }
  } else if m.phase == "live" {
   Text(kL("organizer_scores")).font(.caption).foregroundStyle(CaptainPalette.muted)
  }
  if m.phase == "live" || m.phase == "final" {
   Button { scoreboard = true } label: { Label(kL("public_scoreboard"),systemImage:"display") }
    .buttonStyle(CaptainButtonStyle()).accessibilityIdentifier("public-scoreboard")
  }
  if m.phase == "live", let rotation = m.rotation, !rotation.players.isEmpty { SubstitutionQueueView(match:m, rotation:rotation) }
  if m.phase == "planned" {
   if q.isHost {
    NavigationLink { LineupEditor(matchID:id) } label: { Label(kL("balance_lineup"),systemImage:"square.grid.3x3.topleft.filled") }
     .buttonStyle(CaptainButtonStyle(filled:true)).accessibilityIdentifier("balance-lineup")
   }
   LazyVGrid(columns:[GridItem(.adaptive(minimum:150),spacing:8)],alignment:.leading,spacing:8) {
    Button { Task { await q.addCalendar(m) } } label: {
     Label(kL(q.a.calendar.contains(m.id) ? "calendar_added" : "add_calendar"),systemImage:"calendar.badge.plus")
    }
    .disabled(q.a.calendar.contains(m.id))
    Button { Task { await q.startCountdown(m) } } label: { Label(kL("countdown"),systemImage:"timer") }
    if q.isHost {
     Button { q.setPhase(id,"live") } label: { Label(kL("start_match"),systemImage:"play.fill") }
      .accessibilityIdentifier("start-match")
    }
   }.buttonStyle(CaptainButtonStyle())
   Text(kL("activity_window")).font(.caption).foregroundStyle(CaptainPalette.muted)
  }
  let roster = q.matchPlayers(m)
  if m.phase=="planned" {
   ShareLink(item:inviteText(m),subject:Text(betapeladoName)){shareLabel(m.rival.isEmpty && m.fixture == nil ? "find_opponent":"share_match")}
   Text(kL("invite_text_hint")).font(.caption).foregroundStyle(.secondary)
  }
  if m.phase == "final" {
   NavigationLink(kL("participation_awards")) { ParticipationReport(matches:[m], roster:roster) }
   ShareLink(item:protocolText(m),subject:Text(betapeladoName)){shareLabel("share_protocol")}
  }
  if !m.events.isEmpty {
   EventTape(match:m, roster:roster, canEdit:q.isHost && ["live","final"].contains(m.phase)) { event in correction = event }
  }
  HStack{Text(kL("rsvp_lineup")).font(.title2.bold());Spacer();Text("\(q.replies.filter{$0.match==m.id && $0.answer=="going"}.count) / \(m.capacity)").foregroundStyle(qYellow)}
  if !roster.contains(where: \.active) {Text(kL("add_players_hint")).foregroundStyle(.secondary)}
  ForEach(roster.filter{$0.active || m.attendance.contains($0.id)}){p in qRosterRow(m:m,p:p)}
  if q.isHost {Divider();if m.phase=="planned"{Button(kL("edit_match")){editing=true}};HStack{if m.phase=="final"{Button(kL("reopen")){confirm="reopen"}};Spacer();Button(kL("delete_match"),role:.destructive){confirm="delete"}}.font(.subheadline);if m.phase=="planned"{Button(kL("cancel_match"),role:.destructive){confirm="cancel"}}}
 }.padding(20).frame(maxWidth:1000).frame(maxWidth:.infinity)}else{qEmpty(title:"match_missing",detail:"return_match_book",icon:"calendar.badge.exclamationmark").padding(24)}}.background(CaptainPalette.charcoal).foregroundStyle(CaptainPalette.chalk).navigationTitle(kL("match_details")).navigationBarTitleDisplayMode(.inline)
 .toolbar(.hidden, for:.tabBar)
 .sheet(isPresented:$goal){NavigationStack{qGoal(id:id)}.tint(qYellow)}
 .sheet(item:$correction){event in NavigationStack{qGoal(id:id,existing:event)}.tint(qYellow)}
 .fullScreenCover(isPresented:$scoreboard){PublicScoreboard(matchID:id)}
 .sheet(isPresented:$editing){NavigationStack{qNewMatch(existing:id)}.tint(qYellow)}
 .confirmationDialog(kL(confirm=="finish" ? "finish_confirm":"confirm_action"),isPresented:Binding(get:{!confirm.isEmpty},set:{if !$0{confirm=""}}),titleVisibility:.visible){Button(kL("confirm"),role:confirm=="delete" ? .destructive:nil){switch confirm{case "finish":q.setPhase(id,"final");case "reopen":q.setPhase(id,"live");case "cancel":q.setPhase(id,"cancelled");case "delete":q.deleteMatch(id);dismiss();default:break};confirm=""}.accessibilityIdentifier("confirm-action")}
 }
 private func liveActions(_ m: vM) -> some View {
  Group {
   Button { goal = true } label: { Label(kL("record_goal"),systemImage:"soccerball") }
    .buttonStyle(CaptainButtonStyle(filled:true)).accessibilityIdentifier("record-goal")
   Button { q.clock(id) } label: { Label(kL(m.running ? "pause" : "resume"),systemImage:m.running ? "pause.fill" : "play.fill") }
   Button { q.undo(id) } label: { Label(kL("undo_goal"),systemImage:"arrow.uturn.backward") }.disabled(m.events.isEmpty)
   Button { confirm = "finish" } label: { Label(kL("finish_match"),systemImage:"flag.checkered") }
    .accessibilityIdentifier("finish-match")
  }.buttonStyle(CaptainButtonStyle())
 }
 private func shareLabel(_ key: String) -> some View {
  Label(kL(key),systemImage:"square.and.arrow.up").font(.subheadline.bold()).padding(.vertical,7)
   .foregroundStyle(CaptainPalette.brass)
 }
 func inviteText(_ m:vM)->String {
  let opponent = m.rival.isEmpty && m.fixture == nil && m.rotation?.split != true ? kL("opponent_wanted") : q.sideName(m,away:true)
  return "\(q.sideName(m,away:false)) × \(opponent)\n\(regionalMatchDate(m.date))\n\(m.venue)\n\(kL("reply_organizer"))"
 }
 private func protocolText(_ match: vM) -> String {
  let roster = q.matchPlayers(match)
  let score = "\(q.sideName(match, away:false)) \(match.home) : \(match.away) \(q.sideName(match, away:true))"
  let goals = match.events.sorted { $0.minute < $1.minute }.map { event in
   let scorer = roster.first { $0.id == event.scorer }?.name ?? q.sideName(match,away:event.away)
   let assist = roster.first { $0.id == event.assist }.map { " · "+kL("assist")+" "+$0.name } ?? ""
   return "\(event.minute)′ · \(scorer)\(assist)"
  }
  let attendance = roster.filter { match.attendance.contains($0.id) }.map { player in
   guard let rotation = match.rotation else { return player.name }
   return "\(player.name) · \(clockLabel(Int(rotation.seconds(for:player.id,at:match.elapsed))))"
  }
  return ([score, regionalMatchDate(match.date), match.venue] + goals + ["", kL("participation")] + attendance).joined(separator:"\n")
 }
}
struct EventTape: View {
 @EnvironmentObject private var q: qN
 let match: vM
 let roster: [vP]
 let canEdit: Bool
 let edit: (vG) -> Void

 var body: some View {
  VStack(alignment:.leading,spacing:0) {
   HStack {
    Text(kL("captain_event_tape")).font(.system(.title2,design:.serif).weight(.black))
     .accessibilityAddTraits(.isHeader)
    Spacer()
    Image(systemName:"list.bullet.clipboard").accessibilityHidden(true)
   }
   .padding(14)
   ForEach(match.events.sorted { $0.minute < $1.minute }) { event in
    Rectangle().fill(CaptainPalette.charcoal.opacity(0.21)).frame(height:1)
    if canEdit {
     Button { edit(event) } label: { entry(event) }
      .buttonStyle(.plain)
      .accessibilityHint(kL("edit_goal"))
      .accessibilityIdentifier("edit-goal-" + event.id)
    } else { entry(event) }
   }
  }
  .foregroundStyle(CaptainPalette.charcoal)
  .background(CaptainPalette.paper)
  .clipShape(RoundedRectangle(cornerRadius:8))
 }

 private func entry(_ event: vG) -> some View {
  HStack(spacing:11) {
   Text("\(event.minute)′").font(.system(.subheadline,design:.monospaced).weight(.black))
    .frame(width:37,alignment:.leading)
   Circle().fill(CaptainPalette.kit(event.away))
    .overlay { Circle().strokeBorder(CaptainPalette.charcoal.opacity(0.45)) }
    .frame(width:11,height:11).accessibilityHidden(true)
   VStack(alignment:.leading,spacing:3) {
    Text(roster.first { $0.id == event.scorer }?.name ?? q.sideName(match,away:event.away)).font(.subheadline.weight(.heavy))
    if let player = roster.first(where:{ $0.id == event.assist }) {
     Text(kL("assist") + " · " + player.name).font(.caption)
    }
   }
   Spacer()
   if canEdit { Image(systemName:"pencil").font(.subheadline.weight(.semibold)).accessibilityHidden(true) }
  }
  .padding(.horizontal,14).padding(.vertical,8).frame(minHeight:49).contentShape(Rectangle())
 }
}
struct qRosterRow: View {
 @EnvironmentObject private var q: qN
 let m: vM
 let p: vP
 @State private var choosingReply = false

 private var reply: vR { q.response(m,p) }
 private var assignment: RotationPlayer? { m.rotation?.players.first { $0.id == p.id } }
 private var canEdit: Bool { (q.isHost || q.own.contains(p.person)) && (m.phase == "planned" || m.phase == "live") }

 private var detail: String {
  if m.phase == "final" {
   guard m.attendance.contains(p.id) else { return kL("not_attended") }
   if let rotation = m.rotation {
    return kL("attended") + " · " + clockLabel(Int(rotation.seconds(for:p.id,at:m.elapsed)))
   }
   return kL("attended")
  }
  let starter = m.phase == "live" && assignment != nil
      ? (m.rotation?.active.contains(p.id) ?? false) : (assignment?.starter ?? reply.starter)
  if let assignment {
   return q.sideName(m,away:assignment.away) + " · " + kL(starter ? "starter" : "bench")
  }
  if let fixture = m.fixture {
   let isAway = q.values(vP.self,"player",team:fixture.away.id).contains { $0.id == p.id }
   return q.sideName(m,away:isAway)
  }
  return kL(starter ? "starter" : "bench")
 }

 var body: some View {
  HStack {
   Text("\(p.number)").font(.headline.monospacedDigit()).foregroundStyle(qYellow).frame(width:35)
   VStack(alignment:.leading,spacing:4) {
    Text(p.name).font(.headline)
    Text(detail).font(.caption).foregroundStyle(.secondary)
   }
   Spacer()
   if canEdit {
    Button { choosingReply = true } label: {
     HStack {
      Text(kL(reply.answer))
      Image(systemName:"chevron.down")
     }
     .font(.caption.bold()).foregroundStyle(reply.answer == "going" ? qGreen : qYellow)
     .padding(12).background(.white.opacity(0.05),in:Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("rsvp-"+p.name)
    .confirmationDialog(kL("rsvp_lineup"),isPresented:$choosingReply,titleVisibility:.visible) {
     ForEach(vR.answers,id:\.self) { answer in
      Button(kL(answer)) { q.rsvp(m,p,answer) }
       .accessibilityIdentifier("reply-option-"+answer)
     }
     if q.isHost, m.phase == "planned", assignment == nil {
      Button(kL(reply.starter ? "move_bench" : "move_start")) { q.rsvp(m,p,reply.answer,starter:!reply.starter) }
     }
    }
   } else if q.isHost, m.phase == "final",
             (m.rotation?.seconds(for:p.id,at:m.elapsed) ?? 0) == 0 {
    let present = m.attendance.contains(p.id)
    Button(kL(present ? "not_attended" : "attended")) {
     q.correctAttendance(m.id,player:p,attended:!present)
    }
    .font(.caption.bold())
    .accessibilityIdentifier("correct-attendance-"+p.id)
   }
  }
  .padding(15)
  .overlay(alignment:.bottom) { Rectangle().fill(CaptainPalette.chalk.opacity(0.14)).frame(height:1) }
 }
}
struct qGoal: View {
 @EnvironmentObject private var q: qN
 @Environment(\.dismiss) private var dismiss
 let id: String
 var existing: vG? = nil
 @State private var away = false
 @State private var scorer = ""
 @State private var assist = ""
 @State private var minute = 0
 @State private var confirmDelete = false

 var body: some View {
  Form {
   if let match = q.match(id) {
    let players = q.goalPlayers(match, away: away)
    Picker(kL("goal_side"), selection: $away) {
     Text(q.sideName(match, away:false)).tag(false)
     Text(q.sideName(match, away:true)).tag(true)
    }
    .accessibilityIdentifier("goal-side")
    if !players.isEmpty {
     Picker(kL("scorer"), selection:$scorer) {
      Text(kL("unassigned")).tag("")
      ForEach(players) { Text($0.name).tag($0.id) }
     }
     .accessibilityIdentifier("goal-scorer")
     Picker(kL("assist"), selection:$assist) {
      Text(kL("none")).tag("")
      ForEach(players.filter { $0.id != scorer }) { Text($0.name).tag($0.id) }
     }
     .accessibilityIdentifier("goal-assist")
    }
    Stepper("\(kL("minute")) · \(minute)", value:$minute, in:0...240)
    Button(kL(existing == nil ? "record_goal" : "save")) {
     if q.saveGoal(id,eventID:existing?.id,scorer:scorer,assist:assist,away:away,minute:minute) { dismiss() }
    }.accessibilityIdentifier("save-goal")
    if existing != nil {
     Button(kL("delete_goal"),role:.destructive) { confirmDelete = true }
      .accessibilityIdentifier("delete-goal")
    }
   }
  }
  .navigationTitle(kL(existing == nil ? "record_goal" : "edit_goal"))
  .onAppear {
   away = existing?.away ?? false
   scorer = existing?.scorer ?? ""
   assist = existing?.assist ?? ""
   minute = existing?.minute ?? min(240, Int((q.match(id)?.clock() ?? 0)/60))
  }
  .onChange(of:away) { _, value in
   if let match = q.match(id) {
    let ids = Set(q.goalPlayers(match,away:value).map(\.id))
    if !ids.contains(scorer) { scorer = "" }
    if !ids.contains(assist) { assist = "" }
   }
  }
  .onChange(of:scorer) { _, value in if value == assist { assist = "" } }
  .confirmationDialog(kL("delete_goal"),isPresented:$confirmDelete,titleVisibility:.visible) {
   Button(kL("delete_goal"),role:.destructive) {
    if let existing { q.removeGoal(id,eventID:existing.id);dismiss() }
   }.accessibilityIdentifier("confirm-delete-goal")
  }
  .toolbar { ToolbarItem(placement:.cancellationAction) { Button(kL("cancel")) { dismiss() } } }
 }
}

struct qSeason:View {
 @EnvironmentObject var q:qN;@State var year=Calendar.current.component(.year,from:Date())
 var years:[Int]{Array(Set(q.matches.map{Calendar.current.component(.year,from:$0.date)}+[Calendar.current.component(.year,from:Date())])).sorted(by:>)}
 var matches:[vM]{q.matches.filter{$0.phase=="final" && $0.fixture==nil && Calendar.current.component(.year,from:$0.date)==year}}
 var body:some View{ScrollView{VStack(alignment:.leading,spacing:20){HStack{Text(kL("season_story")).font(.largeTitle.bold());Spacer();Picker(kL("season"),selection:$year){ForEach(years,id:\.self){y in Text(String(y)).tag(y)}}.tint(qYellow)}
  if q.team != nil {
   qCard {
    NavigationLink { LeagueDirectory() } label: { Label(kL("leagues"),systemImage:"trophy.fill") }
     .accessibilityIdentifier("league-directory")
    NavigationLink { ParticipationReport(matches:matches,roster:q.players) } label: {
     Label(kL("participation_awards"),systemImage:"person.2.wave.2")
    }
   }
  }
  qCard{qTag(text:kL("team_record"),icon:"chart.bar.fill");HStack(spacing:25){qStat(n:matches.count,key:"matches");qStat(n:matches.filter{$0.home>$0.away}.count,key:"wins");qStat(n:matches.filter{$0.home==$0.away}.count,key:"draws");qStat(n:matches.filter{$0.home<$0.away}.count,key:"losses")};Divider();HStack{Label(kL("goals_for"),systemImage:"soccerball");Spacer();Text("\(matches.reduce(0){$0+$1.home})").bold()};HStack{Text(kL("goals_against"));Spacer();Text("\(matches.reduce(0){$0+$1.away})").foregroundStyle(.secondary)}}
  Text(kL("player_stats")).font(.title2.bold());Text(kL("stats_hint")).font(.caption).foregroundStyle(.secondary)
  if matches.isEmpty{qEmpty(title:"season_empty",detail:"finish_to_see",icon:"chart.xyaxis.line")}
  ForEach(Array(kQ.ranks(q.players,matches).enumerated()),id:\.element.id){i,s in HStack{Text(String(format:"%02d",i+1)).font(.title2.bold()).foregroundStyle(qGreen).frame(width:40);VStack(alignment:.leading,spacing:4){Text(s.name).font(.headline);Text("\(s.games) "+kL(s.games==1 ? "appearance_one":"appearances")).font(.caption).foregroundStyle(.secondary)};Spacer();VStack{Text("\(s.goals)").font(.title2.bold()).foregroundStyle(qYellow);Text(kL("goals")).font(.caption2)};VStack{Text("\(s.assists)").font(.title2.bold());Text(kL("assists")).font(.caption2)}.padding(.leading,14)}.padding(18).background(qDark,in:RoundedRectangle(cornerRadius:20))}
 }.padding(20).frame(maxWidth:1100).frame(maxWidth:.infinity)}.background(qInk).navigationBarTitleDisplayMode(.inline)}
}
struct qStat:View{let n:Int;let key:String;var body:some View{VStack(alignment:.leading,spacing:5){Text("\(n)").font(.system(size:32,weight:.heavy,design:.rounded)).foregroundStyle(qYellow);Text(kL(key)).font(.caption).foregroundStyle(.secondary)}.frame(maxWidth:.infinity,alignment:.leading)}}

struct qChat:View {
 @EnvironmentObject var q:qN;@State var text="";@State var review=false;@State var reporting:vH?;@FocusState var composing:Bool
 var visible:[vH]{q.messages.filter{h in !q.a.blocked.contains(h.author) && !q.a.hidden.contains(h.id) && (h.status=="approved" || q.own.contains(h.author))}}
 var body:some View{ScrollView{VStack(alignment:.leading,spacing:18){
  HStack{VStack(alignment:.leading,spacing:5){Text(kL("team_room")).font(.largeTitle.bold());Text(kL("chat_hint")).font(.subheadline).foregroundStyle(.secondary)};Spacer();if q.isHost{Button{review=true}label:{Image(systemName:"checkmark.shield.fill").font(.title2).frame(width:44,height:44)}.accessibilityLabel(kL("moderation"))}}
  qCard{HStack{Image(systemName:"person.crop.circle.fill").font(.largeTitle).foregroundStyle(qGreen);VStack(alignment:.leading){Text(q.a.profile.isEmpty ? kL("profile_required"):q.a.profile).font(.headline);Text(kL(q.cloudOn ? q.syncKey:"local_room")).font(.caption).foregroundStyle(.secondary)}};NavigationLink(kL("profile_sync")){qSettings()};if q.isHost{Button{Task{await q.bridge.invite()}}label:{Label(kL("invite_team"),systemImage:"person.badge.plus")}.disabled(q.busy)}}
  if visible.isEmpty{qEmpty(title:"room_empty",detail:"room_empty_hint",icon:"bubble.left.and.text.bubble.right")}
  ForEach(visible){h in qCard{HStack{Text(h.name).font(.headline).foregroundStyle(qYellow);Spacer();Text(h.date,format:.dateTime.hour().minute()).font(.caption).foregroundStyle(.secondary);Menu{if !q.own.contains(h.author){Button(kL("report_message")){reporting=h};Button(kL("block_person"),role:.destructive){q.block(h)}};if q.isHost{Button(kL("remove_message"),role:.destructive){q.moderate(h,false)};if h.author != q.me{Button(kL("remove_member"),role:.destructive){Task{await q.bridge.ban(h)}}}}}label:{Image(systemName:"ellipsis").frame(width:44,height:44)}.accessibilityLabel(kL("message_actions"))};Text(h.text);if h.status != "approved"{Text(kL(h.status=="pending" ? "awaiting_review":"message_rejected")).font(.caption).foregroundStyle(.secondary)}}}
  if q.team != nil {qCard{TextField(kL("message_hint"),text:$text,axis:.vertical).lineLimit(2...6).focused($composing).accessibilityIdentifier("chat-text");HStack{Text(kL("no_links")).font(.caption).foregroundStyle(.secondary);Spacer();Button(kL("submit_review")){if q.post(text){text="";composing=false}}.bold().disabled(text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).accessibilityIdentifier("send-message")}}}
 }.padding(20).frame(maxWidth:1000).frame(maxWidth:.infinity)}.background(qInk).navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
 .sheet(isPresented:$review){NavigationStack{qModeration()}.tint(qYellow)}
 .sheet(item:$reporting){h in NavigationStack{qReport(h:h)}.tint(qYellow)}
 }
}
struct qReport:View {
 @EnvironmentObject var q:qN;@Environment(\.dismiss) var dismiss;let h:vH;@State var reason="report_abuse"
 var body:some View{Form{Section{Text(h.text)};Picker(kL("reason"),selection:$reason){ForEach(["report_abuse","report_spam","report_privacy","report_other"],id:\.self){Text(kL($0)).tag($0)}};Button(kL("send_report")){q.report(h,reason);dismiss()}}.navigationTitle(kL("report_message")).toolbar{ToolbarItem(placement:.cancellationAction){Button(kL("cancel")){dismiss()}}}}
}
struct qModeration:View {
 @EnvironmentObject var q:qN;@Environment(\.dismiss) var dismiss
 var pending:[vH]{q.messages.filter{$0.status=="pending"}}
 var body:some View{List{Section(kL("pending_review")){if pending.isEmpty{Text(kL("review_clear"))};ForEach(pending){h in VStack(alignment:.leading,spacing:12){Text(h.name).font(.headline);Text(h.text);HStack{Button(kL("approve")){q.moderate(h,true)}.buttonStyle(.borderedProminent).tint(qGreen);Button(kL("reject"),role:.destructive){q.moderate(h,false)}.buttonStyle(.bordered)}}.padding(.vertical,8)}};Section(kL("reports")){ForEach(q.reports.filter{!$0.resolved}){f in VStack(alignment:.leading,spacing:10){Text(kL(f.reason)).font(.headline);Text(q.messages.first{$0.id==f.message}?.text ?? kL("message_removed"));HStack{Button(kL("remove_message")){q.resolve(f,remove:true)}.buttonStyle(.bordered);Button(kL("dismiss_report")){q.resolve(f,remove:false)}.buttonStyle(.bordered)}}}}}.navigationTitle(kL("moderation")).toolbar{ToolbarItem(placement:.confirmationAction){Button(kL("done")){dismiss()}}}}
}

struct qSettings:View {
 @EnvironmentObject var q:qN;@Environment(\.dismiss) var dismiss;@State var profile="";@State var confirm="";@State var export:URL?;@State var pick=false
 var body:some View{Form{
  Section(kL("your_profile")){TextField(kL("display_name"),text:$profile).accessibilityIdentifier("profile-name");Button(kL("save_profile")){q.a.profile=String(profile.trimmingCharacters(in:.whitespacesAndNewlines).prefix(40));q.save(schedule:false)}.accessibilityIdentifier("save-profile")}
  Section{Text(kL("Choose a file to open, or send a copy directly to someone. Changes stay on this device until you share again."));Button(kL("Share a copy")){Task{await q.bridge.invite()}}.disabled(q.team==nil);Button(kL("Open a shared file")){pick=true}}
  Section{Button(kL("enable_reminders")){Task{await q.allowNotices()}};if q.a.notifications{Button(kL("disable_reminders")){q.noticeEpoch += 1;q.a.notifications=false;UNUserNotificationCenter.current().removeAllPendingNotificationRequests();q.save(schedule:false)}}}header:{Text(kL("reminders"))}footer:{Text(kL("reminders_detail"))}
  Section(kL("data_privacy")){NavigationLink(kL("widgets")){qWidgetGuide()};NavigationLink(kL("privacy_policy")){qPolicy()};NavigationLink(kL("community_rules")){qRules()};Button(kL("export_data")){export=q.export()};if let u=export{ShareLink(kL("share_export"),item:u)};if !q.a.blocked.isEmpty{NavigationLink(kL("blocked_people")){List{ForEach(q.a.blocked,id:\.self){id in Button(kL("unblock")+" · "+q.alias(id)){q.a.blocked.removeAll{$0==id};q.save(schedule:false)}}}.navigationTitle(kL("blocked_people"))}}}
  Section{if q.isHost{Button(kL("delete_team"),role:.destructive){confirm="team"}};if q.zone?.shared==true{Button(kL("leave_team"),role:.destructive){confirm="leave"}};Button(kL("delete_profile"),role:.destructive){confirm="profile"}}footer:{Text(kL("deletion_detail"))}.disabled(q.busy)
  Section{Text("\(betapeladoName) · 1.2.4 (1427)").font(.caption).accessibilityIdentifier("settings-app-name");Text(kL("free_forever")).font(.caption).foregroundStyle(.secondary)}
 }.navigationTitle(kL("settings")).onAppear{profile=q.a.profile}.toolbar{ToolbarItem(placement:.confirmationAction){Button(kL("done")){dismiss()}}}
 .confirmationDialog(kL("deletion_confirm"),isPresented:Binding(get:{!confirm.isEmpty},set:{if !$0{confirm=""}}),titleVisibility:.visible){Button(kL("delete_permanently"),role:.destructive){let op=confirm;confirm="";Task{if op=="team"{await q.bridge.deleteTeam()}else if op=="leave"{await q.bridge.leave()}else{await q.bridge.deleteProfile()}}}}
 .fileImporter(isPresented:$pick,allowedContentTypes:[.json]){if case let .success(u)=$0{q.bridge.receive(u)}}.sheet(item:$q.share){PitchAttachmentPanel(item:$0)}
 }
}
struct qJoin:View {
 @EnvironmentObject var q:qN;@State private var pick=false
 var body:some View{Form{Text(kL("Choose a file to open, or send a copy directly to someone. Changes stay on this device until you share again."));Button(kL("Open a shared file")){pick=true}}.fileImporter(isPresented:$pick,allowedContentTypes:[.json]){if case let .success(u)=$0{q.bridge.receive(u)}}}
}
struct qPolicy:View {var body:some View{ScrollView{VStack(alignment:.leading,spacing:22){Label(kL("privacy_policy"),systemImage:"hand.raised.fill").font(.largeTitle.bold()).foregroundStyle(qYellow);Text(kL("privacy_local"));Text(kL("Choose a file to open, or send a copy directly to someone. Changes stay on this device until you share again."));Text(kL("privacy_permissions"));Text(kL("privacy_delete"));Text(kL("privacy_contact"))}.padding(25).frame(maxWidth:800).frame(maxWidth:.infinity)}.background(qInk).navigationTitle(kL("privacy_policy"))}}
struct qRules:View {var body:some View{ScrollView{VStack(alignment:.leading,spacing:22){Image(systemName:"checkmark.shield.fill").font(.system(size:50)).foregroundStyle(qGreen);Text(kL("community_rules")).font(.largeTitle.bold());Text(kL("rules_text"));Text(kL("rules_moderation"));Text(kL("rules_report"))}.padding(25).frame(maxWidth:800).frame(maxWidth:.infinity)}.background(qInk)}}

struct qWidgetGuide:View {
 @EnvironmentObject var q:qN
 var body:some View{ScrollView{VStack(alignment:.leading,spacing:20){
  Text(kL("widget_help")).foregroundStyle(.secondary)
  Text(kL("last_match")).font(.headline)
  wV(e:wE(date:.now,cache:vW.read()),mode:.systemSmall).padding(18).frame(width:170,height:180).background(qDark,in:RoundedRectangle(cornerRadius:24))
  Text(kL("next_match")).font(.headline)
  wV(e:wE(date:.now,cache:vW.read()),mode:.systemMedium).padding(18).frame(maxWidth:360).frame(height:180).background(qDark,in:RoundedRectangle(cornerRadius:24))
  Text(kL("team_record")).font(.headline)
  wV(e:wE(date:.now,cache:vW.read()),mode:.systemLarge).padding(20).frame(maxWidth:360).frame(height:360).background(qDark,in:RoundedRectangle(cornerRadius:24))
  Text(kL("lock_screen")).font(.headline)
  wV(e:wE(date:.now,cache:vW.read()),mode:.accessoryRectangular).padding(14).frame(maxWidth:250).background(qDark,in:RoundedRectangle(cornerRadius:18))
 }.padding(22).frame(maxWidth:850).frame(maxWidth:.infinity)}.background(qInk).navigationTitle(kL("widgets"))}
}
