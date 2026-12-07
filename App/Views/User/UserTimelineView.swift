import SwiftUI

struct UserTimelineView: View {
  let user: SlimUserDTO

  @AppStorage("profile") var profile: Profile = Profile()

  @Environment(\.theme) private var theme

  @State private var exhausted: Bool = false
  @State private var loading: Bool = false
  @State private var lastID: Int?
  @State private var fetched: [Int: Bool] = [:]
  @State private var items: [TimelineDTO] = []
  @State private var filter: TimelineFilter = .all

  var title: String {
    if user.id == profile.id {
      return "我的时空管理局"
    } else {
      return "\(user.nickname)的时空管理局"
    }
  }

  private func fetchPage(until: Int?) async throws -> [TimelineDTO] {
    try await UserService.getUserTimeline(
      username: user.username, limit: 20, until: until,
      cat: filter.cat, type: filter.type)
  }

  func reload(clearOnEmpty: Bool = false) async {
    do {
      let data = try await fetchPage(until: nil)
      if data.count == 0 {
        if clearOnEmpty {
          withAnimation(.layoutShift) {
            exhausted = false
            items = []
            fetched = [:]
            lastID = nil
          }
        } else {
          Notifier.shared.notify(message: "没有新动态")
        }
        return
      }
      withAnimation(.layoutShift) {
        exhausted = false
        items = data
        fetched = [:]
        lastID = data.last?.id
      }
    } catch {
      Notifier.shared.alert(error: error)
    }
  }

  func loadNextPage(triggerID: TimelineDTO.ID) async {
    if loading {
      return
    }
    if exhausted {
      return
    }
    if lastID != triggerID {
      return
    }
    if fetched[triggerID] == true {
      return
    }
    withAnimation(.default) {
      loading = true
    }
    do {
      let data = try await fetchPage(until: triggerID)
      if data.count == 0 {
        exhausted = true
      }
      fetched[triggerID] = true
      items.append(contentsOf: data)
      lastID = data.last?.id
    } catch {
      Notifier.shared.alert(error: error)
    }
    withAnimation(.default) {
      loading = false
    }
  }
  @ViewBuilder
  private var classicBody: some View {
    let rows = items.timelineListRows(lastID: lastID)

    ScrollView {
      UserSmallView(user: user)
        .padding(.top, 8)
        .padding(.horizontal, 8)
      HStack {
        TimelineFilterMenu(filter: $filter)
        Spacer()
      }
      .padding(.horizontal, 8)
      LazyVStack(alignment: .leading) {
        ForEach(rows) { row in
          TimelineItemView(
            item: row.item,
            previousUID: row.previousUID
          ).task(id: row.nextPageTriggerID) {
            if let triggerID = row.nextPageTriggerID {
              await loadNextPage(triggerID: triggerID)
            }
          }
        }
        if loading {
          HStack {
            Spacer()
            ProgressView()
            Spacer()
          }
        }
      }.padding(.horizontal, 8)
    }
    .navigationTitle(title)
    .navigationBarTitleDisplayMode(.inline)
    .task {
      if items.count > 0 {
        return
      }
      withAnimation(.default) {
        loading = true
      }
      await reload()
      withAnimation(.default) {
        loading = false
      }
    }
    .refreshable {
      await reload()
    }
    .onChange(of: filter) {
      Task {
        withAnimation(.default) {
          loading = true
        }
        await reload(clearOnEmpty: true)
        withAnimation(.default) {
          loading = false
        }
      }
    }
  }

  @ViewBuilder
  var body: some View {
    if theme.isClassic {
      classicBody
    } else {
      GlassUserTimelineFeedView(user: user)
    }
  }
}
