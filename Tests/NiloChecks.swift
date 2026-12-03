import XCTest

final class nChecks:XCTestCase {
 func testFileAttendanceChoicesRoundTrip() throws {
  for answer in ["going","maybe","declined"] {
   let response=vR(id:"fixture-player",match:"fixture",player:"player",answer:answer)
   let entry=vE(response,id:response.id,team:"test-team",kind:"reply",author:"participant")
   let copy=try JSONDecoder().decode(vE.self,from:JSONEncoder().encode(entry))
   let imported=try XCTUnwrap(copy.get(vR.self))
   XCTAssertTrue(vR.answers.contains(imported.answer));XCTAssertEqual(imported,response)
  }
  XCTAssertFalse(vR.answers.contains("organizer"))
 }
 func test01MergeRetainsIndependentEditsAndTombstones() {
  let p=vP(name:"A");let b=vP(name:"B")
  var a=vE(p,id:p.id,team:"t",kind:"player",author:"x");var d=a;d.deleted=true;d.stamp=a.stamp.addingTimeInterval(1)
  let z=vE(b,id:b.id,team:"t",kind:"player",author:"y")
  XCTAssertEqual(kQ.merge([a,z],[d]).count,2)
  XCTAssertTrue(kQ.merge([a,z],[d]).first{$0.id==p.id}!.deleted)
  a.stamp=d.stamp.addingTimeInterval(2)
  XCTAssertFalse(kQ.merge([d],[a]).first!.deleted)
  XCTAssertEqual(kQ.merge([a],[z]),kQ.merge([z],[a]))
 }
 func test02SeasonUsesFinalProtocolsAndFrozenAttendance() {
  let p=vP(name:"A");let b=vP(name:"B");var m=vM(rival:"R",date:.now,venue:"V")
  m.events=[vG(minute:12,scorer:p.id,assist:b.id),vG(minute:14,away:true),vG(minute:21,scorer:p.id)]
  m.attendance=[p.id,b.id]
  XCTAssertEqual(kQ.ranks([p,b],[m]).first?.goals,0)
  m.phase="final";let r=kQ.ranks([p,b],[m]);XCTAssertEqual(m.home,2);XCTAssertEqual(m.away,1)
  XCTAssertEqual(r.first?.goals,2);XCTAssertEqual(r.first?.wins,1);XCTAssertEqual(r.last?.assists,1);XCTAssertEqual(r.last?.games,1)
 }
 func test03ClockPersistsElapsedTime() throws {
  let t=Date(timeIntervalSince1970:1_000_000);var m=vM(rival:"R",date:t,venue:"V")
  m.started=t;m.running=true;m.elapsed=30
  XCTAssertEqual(m.clock(t.addingTimeInterval(65)),95)
  let saved=try JSONEncoder().encode(m);let restored=try JSONDecoder().decode(vM.self,from:saved)
  XCTAssertEqual(restored.clock(t.addingTimeInterval(70)),100)
  m.elapsed=m.clock(t.addingTimeInterval(70));m.running=false
  XCTAssertEqual(m.clock(t.addingTimeInterval(700)),100)
 }
 func test04WeeklyStreakAndMissedWeek() {
  var c=Calendar(identifier:.iso8601);c.timeZone = .current
  let now=Date();let thisWeek=c.dateInterval(of:.weekOfYear,for:now)!.start
  var a=vM(rival:"R",date:thisWeek,venue:"V");a.phase="final"
  var b=a;b.id=kID();b.date=c.date(byAdding:.weekOfYear,value:-1,to:thisWeek)!
  var d=a;d.id=kID();d.date=c.date(byAdding:.weekOfYear,value:-3,to:thisWeek)!
  XCTAssertEqual(kQ.streak([a,b,d],now:now),2)
  XCTAssertEqual(kQ.streak([b,d],now:now),1)
  XCTAssertEqual(kQ.streak([d],now:now),0)
 }
 func test05ChatFilterAndScorerValidation() {
  XCTAssertFalse(kQ.safe("https://example.org"));XCTAssertFalse(kQ.safe("name@example.org"));XCTAssertFalse(kQ.safe(" "))
  XCTAssertFalse(kQ.safe(String(repeating:"x",count:501)));XCTAssertTrue(kQ.safe("Jogo às 18h?"))
  XCTAssertFalse(kQ.validGoal(vG(minute:1,scorer:"a",assist:"a")))
  XCTAssertTrue(kQ.validGoal(vG(minute:1,scorer:"a",assist:"b")))
 }
 func test06FullLocalRoundTrip() throws {
  var a=vA();let t=vT(name:"Team",organizer:a.identity);let p=vP(name:"Player");let h=vH(author:a.identity,name:"Name",text:"Hello")
  a.selected=t.id;a.entries=[vE(t,id:t.id,team:t.id,kind:"team",author:a.identity),vE(p,id:p.id,team:t.id,kind:"player",author:a.identity),vE(h,id:h.id,team:t.id,kind:"chat",author:a.identity)]
  let r=try JSONDecoder().decode(vA.self,from:JSONEncoder().encode(a));XCTAssertEqual(r.entries,a.entries);XCTAssertEqual(r.selected,t.id)
 }
 func test07SixClubScheduleGoalCorrectionAndCSV() throws {
  let clubs = ["Alba", "Beco", "Costa", "Duna", "Estrela", "Fonte"].map { LeagueClub(id:$0, name:$0) }
  let season = LeagueSeason(id:"season",name:"Friday Six",templateID:"cup_friday-1",clubs:clubs)
  let kickoff = Date(timeIntervalSince1970:1_800_000_000)
  let games = season.schedule(firstKickoff:kickoff, venue:"Field")
  XCTAssertEqual(games.count,15)
  XCTAssertEqual(Set(TournamentTemplate.catalog.map(\.id)).count,24)
  XCTAssertEqual(season.standings(games).map(\.played),Array(repeating:0,count:6))
  for round in 1...5 {
   XCTAssertEqual(Set(games.compactMap(\.fixture).filter { $0.round == round }.flatMap { [$0.home.id,$0.away.id] }).count,6)
  }
  let pairs = games.compactMap(\.fixture).map { Set([$0.home.id,$0.away.id]) }
  XCTAssertEqual(Set(pairs).count,15)
  let returnSeason = LeagueSeason(id:"return",name:"Home and away",templateID:"cup_friday-2",clubs:clubs)
  let returnGames = returnSeason.schedule(firstKickoff:kickoff,venue:"").compactMap(\.fixture)
  XCTAssertEqual(returnGames.count,30)
  XCTAssertEqual(returnGames[0].home,returnGames[15].away)
  XCTAssertEqual(returnGames[0].away,returnGames[15].home)
  let odd = LeagueSeason(id:"odd",name:"Five clubs",templateID:"cup_festival-1",clubs:Array(clubs.prefix(5)))
  let oddGames = odd.schedule(firstKickoff:kickoff,venue:"")
  XCTAssertEqual(oddGames.count,10)
  XCTAssertEqual(Set(oddGames.map(\.date)).count,10)

  let alex = vP(name:"Alex",role:"fwd")
  let rafa = vP(name:"Rafa",role:"mid")
  var finalGames = games.map { match -> vM in var match = match; match.phase = "final"; return match }
  let albaGames = finalGames.indices.filter { finalGames[$0].fixture?.home.id == "Alba" || finalGames[$0].fixture?.away.id == "Alba" }
  for index in albaGames.prefix(2) {
   let away = finalGames[index].fixture?.away.id == "Alba"
   var rotation = MatchRotation(players:[alex,rafa].map { RotationPlayer(id:$0.id,role:$0.role,away:away,starter:true) })
   rotation.begin(at:0)
   rotation.close(at:1800)
   finalGames[index].rotation = rotation
   finalGames[index].attendance = [alex.id,rafa.id]
   finalGames[index].elapsed = 1800
   finalGames[index].events = [vG(minute:12, scorer:alex.id, assist:rafa.id, away:away)]
  }
  XCTAssertEqual(season.standings(finalGames).first?.club.name,"Alba")
  XCTAssertEqual(season.standings(finalGames).first?.points,9)
  XCTAssertEqual(kQ.ranks([alex,rafa],finalGames).first?.goals,2)
  XCTAssertTrue(PairChemistry.report(finalGames).first?.achievement == true)
  let changed = try XCTUnwrap(albaGames.first)
  finalGames[changed].events.removeAll()
  XCTAssertEqual(season.standings(finalGames).first?.points,7)
  XCTAssertEqual(kQ.ranks([alex,rafa],finalGames).first?.goals,1)
  XCTAssertFalse(PairChemistry.report(finalGames).first?.achievement == true)
  XCTAssertEqual(finalGames[changed].home + finalGames[changed].away,0)
  let csv = season.csv(finalGames)
  XCTAssertTrue(csv.contains(#""Alba","5","1","4","0","1","0","1","7""#))
  XCTAssertEqual(csv.components(separatedBy:"\r\n").count,8)
 }

 func test08FormationMinutesPriorityAndSubstitutions() throws {
  XCTAssertEqual(Formation.catalog.count,36)
  XCTAssertEqual(Set(Formation.catalog.map(\.id)).count,36)
  XCTAssertEqual(Set(Formation.catalog.map(\.size)),Set(4...8))
  let roster = ["gk","gk","def","def","mid","mid","fwd","fwd","fwd","fwd"].enumerated().map {
   vP(id:"p\($0.offset)",name:"Player \($0.offset)",role:$0.element)
  }
  let shape = try XCTUnwrap(Formation.catalog.first { $0.id == "1-1-1" })
  var plan = MatchRotation.plan(players:roster,starters:Set(roster.map(\.id)),fixedAway:nil,
                                priorSeconds:["p6":4000,"p7":2000],formation:shape)
  for away in [false,true] {
   XCTAssertEqual(Set(plan.players.filter { $0.starter && $0.away == away }.map(\.role)),Set(shape.roles))
  }
  XCTAssertFalse(plan.players.first { $0.id == "p6" }?.starter == true)
  XCTAssertFalse(plan.players.first { $0.id == "p7" }?.starter == true)
  plan.begin(at:0)
  XCTAssertEqual(plan.nextDue,600)
  let swap = try XCTUnwrap(plan.queue(at:600).first)
  XCTAssertTrue(plan.substitute(out:swap.outgoing,in:swap.incoming,at:600))
  XCTAssertEqual(plan.seconds(for:swap.outgoing,at:900),600)
  XCTAssertEqual(plan.seconds(for:swap.incoming,at:900),300)
  XCTAssertFalse(plan.substitute(out:swap.outgoing,in:swap.incoming,at:900))
  let active = plan.active
  plan.close(at:1200)
  XCTAssertTrue(plan.active.isEmpty)
  XCTAssertEqual(plan.completedHalfChallenge(at:1200,matchMinutes:20,participants:roster.map(\.id)),9)
  plan.resumeAfterFinal(at:1200)
  XCTAssertEqual(plan.active,active)
  XCTAssertEqual(try JSONDecoder().decode(MatchRotation.self,from:JSONEncoder().encode(plan)),plan)
 }

 func test08aLegacyMatchReadsWithoutLeagueOrRotation() throws {
  var match = vM(rival:"Friends",date:.now,venue:"Field")
  match.events = [vG(minute:5, away:true)]
  let raw = try JSONSerialization.jsonObject(with:JSONEncoder().encode(match))
  let object = try XCTUnwrap(raw as? [String:Any])
  XCTAssertNil(object["fixture"])
  XCTAssertNil(object["rotation"])
  let decoded = try JSONDecoder().decode(vM.self,from:JSONSerialization.data(withJSONObject:object))
  XCTAssertEqual(decoded.away,1)
  XCTAssertNil(decoded.rotation)
 }

 func test08bEveryTournamentTemplateCreatesCompleteRounds() {
  let clubs = (1...6).map { LeagueClub(id:"team-\($0)",name:"Team \($0)") }
  let kickoff = Date(timeIntervalSince1970:1_800_000_000)
  for template in TournamentTemplate.catalog {
   let season = LeagueSeason(id:"league",name:template.id,templateID:template.id,clubs:clubs)
   let schedule = season.schedule(firstKickoff:kickoff,venue:"Field")
   let rounds = Dictionary(grouping:schedule) { $0.fixture?.round }
   XCTAssertEqual(rounds.count,5 * template.legs)
   XCTAssertEqual(Set(schedule.map(\.date)).count,15 * template.legs)
   XCTAssertTrue(schedule.allSatisfy { $0.minutes == template.minutes && $0.date >= kickoff })
   for games in rounds.values {
    let ids = games.compactMap(\.fixture).flatMap { [$0.home.id,$0.away.id] }
    XCTAssertEqual(ids.count,6)
    XCTAssertEqual(Set(ids).count,6)
   }
   let pairings = Dictionary(grouping:schedule.compactMap(\.fixture)) { Set([$0.home.id,$0.away.id]) }
   XCTAssertEqual(pairings.count,15)
   XCTAssertTrue(pairings.values.allSatisfy { $0.count == template.legs })
  }
 }

 @MainActor func test09LocalizedColdStarts() throws {
  let rows=[("pt-BR","pt_BR","A próxima grande pelada."),("es","es_ES","Tu próximo gran partido."),("de","de_DE","Euer nächstes Spiel."),("fr","fr_FR","Votre prochain beau match."),("it","it_IT","La prossima grande partita.")]
  let app=XCUIApplication()
  for (lang,region,heading) in rows {
   app.launchArguments=["-qa-silent","-qa-clean","-qa-fixture","-AppleLanguages","("+lang+")","-AppleLocale",region];app.launch()
   XCTAssertTrue(app.staticTexts[heading].waitForExistence(timeout:12));shot(app,"locale-"+lang);app.terminate()
  }
 }
 @MainActor func test10CreateMatchRosterScoreAndPersistence() throws {
  let app=XCUIApplication();app.launchArguments=["-qa-silent","-qa-clean"];app.launch()
  XCTAssertTrue(app.buttons["create-team"].waitForExistence(timeout:15));shot(app,"01-first-launch")
  app.buttons["create-team"].firstMatch.tap();app.textFields["team-name"].tap();app.textFields["team-name"].typeText("QA Football");app.buttons["save-team"].firstMatch.tap()
  app.buttons["Squad"].firstMatch.tap();app.buttons["add-player"].firstMatch.tap();app.textFields["player-name"].tap();app.textFields["player-name"].typeText("Alex");app.buttons["save-player"].firstMatch.tap()
  XCTAssertTrue(app.staticTexts["Alex"].firstMatch.waitForExistence(timeout:5))
  app.buttons["Match day"].firstMatch.tap();app.buttons["new-match"].firstMatch.tap()
  app.textFields["rival-name"].tap();app.textFields["rival-name"].typeText("Park Friends");app.textFields["venue-name"].tap();app.textFields["venue-name"].typeText("Local Field");app.buttons["save-match"].firstMatch.tap()
  XCTAssertTrue(app.staticTexts["Park Friends"].firstMatch.waitForExistence(timeout:8));app.staticTexts["Park Friends"].firstMatch.tap()
  let r=app.buttons["rsvp-Alex"];for _ in 0..<4 where !r.isHittable || r.frame.midY > app.frame.height * 0.88 { app.swipeUp() };XCTAssertTrue(r.waitForExistence(timeout:5));r.tap();app.buttons["reply-option-going"].firstMatch.tap()
  for _ in 0..<4 where !app.buttons["start-match"].firstMatch.isHittable { app.swipeDown() };app.buttons["start-match"].firstMatch.tap();XCTAssertTrue(app.buttons["record-goal"].waitForExistence(timeout:5));app.buttons["record-goal"].firstMatch.tap();app.buttons["save-goal"].firstMatch.tap()
  shot(app,"02-live-score");app.buttons["finish-match"].firstMatch.tap();app.buttons["confirm-action"].firstMatch.tap()
  app.terminate();app.launchArguments=["-qa-silent"];app.launch();XCTAssertTrue(app.staticTexts["QA Football"].firstMatch.waitForExistence(timeout:15))
  app.buttons["Season"].firstMatch.tap();shot(app,"03-persisted-season")
 }
 @MainActor func test11ShowcaseAndModeration() throws {
  let app=XCUIApplication();app.launchArguments=["-qa-silent","-qa-clean","-qa-fixture"];app.launch()
  XCTAssertTrue(app.staticTexts["Vila Verde FC"].firstMatch.waitForExistence(timeout:15));shot(app,"04-matchday")
  app.buttons["Squad"].firstMatch.tap();shot(app,"05-squad")
  app.buttons["Season"].firstMatch.tap();shot(app,"06-season")
  app.buttons["Club"].firstMatch.tap();app.swipeUp();let field=app.textFields["chat-text"].exists ? app.textFields["chat-text"]:app.textViews["chat-text"]
  XCTAssertTrue(field.waitForExistence(timeout:5));field.tap();field.typeText("See you on the field!");app.buttons["send-message"].firstMatch.tap()
  app.swipeDown();XCTAssertTrue(app.staticTexts["Awaiting organizer review"].waitForExistence(timeout:5));shot(app,"07-chat-pending")
  app.buttons["Moderation"].firstMatch.tap();XCTAssertTrue(app.buttons["Approve"].firstMatch.waitForExistence(timeout:5));app.buttons["Approve"].firstMatch.tap();app.buttons["Done"].firstMatch.tap();shot(app,"08-chat-approved")
 }
 @MainActor func test12PermissionFallbacks() throws {
  let app=XCUIApplication();app.launchArguments=["-qa-silent","-qa-clean","-qa-fixture"];app.launch();XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout:10));app.buttons["settings"].firstMatch.tap()
  app.buttons["Connect iCloud"].firstMatch.tap();XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout:5));shot(app,"09-icloud-unavailable");app.alerts.buttons["OK"].tap()
 }
 @MainActor func test13CalendarAndLocationDenied() throws {
  let app=XCUIApplication();app.launchArguments=["-qa-silent","-qa-clean","-qa-fixture"];app.launch()
  XCTAssertTrue(app.staticTexts["Amigos da Vila"].firstMatch.waitForExistence(timeout:12));app.staticTexts["Amigos da Vila"].firstMatch.tap()
  app.buttons["Add to Calendar"].firstMatch.tap()
  let spring=XCUIApplication(bundleIdentifier:"com.apple.springboard")
  if spring.buttons["Don’t Allow"].waitForExistence(timeout:3){spring.buttons["Don’t Allow"].firstMatch.tap()}else if spring.buttons["Don't Allow"].exists{spring.buttons["Don't Allow"].firstMatch.tap()}
  if app.alerts.firstMatch.waitForExistence(timeout:5){shot(app,"10-calendar-denied");app.alerts.buttons["OK"].tap()}
  app.navigationBars.buttons.element(boundBy:0).tap();app.buttons["new-match"].firstMatch.tap();app.buttons["Choose from offline venues"].firstMatch.tap();app.buttons["Sort nearby venues"].firstMatch.tap()
  if spring.buttons["Don’t Allow"].waitForExistence(timeout:3){spring.buttons["Don’t Allow"].firstMatch.tap()}else if spring.buttons["Don't Allow"].exists{spring.buttons["Don't Allow"].firstMatch.tap()}
  XCTAssertTrue(app.staticTexts["Parque do Piqueri"].waitForExistence(timeout:8));shot(app,"11-offline-venues")
 }
 @MainActor func test14WidgetPreviewsAndCountdown() throws {
  let app=XCUIApplication();app.launchArguments=["-qa-silent","-qa-clean","-qa-fixture"];app.launch()
  XCTAssertTrue(app.staticTexts["Amigos da Vila"].firstMatch.waitForExistence(timeout:12));app.staticTexts["Amigos da Vila"].firstMatch.tap();app.buttons["Show countdown"].firstMatch.tap();shot(app,"12-countdown");if app.alerts.firstMatch.exists{app.alerts.buttons["OK"].tap()}
  XCUIDevice.shared.press(.home);let system=XCUIApplication(bundleIdentifier:"com.apple.springboard");Thread.sleep(forTimeInterval:2);shot(system,"12a-system-countdown");system.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.01)).press(forDuration:0.1,thenDragTo:system.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.8)));Thread.sleep(forTimeInterval:2);shot(system,"12b-system-activity");app.activate()
  app.navigationBars.buttons.element(boundBy:0).tap();app.buttons["settings"].firstMatch.tap();app.swipeUp();app.buttons["Widgets"].firstMatch.tap();shot(app,"13-widget-previews");app.swipeUp();shot(app,"14-large-widget")
 }
 @MainActor func test14aLocalNotificationDelivery() throws {
  let app=XCUIApplication();app.launchArguments=["-qa-silent","-qa-clean","-qa-fixture"];app.launch()
  XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout:12));app.buttons["settings"].firstMatch.tap();app.swipeUp();app.buttons["Enable local reminders"].firstMatch.tap()
  let spring=XCUIApplication(bundleIdentifier:"com.apple.springboard")
  if spring.buttons["Allow"].waitForExistence(timeout:4){spring.buttons["Allow"].firstMatch.tap()}
  XCTAssertTrue(app.buttons["Turn reminders off"].waitForExistence(timeout:6));app.buttons["Done"].firstMatch.tap();app.staticTexts["Amigos da Vila"].firstMatch.tap();app.swipeUp()
  for name in ["Pedro","Enzo"] {let b=app.buttons["rsvp-"+name].firstMatch;XCTAssertTrue(b.waitForExistence(timeout:5));b.tap();app.buttons["reply-option-going"].firstMatch.tap()}
  XCTAssertTrue(spring.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS %@","Lineup confirmed")).firstMatch.waitForExistence(timeout:8));shot(app,"16-local-notification")
 }
 @MainActor func test15DeleteLocalProfile() throws {
  let app=XCUIApplication();app.launchArguments=["-qa-silent","-qa-clean","-qa-fixture"];app.launch();XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout:12));app.buttons["settings"].firstMatch.tap();app.swipeUp();app.buttons["Export my data"].firstMatch.tap();app.swipeUp();app.buttons["Delete profile & all my data"].firstMatch.tap();app.buttons["Delete permanently"].firstMatch.tap();app.buttons["Done"].firstMatch.tap();app.buttons["Match day"].firstMatch.tap();XCTAssertTrue(app.buttons["create-team"].waitForExistence(timeout:10));shot(app,"15-profile-deleted")
 }
 @MainActor func test16SixTeamSeasonCorrectionExportAndPublicScoreboard() throws {
  let app = XCUIApplication()
  app.launchArguments = ["-qa-clean","-qa-league","-qa-silent","-AppleLanguages","(en)","-AppleLocale","en_US"]
  app.launch()
  app.buttons["Season"].firstMatch.tap()
  app.buttons["league-directory"].tap()
  let league = app.buttons["open-league-Friday Six"]
  XCTAssertTrue(league.waitForExistence(timeout:12))
  league.tap()
  XCTAssertTrue(app.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS %@","14 / 15")).firstMatch.waitForExistence(timeout:10))
  let reports = app.buttons["Attendance & awards"].firstMatch
  reports.tap()
  XCTAssertTrue(app.staticTexts["Attendance: 2 · Goals: 2 · Assists: 0"].waitForExistence(timeout:7))
  for _ in 0..<4 where !app.staticTexts["Chemistry medal"].isHittable { app.swipeUp() }
  XCTAssertTrue(app.staticTexts["Chemistry medal"].exists)
  app.navigationBars.buttons.firstMatch.tap()

  let first = app.staticTexts["Alba × Fonte"].firstMatch
  for _ in 0..<8 where !first.isHittable { app.swipeUp() }
  XCTAssertTrue(first.isHittable)
  first.tap()
  let correction = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","edit-goal-")).firstMatch
  for _ in 0..<5 where !correction.isHittable { app.swipeUp() }
  XCTAssertTrue(correction.isHittable)
  correction.tap()
  app.buttons["delete-goal"].tap()
  app.buttons["confirm-delete-goal"].firstMatch.tap()
  let score = app.buttons["public-scoreboard"]
  for _ in 0..<5 where !score.isHittable { app.swipeDown() }
  score.tap()
  XCTAssertEqual(app.staticTexts["public-home-score"].label,"0")
  XCTAssertEqual(app.staticTexts["public-away-score"].label,"0")
  shot(app,"betapelado-corrected-scoreboard")
  app.buttons["Done"].firstMatch.tap()
  app.navigationBars.buttons.firstMatch.tap()

  let pending = app.staticTexts["Duna × Estrela"].firstMatch
  for _ in 0..<8 where !pending.isHittable { app.swipeUp() }
  XCTAssertTrue(pending.isHittable)
  pending.tap()
  app.buttons["start-match"].firstMatch.tap()
  XCTAssertTrue(app.buttons["finish-match"].firstMatch.waitForExistence(timeout:8))
  app.buttons["finish-match"].firstMatch.tap()
  app.buttons["confirm-action"].firstMatch.tap()
  app.navigationBars.buttons.firstMatch.tap()
  for _ in 0..<10 where !reports.isHittable { app.swipeDown() }
  XCTAssertTrue(app.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS %@","15 / 15")).firstMatch.exists)
  reports.tap()
  XCTAssertTrue(app.staticTexts["Attendance: 2 · Goals: 1 · Assists: 0"].waitForExistence(timeout:6))
  for _ in 0..<4 where !app.staticTexts["Matches together: 2 · 62 min · Assisted goals: 1"].isHittable { app.swipeUp() }
  XCTAssertFalse(app.staticTexts["Chemistry medal"].exists)
  shot(app,"betapelado-recalculated-report")
  app.navigationBars.buttons.firstMatch.tap()
  let export = app.buttons["export-standings"]
  XCTAssertTrue(export.isHittable)
  shot(app,"betapelado-final-table")
  export.tap()
  let share = app.descendants(matching:.any).matching(NSPredicate(format:"label == %@","Betapelado-standings")).firstMatch
  XCTAssertTrue(share.waitForExistence(timeout:10))
  shot(app,"betapelado-csv-share")
 }

 @MainActor func test17PlanSwapAndApplySubstitution() {
  let app = XCUIApplication()
  app.launchArguments = ["-qa-clean","-qa-rotation","-qa-silent","-AppleLanguages","(en)","-AppleLocale","en_US"]
  app.launch()
  let match = app.staticTexts["Looking for an opponent"].firstMatch
  if match.waitForExistence(timeout:4) { match.tap() }
  else { app.staticTexts["Open game"].firstMatch.tap() }
  let balance = app.buttons["balance-lineup"].firstMatch
  XCTAssertTrue(balance.waitForExistence(timeout:8))
  for _ in 0..<4 where !balance.isHittable { app.swipeUp() }
  balance.tap()
  XCTAssertTrue(app.navigationBars["Balance lineups"].waitForExistence(timeout:5))
  let swaps = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","lineup-player-"))
  let first = swaps.firstMatch
  for _ in 0..<4 where !first.isHittable { app.swipeUp() }
  XCTAssertTrue(first.isHittable)
  first.tap()
  let swap = app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@","Swap with ")).firstMatch
  XCTAssertTrue(swap.waitForExistence(timeout:5))
  swap.tap()
  let save = app.buttons["save-lineup"]
  for _ in 0..<8 where !save.isHittable { app.swipeUp() }
  XCTAssertTrue(save.isHittable)
  shot(app,"betapelado-lineups")
  save.tap()
  let kickoff = app.buttons["start-match"].firstMatch
  for _ in 0..<5 where !kickoff.isHittable { app.swipeDown() }
  kickoff.tap()
  let queue = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","substitute-"))
  let next = queue.firstMatch
  for _ in 0..<5 where !next.isHittable { app.swipeUp() }
  XCTAssertTrue(next.isHittable)
  XCTAssertTrue(app.descendants(matching:.any)["sub-reminder"].exists)
  let original = next.identifier
  shot(app,"betapelado-substitution-queue")
  next.tap()
  app.buttons["Make substitution"].firstMatch.tap()
  XCTAssertTrue(queue.firstMatch.waitForExistence(timeout:5))
  XCTAssertNotEqual(queue.firstMatch.identifier,original)
 }

 @MainActor func test18CaptainBoardDragButtonAndMatchTape() {
  continueAfterFailure = false
  let app = XCUIApplication()
  app.launchArguments = ["-qa-clean","-qa-captain","-qa-silent","-AppleLanguages","(en-US)","-AppleLocale","en_US"]
  app.launch()
  let next = app.buttons["open-next-match"]
  XCTAssertTrue(next.waitForExistence(timeout:12))
  XCTAssertEqual(app.label,"Betapelado")
  XCTAssertEqual(app.staticTexts["captain-brand"].label,"Betapelado")
  shot(app,"captain-entry")
  next.tap()
  app.buttons["balance-lineup"].firstMatch.tap()

  let magnets = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","lineup-player-"))
  let reserve = magnets.matching(NSPredicate(format:"label ENDSWITH %@","Bench")).firstMatch
  XCTAssertTrue(reserve.waitForExistence(timeout:6))
  XCTAssertTrue(reserve.isHittable)
  shot(app,"captain-action-before")
  let player = reserve.identifier
  let start = reserve.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.39))
  let end = start.withOffset(CGVector(dx: -min(190, app.frame.width * 0.32), dy: 1))
  start.press(forDuration:0.13,thenDragTo:end,withVelocity:.slow,thenHoldForDuration:0.45)
  let starter = magnets.matching(NSPredicate(format:"identifier == %@ AND label ENDSWITH %@",player,"Starter")).firstMatch
  XCTAssertTrue(starter.waitForExistence(timeout:5))
  shot(app,"captain-action")

  let save = app.buttons["save-lineup"].firstMatch
  let send = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","put-on-field-")).firstMatch
  for _ in 0..<4 where !send.isHittable || send.frame.maxY >= save.frame.minY - 10 { app.swipeUp() }
  XCTAssertTrue(send.isHittable)
  XCTAssertLessThan(send.frame.maxY,save.frame.minY)
  let fromButton = send.identifier.replacingOccurrences(of:"put-on-field-",with:"lineup-player-")
  send.tap()
  XCTAssertTrue(save.exists)
  app.swipeDown()
  let promoted = magnets.matching(NSPredicate(format:"identifier == %@ AND label ENDSWITH %@",fromButton,"Starter")).firstMatch
  XCTAssertTrue(promoted.waitForExistence(timeout:5))

  app.buttons["save-lineup"].firstMatch.tap()
  app.navigationBars.buttons.firstMatch.tap()
  let played = app.staticTexts["Ponte FC"].firstMatch
  for _ in 0..<5 where !played.isHittable { app.swipeUp() }
  XCTAssertTrue(played.isHittable)
  played.tap()
  XCTAssertEqual(app.staticTexts["home-score"].firstMatch.label,"3")
  let goal = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@ AND label CONTAINS %@","edit-goal-","28")).firstMatch
  for _ in 0..<4 where !goal.isHittable { app.swipeUp() }
  XCTAssertTrue(goal.isHittable)
  shot(app,"captain-match-before")
  goal.tap()
  app.buttons["delete-goal"].firstMatch.tap()
  app.buttons["confirm-delete-goal"].firstMatch.tap()
  for _ in 0..<4 where !app.staticTexts["home-score"].firstMatch.isHittable { app.swipeDown() }
  let corrected = app.staticTexts.matching(NSPredicate(format:"identifier == %@ AND label == %@","home-score","2")).firstMatch
  XCTAssertTrue(corrected.waitForExistence(timeout:7))
  shot(app,"captain-result")
 }

 @MainActor func test19CaptainIntroInteractiveSkipAndRelaunch() {
  continueAfterFailure = false
  let app = XCUIApplication()
  let options = ["-qa-silent","-qa-intro","-AppleLanguages","(en-US)","-AppleLocale","en_US"]
  app.launchArguments = options + ["-qa-clean","-qa-intro-reset"]
  app.launch()
  XCTAssertTrue(app.staticTexts["intro-page-0"].waitForExistence(timeout:10))
  XCTAssertEqual(app.staticTexts["intro-brand"].label,"Betapelado")
  shot(app,"intro-magnet")
  let left = app.coordinate(withNormalizedOffset:CGVector(dx:0.28,dy:0.38))
  let right = app.coordinate(withNormalizedOffset:CGVector(dx:0.72,dy:0.38))
  right.press(forDuration:0.20,thenDragTo:left,withVelocity:.slow,thenHoldForDuration:0.95)
  XCTAssertTrue(app.staticTexts["intro-page-1"].waitForExistence(timeout:5))
  shot(app,"intro-lineups")
  right.press(forDuration:0.20,thenDragTo:left,withVelocity:.slow,thenHoldForDuration:0.95)
  XCTAssertTrue(app.staticTexts["intro-page-2"].waitForExistence(timeout:5))
  shot(app,"intro-score")
  left.press(forDuration:0.20,thenDragTo:right,withVelocity:.slow,thenHoldForDuration:1.6)
  XCTAssertTrue(app.staticTexts["intro-page-1"].waitForExistence(timeout:5))
  right.press(forDuration:0.20,thenDragTo:left,withVelocity:.slow,thenHoldForDuration:0.95)
  XCTAssertTrue(app.staticTexts["intro-page-2"].waitForExistence(timeout:5))
  app.buttons["intro-next"].tap()
  XCTAssertTrue(app.textFields["team-name"].waitForExistence(timeout:8))
  shot(app,"intro-real-action")
  app.terminate()

  app.launchArguments = options + ["-qa-intro-reset","-qa-intro-reduce-motion"]
  app.launch()
  XCTAssertTrue(app.staticTexts["intro-page-0"].waitForExistence(timeout:7))
  app.buttons["intro-next"].tap()
  XCTAssertTrue(app.staticTexts["intro-page-1"].exists)
  app.buttons["intro-back"].tap()
  XCTAssertTrue(app.staticTexts["intro-page-0"].exists)
  app.buttons["intro-dot-2"].tap()
  XCTAssertTrue(app.staticTexts["intro-page-2"].exists)
  app.buttons["intro-skip"].tap()
  XCTAssertTrue(app.buttons["create-team"].waitForExistence(timeout:7))
  shot(app,"intro-after-skip")
  app.terminate()
  app.launchArguments = options
  app.launch()
  XCTAssertTrue(app.buttons["create-team"].waitForExistence(timeout:7))
  XCTAssertFalse(app.buttons["intro-skip"].exists)
  shot(app,"intro-after-relaunch")
  XCTAssertEqual(app.staticTexts["captain-brand"].label,"Betapelado")
  app.buttons["settings"].firstMatch.tap()
  let settingsName = app.staticTexts["settings-app-name"]
  for _ in 0..<5 where !settingsName.isHittable { app.swipeUp() }
  XCTAssertEqual(settingsName.label.components(separatedBy:" · ").first,"Betapelado")
  shot(app,"captain-settings-name")
 }

 @MainActor func test20AppNameInNotification() {
  continueAfterFailure = false
  let app = XCUIApplication()
  app.launchArguments = ["-qa-clean","-qa-brand","-qa-silent","-AppleLanguages","(en)","-AppleLocale","en_US"]
  app.launch()
  app.buttons["settings"].firstMatch.tap()
  let reminders = app.buttons["Enable local reminders"].firstMatch
  for _ in 0..<4 where !reminders.isHittable { app.swipeUp() }
  XCTAssertTrue(reminders.isHittable)
  reminders.tap()
  let spring = XCUIApplication(bundleIdentifier:"com.apple.springboard")
  let allow = spring.buttons["Allow"].firstMatch
  if allow.waitForExistence(timeout:4) { allow.tap() }
  XCTAssertTrue(app.buttons["Turn reminders off"].firstMatch.waitForExistence(timeout:8))
  app.buttons["Done"].firstMatch.tap()
  app.buttons["open-next-match"].firstMatch.tap()
  let reply = app.buttons["rsvp-Nina"].firstMatch
  for _ in 0..<5 where !reply.isHittable || reply.frame.midY > app.frame.height * 0.88 { app.swipeUp() }
  XCTAssertTrue(reply.isHittable)
  reply.tap()
  app.buttons["reply-option-going"].firstMatch.tap()
  let notice = spring.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS[c] %@","Lineup confirmed")).firstMatch
  XCTAssertTrue(notice.waitForExistence(timeout:10))
  let title = spring.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS[c] %@","Betapelado")).firstMatch
  XCTAssertTrue(title.exists)
  shot(spring,"captain-notification-name")
 }

 @MainActor func test21Tier1LanguageSelection() {
  continueAfterFailure = false
  let cases = [
   ("en-US","Your next great game."), ("en-GB","Your next great game."), ("en-CA","Your next great game."),
   ("fr-CA","Votre prochain beau match."), ("en-AU","Your next great game."),
   ("de-DE","Euer nächstes Spiel."), ("fr-FR","Votre prochain beau match."), ("it-IT","La prossima grande partita."),
   ("nl-NL","Op naar je volgende mooie wedstrijd."), ("ja-JP","次の試合を、もっと楽しく。"),
   ("ko-KR","다음 경기를 더 즐겁게."), ("sv-SE","Dags för nästa härliga match."),
   ("da-DK","Klar til din næste gode kamp."), ("nb-NO","Klar for din neste gode kamp."),
   ("fi-FI","Seuraava hieno ottelusi."), ("ru-RU","Your next great game.")
  ]
  let app = XCUIApplication()
  for (index,item) in cases.enumerated() {
   let (language,headline) = item
   app.launchArguments = ["-qa-silent","-AppleLanguages","("+language+")","-AppleLocale",language.replacingOccurrences(of:"-",with:"_")]
   if index == 0 { app.launchArguments += ["-qa-clean","-qa-captain"] }
   app.launch()
   XCTAssertTrue(app.staticTexts[headline].waitForExistence(timeout:6),language)
   XCTAssertEqual(app.staticTexts["captain-brand"].label,"Betapelado")
   if ["en-US","de-DE","ja-JP"].contains(language) { shot(app,"tier1-"+language) }
   app.terminate()
  }
 }

 @MainActor func shot(_ app:XCUIApplication,_ name:String){let a=XCTAttachment(screenshot:app.screenshot());a.name=name;a.lifetime = .keepAlways;add(a)}
}
