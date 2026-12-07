import OSLog
import SwiftUI

struct GlassTimelineListView: View {
  @AppStorage("isAuthenticated") private var isAuthenticated: Bool = false
  @AppStorage("profile") private var profile: Profile = Profile()
  @AppStorage("timelineViewMode") private var timelineViewMode: TimelineViewMode = .friends
  @AppStorage("timelineLiveMode") private var liveMode: Bool = false
  @AppStorage("timelineFilter") private var timelineFilter: TimelineFilter = .all

  @State private var showInput = false
  @State private var posted = false

  @State private var exhausted: Bool = false
  @State private var loading: Bool = false
  @State private var lastID: Int?
  @State private var fetched: [Int: Bool] = [:]
  @State private var items: [TimelineDTO] = []

  @Environment(\.theme) private var theme

  private var activeMode: TimelineViewMode {
    isAuthenticated ? timelineViewMode : .all
  }

  private var modeSelector: some View {
    HStack(spacing: 7) {
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 7) {
          ForEach(TimelineViewMode.allCases, id: \.self) { mode in
            if !isAuthenticated && mode != .all {
              GlassLockedChip(title: mode.desc)
            } else {
              GlassChip(title: mode.desc, isSelected: activeMode == mode) {
                guard isAuthenticated else { return }
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                  timelineViewMode = mode
                }
              }
            }
          }
          if isAuthenticated && activeMode != .me {
            GlassChip(title: "实时", isSelected: liveMode) {
              Haptics.selection()
              withAnimation(.pressSubtle) {
                liveMode.toggle()
              }
            }
          }
        }
        .padding(.vertical, 4)
      }

      TimelineFilterMenu(filter: $timelineFilter)
    }
  }

  private func fetchPage(until: Int?) async throws -> [TimelineDTO] {
    switch activeMode {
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

  /// `.me` has no SSE counterpart, and the events endpoint rejects anonymous
  /// connections, so live mode pauses (without clearing the toggle) in both cases.
  private var liveStreamMode: TimelineMode? {
    guard liveMode, isAuthenticated else { return nil }
    switch activeMode {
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
      LazyVStack(alignment: .leading, spacing: theme.metrics.listSpacing) {
        modeSelector

        if !isAuthenticated {
          GlassLoginCard(
            title: "登录 Bangumi 番组计划",
            subtitle: "管理你的收藏与追番进度，关注好友动态，加入超展开的讨论。",
            buttonTitle: "登录 / 注册"
          )
        }

        ForEach(rows) { row in
          GlassTimelineItemView(item: row.item)
            .task(id: row.nextPageTriggerID) {
              if let triggerID = row.nextPageTriggerID {
                await loadNextPage(triggerID: triggerID)
              }
            }
        }

        if loading {
          loadingFooter
        } else if items.isEmpty {
          GlassEmptyCard(
            systemImage: "clock.arrow.circlepath",
            title: "暂无动态",
            description: timelineFilter.isActive ? "当前筛选下暂无动态" : "下拉可以刷新时间线")
        } else if exhausted {
          Text("没有更多动态了")
            .font(.caption)
            .foregroundStyle(theme.tertiaryText)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
        }

        if !isAuthenticated {
          GlassLoginHintBar(text: "登录后可查看好友动态、发表吐槽与回应。")
        }
      }
      .padding(.horizontal, theme.metrics.screenPadding)
      .padding(.top, 4)
      .padding(.bottom, isAuthenticated ? 88 : 26)
    }
    .overlay(alignment: .bottomTrailing) {
      if isAuthenticated {
        GlassComposeFAB {
          showInput = true
        }
        .disabled(showInput)
        .padding(.trailing, 18)
        .padding(.bottom, 16)
      }
    }
    .sheet(isPresented: $showInput, onDismiss: reloadAfterPost) {
      GlassTimelineSayView(posted: $posted)
    }
    .onAppear(perform: loadInitialPageIfNeeded)
    .onChange(of: timelineViewMode) {
      guard isAuthenticated else { return }
      if liveStreamKey == nil {
        reloadForFilterChange()
      }
    }
    .onChange(of: isAuthenticated) {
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
    .refreshable {
      await reload()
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

  private var loadingFooter: some View {
    HStack(spacing: 8) {
      Spacer()
      ProgressView()
      Text(items.isEmpty ? "正在刷新…" : "加载更多…")
        .font(.caption)
        .foregroundStyle(theme.tertiaryText)
      Spacer()
    }
    .padding(.vertical, 18)
  }
}
