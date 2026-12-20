import OSLog
import SwiftUI

struct PersonRelationListView: View {
  let personId: Int

  @State private var reloader = false
  @State private var collectionStatuses: [Int: Bool] = [:]
  @State private var loadedPersonIds: Set<Int> = []

  @Environment(\.theme) private var theme

  private func loadCollectionStatuses(personIds: [Int]) async {
    guard !personIds.isEmpty else { return }
    do {
      guard let db = await AppContext.shared.databaseIfAvailable() else { return }
      let statuses = try await db.personCollectionStatuses(personIds: personIds)
      collectionStatuses.merge(statuses) { _, new in new }
    } catch {
      Logger.app.error("Failed to load person collection statuses: \(error)")
    }
  }

  private func handleMonoCollectionInvalidation(_ notification: Notification) {
    guard let personId = MonoCollectionInvalidation.personId(from: notification),
      loadedPersonIds.contains(personId)
    else {
      return
    }
    Task {
      await loadCollectionStatuses(personIds: [personId])
    }
  }

  func load(limit: Int, offset: Int) async -> PagedDTO<PersonRelationDTO>? {
    do {
      let resp = try await PersonService.getPersonRelations(
        personId, limit: limit, offset: offset)
      let personIds = resp.data.map { $0.person.id }
      loadedPersonIds.formUnion(personIds)
      await loadCollectionStatuses(personIds: personIds)
      return resp
    } catch {
      Notifier.shared.alert(error: error)
    }
    return nil
  }

  @ViewBuilder
  private var classicBody: some View {
    ScrollView {
      OffsetPagedView<PersonRelationDTO, _>(reloader: reloader, nextPageFunc: load) { item in
        PersonRelationItemView(
          item: item,
          isCollected: collectionStatuses[item.person.id] ?? false
        )
      }
      .emptyPlaceholder {
        ThemedEmptyState(
          systemImage: "person.2", title: "暂无关联人物", description: "还没有登记关联人物")
      }
      .padding(8)
    }
    .onReceive(
      NotificationCenter.default.publisher(for: MonoCollectionInvalidation.notificationName),
      perform: handleMonoCollectionInvalidation
    )
    .onAppear {
      Task {
        await loadCollectionStatuses(personIds: Array(loadedPersonIds))
      }
    }
  }

  var body: some View {
    Group {
      if theme.isClassic {
        classicBody
      } else {
        GlassPersonRelationListView(personId: personId)
      }
    }
    .navigationTitle("关联人物")
    .navigationBarTitleDisplayMode(.inline)
  }
}
