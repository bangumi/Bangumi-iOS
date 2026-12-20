import SwiftUI

struct SubjectIndexListView: View {
  let subjectId: Int

  @State private var reloader = false

  func load(limit: Int, offset: Int) async -> PagedDTO<SlimIndexDTO>? {
    do {
      let resp = try await SubjectService.getSubjectIndexes(
        subjectId: subjectId, limit: limit, offset: offset)
      return resp
    } catch {
      Notifier.shared.alert(error: error)
    }
    return nil
  }

  var body: some View {
    ScrollView {
      OffsetPagedView<SlimIndexDTO, _>(reloader: reloader, nextPageFunc: load) { item in
        IndexItemView(index: item)
      }
      .emptyPlaceholder {
        ThemedEmptyState(
          systemImage: "list.bullet.rectangle", title: "暂无相关目录", description: "还没有目录收录该条目")
      }.padding(8)
    }
    .navigationTitle("相关目录")
    .navigationBarTitleDisplayMode(.inline)
  }
}
