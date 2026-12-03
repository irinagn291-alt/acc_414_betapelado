import SwiftUI
import WidgetKit
import ActivityKit

private let wD=Color(red:0.039,green:0.165,blue:0.102)
private let wY=Color(red:1,green:0.875,blue:0)
struct wE:TimelineEntry {var date:Date;var cache:vW}
struct wP:TimelineProvider {
 func placeholder(in context:Context)->wE {wE(date:.now,cache:vW())}
 func getSnapshot(in context:Context,completion:@escaping(wE)->Void){completion(wE(date:.now,cache:vW.read()))}
 func getTimeline(in context:Context,completion:@escaping(Timeline<wE>)->Void){let now=Date();let saved=vW.read();var entries=[wE(date:now,cache:saved)];if let start=saved.nextDate,start>now {entries.append(wE(date:start,cache:saved))};completion(Timeline(entries:entries,policy:.after(now.addingTimeInterval(900))))}
}
struct wV:View {
 @Environment(\.widgetFamily) var nativeFamily;let e:wE;var mode:WidgetFamily?=nil
 var family:WidgetFamily{mode ?? nativeFamily}
 var body:some View {Group{switch family {
 case .accessoryInline:if let d=e.cache.nextDate,d>e.date{Text(kL("pelada_in")+" ")+Text(d,style:.relative)}else{Text(kL("no_next"))}
 case .accessoryCircular:if let d=e.cache.nextDate,d>e.date{Gauge(value:min(d.timeIntervalSince(e.date)/86400,1)){Image(systemName:"soccerball")}currentValueLabel:{Text(regionalHours(max(1,Int(ceil(d.timeIntervalSince(e.date)/3600)))))}.gaugeStyle(.accessoryCircular)}else{Image(systemName:"soccerball").font(.title)}
 case .accessoryRectangular:VStack(alignment:.leading){Text(e.cache.team).font(.headline);if let d=e.cache.nextDate,d>e.date{HStack{Text(kL("pelada_in"));Text(d,style:.relative)}}else{Text(kL("no_next"))}}
 case .systemSmall:small
 case .systemLarge:large
 default:medium
 }}.environment(\.locale,kLocale).containerBackground(for:.widget){wD}.foregroundStyle(.white)}
 var title:some View{HStack{Image(systemName:"soccerball").foregroundStyle(wY);Text(e.cache.team).font(.caption.bold()).lineLimit(1);Spacer()}}
 var small:some View{VStack(alignment:.leading,spacing:10){title;Text(kL("last_match")).font(.caption2).foregroundStyle(.white.opacity(0.6));if let d=e.cache.lastDate{Text("\(e.cache.lastHome) : \(e.cache.lastAway)").font(.system(size:36,weight:.heavy,design:.rounded)).foregroundStyle(wY);Text(e.cache.lastRival.isEmpty ? kL("open_game"):e.cache.lastRival).font(.caption).lineLimit(1);Text(d,format:.dateTime.day().month()).font(.caption2).foregroundStyle(.secondary)}else{Spacer();Text(kL("no_result")).font(.headline);Text(kL("finish_to_see")).font(.caption2).foregroundStyle(.secondary);Spacer()}}}
 var medium:some View{HStack(spacing:18){VStack(alignment:.leading,spacing:8){title;Text(kL("next_match")).font(.caption2).foregroundStyle(.secondary);if let d=e.cache.nextDate,d>e.date{Text(e.cache.nextRival.isEmpty ? kL("open_game"):e.cache.nextRival).font(.headline).lineLimit(1);Text(d,format:.dateTime.weekday(.abbreviated).hour().minute()).font(.subheadline).foregroundStyle(wY);Text(e.cache.venue.isEmpty ? kL("venue_tbd"):e.cache.venue).font(.caption2).lineLimit(1)}else{Text(kL("no_next")).font(.headline);Text(kL("plan_next")).font(.caption).foregroundStyle(.secondary)}};if let d=e.cache.nextDate,d>e.date{Spacer(minLength:0);VStack(spacing:7){Image(systemName:"person.3.fill").font(.title2).foregroundStyle(wY);Text("\(e.cache.going)/\(e.cache.capacity)").font(.title2.bold());Text(kL("confirmed")).font(.caption2)}}}}
 var large:some View{VStack(alignment:.leading,spacing:14){title;HStack{Text(kL("team_record")).font(.headline);Spacer();Label("\(e.cache.streak) "+kL(e.cache.streak==1 ? "week_one":"weeks"),systemImage:"flame.fill").font(.caption).foregroundStyle(wY)};HStack{metric(e.cache.games,"matches");metric(e.cache.wins,"wins");metric(e.cache.draws,"draws");metric(e.cache.losses,"losses")};Divider();Text(kL("player_stats")).font(.subheadline.bold());if e.cache.leaders.isEmpty{Text(kL("finish_to_see")).font(.caption).foregroundStyle(.secondary)}else{ForEach(e.cache.leaders,id:\.self){Text($0).font(.subheadline).lineLimit(1)}};Spacer(minLength:0);Divider();if let d=e.cache.nextDate,d>e.date{HStack{Text(kL("next_match")).font(.caption);Spacer();Text(d,format:.dateTime.day().month().hour().minute()).font(.caption).foregroundStyle(wY)}}else{Text(kL("no_next")).font(.caption).foregroundStyle(.secondary)}}}
 func metric(_ n:Int,_ key:String)->some View{VStack(alignment:.leading){Text("\(n)").font(.title2.bold()).foregroundStyle(wY);Text(kL(key)).font(.caption2).foregroundStyle(.secondary)}.frame(maxWidth:.infinity,alignment:.leading)}
}
struct wMain:Widget {
 let kind="LumePitchGlance"
 var body:some WidgetConfiguration{StaticConfiguration(kind:kind,provider:wP()){e in wV(e:e)}.configurationDisplayName(kL("widget_name")).description(kL("widget_detail")).supportedFamilies([.systemSmall,.systemMedium,.systemLarge,.accessoryInline,.accessoryCircular,.accessoryRectangular])}
}
struct wLive:Widget {
 var body:some WidgetConfiguration {ActivityConfiguration(for:vCount.self){c in
  HStack(spacing:16){Image(systemName:"soccerball").font(.largeTitle).foregroundStyle(wY);VStack(alignment:.leading,spacing:5){Text(c.attributes.team).font(.headline);Text(c.state.rival.isEmpty ? kL("open_game"):c.state.rival).font(.subheadline);Text(c.state.venue).font(.caption).foregroundStyle(.secondary)};Spacer();count(c.state.date).font(.title2.bold()).foregroundStyle(wY).frame(maxWidth:130)}.padding(20).activityBackgroundTint(wD).activitySystemActionForegroundColor(wY)
 } dynamicIsland:{c in DynamicIsland {
  DynamicIslandExpandedRegion(.leading){Image(systemName:"soccerball").font(.title).foregroundStyle(wY)}
  DynamicIslandExpandedRegion(.trailing){count(c.state.date).foregroundStyle(wY).font(.title2.bold())}
  DynamicIslandExpandedRegion(.bottom){VStack(alignment:.leading,spacing:5){Text(c.attributes.team).font(.headline);Text(c.state.rival.isEmpty ? kL("open_game"):c.state.rival).font(.subheadline);Text(c.state.venue).font(.caption).foregroundStyle(.secondary)}.frame(maxWidth:.infinity,alignment:.leading)}
 } compactLeading:{Image(systemName:"soccerball").foregroundStyle(wY)} compactTrailing:{count(c.state.date).monospacedDigit().frame(width:60)} minimal:{Image(systemName:"soccerball").foregroundStyle(wY)}.keylineTint(wY)
 }}
 @ViewBuilder func count(_ d:Date)->some View{if d>Date(){Text(timerInterval:Date()...d,countsDown:true,showsHours:true).monospacedDigit()}else{Text(kL("kickoff"))}}
}
#if WIDGET
@main struct wBundle:WidgetBundle {var body:some Widget{wMain();wLive()}}
#endif
