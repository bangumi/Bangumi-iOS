import OSLog
import SwiftUI

struct EpisodeListView: View {
  let subjectId: Int

  @Environment(\.theme) private var theme

  @State private var refreshed: Bool = false
  @State private var reloadToken = 0
  @State private var countMain: Int = 0
  @State private var countOther: Int = 0

  @State private var main: Bool = true
  @State private var filterCollection: Bool = false
  @State private var sortDesc: Bool = false

  func loadCounts() async {
    do {
      let db = try await AppContext.shared.getDB()
      let counts = try await db.fetchEpisodeCounts(subjectId: subjectId)
      countMain = counts.main
      countOther = counts.other
    } catch {
      Notifier.shared.alert(error: error)
    }
  }

  func refresh() async {
    if refreshed { return }
    refreshed = true

    do {
      try await EpisodeRepository.loadEpisodes(subjectId)
      reloadToken += 1
    } catch {
      Notifier.shared.alert(error: error)
    }
  }

  @ViewBuilder
  private var classicBody: some View {
    HStack(spacing: 4) {
      ThemedChipPicker(
        selection: $main,
        items: [true, false],
        horizontalPadding: 0,
        title: { $0 ? "本篇" : "其他" },
        count: { $0 ? countMain : countOther }
      )
      Button {
        withAnimation(.default) {
          filterCollection.toggle()
        }
      } label: {
        Image(systemName: filterCollection ? "eye.slash.circle.fill" : "eye.circle.fill")
          .foregroundStyle(filterCollection ? Color.accentColor : Color.secondary)
          .font(.title2)
          .contentTransition(.symbolEffect(.replace))
      }
      .buttonStyle(.borderless)
      .sensoryFeedback(.selection, trigger: filterCollection)
      Button {
        withAnimation(.default) {
          sortDesc.toggle()
        }
      } label: {
        Image(systemName: sortDesc ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
          .foregroundStyle(sortDesc ? Color.accentColor : Color.secondary)
          .font(.title2)
          .contentTransition(.symbolEffect(.replace))
      }
      .buttonStyle(.borderless)
      .sensoryFeedback(.selection, trigger: sortDesc)
    }
    .padding(.horizontal, 8)
    EpisodeListDetailView(
      subjectId: subjectId, sortDesc: sortDesc,
      main: main, filterCollection: filterCollection,
      reloadToken: reloadToken
    )
    .navigationTitle("章节列表")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear {
      Task {
        await loadCounts()
        await refresh()
        await loadCounts()
      }
    }
  }

  @ViewBuilder
  var body: some View {
    if theme.isClassic {
      classicBody
    } else {
      GlassEpisodeListView(subjectId: subjectId)
    }
  }
}

struct EpisodeListDetailView: View {
  let subjectId: Int
  let sortDesc: Bool
  let main: Bool
  let filterCollection: Bool
  let reloadToken: Int

  @State private var episodes: [EpisodeDTO] = []
  @State private var subjectCollectionType: CollectionType = .none

  private func load() async {
    do {
      let db = try await AppContext.shared.getDB()
      let fetchedSubjectCollectionType =
        try await db.getSubjectDTO(subjectId)?.ctypeEnum ?? .none
      let fetchedEpisodes = try await db.fetchEpisodes(
        subjectId: subjectId,
        main: main,
        uncollectedOnly: filterCollection,
        sortDesc: sortDesc
      )
      withAnimation(.default) {
        subjectCollectionType = fetchedSubjectCollectionType
        episodes = fetchedEpisodes
      }
    } catch {
      Notifier.shared.alert(error: error)
    }
  }

  var body: some View {
    ScrollView {
      LazyVStack(spacing: 10) {
        ForEach(episodes) { item in
          EpisodeRowView(
            episode: item,
            subjectCollectionType: subjectCollectionType
          ) {
            await load()
          }
        }
      }.padding(.horizontal, 8)
    }
    .task(id: "\(subjectId)-\(sortDesc)-\(main)-\(filterCollection)-\(reloadToken)") {
      await load()
    }
  }
}
