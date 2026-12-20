import OSLog
import SwiftUI

struct TimelineListView: View {
  @AppStorage("isAuthenticated") var isAuthenticated: Bool = false
  @AppStorage("profile") var profile: Profile = Profile()
  @AppStorage("timelineViewMode") var timelineViewMode: TimelineViewMode = .friends
  @AppStorage("timelineLiveMode") var liveMode: Bool = false
  @AppStorage("timelineFilter") var timelineFilter: TimelineFilter = .all

  @State private var showInput = false
  @State private var posted = false

  @State private var exhausted: Bool = false
  @State private var loading: Bool = false
  @State private var didFetch: Bool = false
  @State private var lastID: Int?
  @State private var fetched: [Int: Bool] = [:]
  @State private var items: [TimelineDTO] = []

  private func fetchPage(until: Int?) async throws -> [TimelineDTO] {
    switch timelineViewMode {
    case .all:
      return try await TimelineService.getTimeline(
        mode: .all, limit: 20, until: until,
        cat: timelineFilter.cat, type: timelineFilter.type)
    case .friends:
      return try await TimelineService.getTimeline(
        mode: .friends, limit: 20, until: until,
        cat: timelineFilter.cat, type: timelineFilter.type)
    case .me:
      return try await UserService.getUserTimeline(
        username: profile.username, limit: 20, until: until,
        cat: timelineFilter.cat, type: timelineFilter.type)
    }
  }

  func reload(clearOnEmpty: Bool = false) async {
    do {
      let data = try await fetchPage(until: nil)
      withAnimation(.layoutShift) {
        didFetch = true
      }
      if data.count == 0 {
        if clearOnEmpty {
          withAnimation(.layoutShift) {
            exhausted = false
            items = []
            fetched = [:]
            lastID = nil
          }
        } else if !items.isEmpty {
          // An empty list already gets the empty-state card; the toast only earns
          // its keep when a refresh finds nothing new on top of existing items.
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

  private func reloadForFilterChange() {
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

  private func reloadAfterPost() {
    guard posted else { return }
    posted = false
    Task {
      await reload()
    }
  }

  private func loadInitialPageIfNeeded() {
    guard items.isEmpty, !loading else { return }
    withAnimation(.default) {
      loading = true
    }
    Task {
      await reload()
      withAnimation(.default) {
        loading = false
      }
    }
  }

  /// `.me` has no SSE counterpart, and anonymous users only see the auth card here,
  /// so live mode pauses (without clearing the toggle) in both cases.
  private var liveStreamMode: TimelineMode? {
    guard liveMode, isAuthenticated else { return nil }
    switch timelineViewMode {
    case .all:
      return .all
    case .friends:
      return .friends
    case .me:
      return nil
    }
  }

  private struct LiveStreamKey: Hashable {
    let mode: TimelineMode
    let cat: TimelineCat?
  }

  private var liveStreamKey: LiveStreamKey? {
    guard let liveStreamMode else { return nil }
    return LiveStreamKey(mode: liveStreamMode, cat: timelineFilter.cat)
  }

  private func ingestLiveItem(_ item: TimelineDTO) {
    guard timelineFilter.matches(item) else { return }
    if let first = items.first, item.id <= first.id {
      return
    }
    withAnimation(.layoutShift) {
      items.insert(item, at: 0)
      // Trimming while a page fetch is in flight would gap the list around its
      // append, so defer to the next event.
      if items.count > timelineLiveItemsCap && !loading {
        items.removeLast(items.count - timelineLiveItemsCap)
        lastID = items.last?.id
        fetched = [:]
        exhausted = false
      }
    }
  }

  var body: some View {
    let rows = items.timelineListRows(lastID: lastID)

    ScrollView {
      VStack {
        if isAuthenticated {
          modePicker
          HStack {
            Text("Hi! \(profile.nickname.withLink(profile.link))")
              .font(.title3)
              .lineLimit(1)
            Spacer()
            if loading, items.count > 0 {
              ProgressView()
            }
            Button {
              showInput = true
            } label: {
              Label("吐槽", systemImage: "square.and.pencil")
                .font(.footnote)
            }
            .adaptiveButtonStyle(.borderedProminent)
            .disabled(showInput)
            .sheet(isPresented: $showInput, onDismiss: reloadAfterPost) {
              TimelineSayView(posted: $posted)
            }
          }
        } else {
          AuthView(slogan: "Bangumi 让你的 ACG 生活更美好")
            .frame(height: 100)
        }
      }.padding(8)
      if items.isEmpty {
        if !didFetch {
          if loading {
            TimelineListSkeleton()
          }
        } else {
          ThemedEmptyState(
            systemImage: "clock.arrow.circlepath",
            title: "暂无动态",
            description: timelineFilter.isActive ? "当前筛选下暂无动态" : "下拉可以刷新时间线")
            .padding(.vertical, 48)
        }
      } else {
        LazyVStack(alignment: .leading) {
          ForEach(rows) { row in
            TimelineItemView(
              item: row.item,
              previousUID: row.previousUID
            )
            .padding(.bottom, 8)
            .task(id: row.nextPageTriggerID) {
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
    }
    .onAppear(perform: loadInitialPageIfNeeded)
    .refreshable {
      await reload()
    }
    .onChange(of: timelineViewMode) {
      if liveStreamKey == nil {
        reloadForFilterChange()
      }
    }
    .onChange(of: timelineFilter) { oldFilter, newFilter in
      // The SSE stream only filters by cat; if cat is unchanged the stream task
      // stays alive and we still need to reload for a subtype change.
      if liveStreamKey == nil || oldFilter.cat == newFilter.cat {
        reloadForFilterChange()
      }
    }
    .task(id: liveStreamKey) {
      guard let liveStreamKey else { return }
      // The stream only pushes events created after it connects, so reload first
      // to close the gap since the last fetch.
      await reload(clearOnEmpty: true)
      do {
        for try await item in TimelineService.liveEvents(
          mode: liveStreamKey.mode, cat: liveStreamKey.cat)
        {
          ingestLiveItem(item)
        }
      } catch is CancellationError {
      } catch {
        Logger.app.error("timeline live stream ended: \(error)")
        liveMode = false
      }
    }
  }

  private var modePicker: some View {
    HStack(spacing: 8) {
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
          ForEach(TimelineViewMode.allCases, id: \.self) { mode in
            Button {
              withAnimation(.default) {
                timelineViewMode = mode
              }
            } label: {
              Text(mode.desc)
            }
            .adaptiveButtonStyle(timelineViewMode == mode ? .borderedProminent : .bordered)
            .controlSize(.small)
          }
          if timelineViewMode != .me {
            Button {
              Haptics.selection()
              withAnimation(.pressSubtle) {
                liveMode.toggle()
              }
            } label: {
              Image(systemName: "dot.radiowaves.left.and.right")
                .symbolEffect(.variableColor.iterative, options: .repeating, isActive: liveMode)
            }
            .adaptiveButtonStyle(liveMode ? .borderedProminent : .bordered)
            .controlSize(.small)
          }
        }
        .padding(.vertical, 4)
      }

      TimelineFilterMenu(filter: $timelineFilter)
    }
  }
}
