import SwiftUI
import WidgetKit

struct ShiftRow: Codable {
    let date: String
    let shift: String
    let kind: String
    let leave: Bool
    let group: String
}
struct ShiftEntry: TimelineEntry {
    let date: Date
    let shift: ShiftRow?
}
struct ShiftProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShiftEntry {
        ShiftEntry(date:Date(),shift:ShiftRow(date:"2026-12-18",shift:"Day shift",kind:"day",leave:false,group:"Group 2"))
    }
    func getSnapshot(in context: Context, completion: @escaping (ShiftEntry) -> Void) {
        completion(entry(for:Date(), rows:read()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ShiftEntry>) -> Void) {
        let rows=read(),now=Date(),calendar=Calendar.current
        let day=calendar.startOfDay(for:now)
        var entries=[entry(for:now,rows:rows)]
        for i in 1...29 {
            if let date=calendar.date(byAdding:.day,value:i,to:day) { entries.append(entry(for:date,rows:rows)) }
        }
        completion(Timeline(entries:entries,policy:.atEnd))
    }
    private func read() -> [ShiftRow] {
        guard let raw=UserDefaults(suiteName:"group.com.haff77ourteam")?.string(forKey:"widgetSchedule") else { return [] }
        return (try? JSONDecoder().decode([ShiftRow].self,from:Data(raw.utf8))) ?? []
    }
    private func entry(for time: Date, rows:[ShiftRow]) -> ShiftEntry {
        let formatter=DateFormatter();formatter.locale=Locale(identifier:"en_US_POSIX")
        formatter.calendar=Calendar(identifier:.gregorian);formatter.dateFormat="yyyy-MM-dd"
        let today=formatter.string(from:time)
        return ShiftEntry(date:time,shift:rows.first { $0.date >= today && $0.kind != "rest" && !$0.leave })
    }
}
struct ShiftWidgetView: View {
    let entry: ShiftEntry
    private let navy=Color(red:0.062,green:0.177,blue:0.263)
    var content: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Text("OUR TEAM").font(.caption2.weight(.heavy)).foregroundColor(Color(red:0.65,green:0.9,blue:0.86))
                Spacer()
                Image(systemName:entry.shift?.kind=="night" ? "moon.stars.fill":"sun.max.fill").foregroundColor(.orange)
            }
            Spacer(minLength:4)
            Text(entry.shift?.group ?? "Our Team").font(.caption).foregroundColor(.white.opacity(0.75)).lineLimit(1)
            Text(entry.shift?.shift ?? "—").font(.title2.weight(.bold)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.7)
            Text(entry.shift?.date ?? "Open app / افتح التطبيق").font(.caption).foregroundColor(.white.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.7)
        }.padding(13).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
    }
    var body: some View {
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(for:.widget){navy}
        } else {
            content.background(navy)
        }
    }
}
@main
struct OurTeamShiftWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"OurTeamNextShift",provider:ShiftProvider()) { entry in
            ShiftWidgetView(entry:entry)
        }
        .configurationDisplayName("Our Team")
        .description("Next scheduled shift / الوردية القادمة")
        .supportedFamilies([.systemSmall,.systemMedium])
    }
}
