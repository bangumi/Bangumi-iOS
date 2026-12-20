import Flow
import SwiftUI

struct PersonWorkListView: View {
  let personId: Int

  @State private var subjectType: SubjectType = .none
  @State private var reloader = false

  @Environment(\.theme) private var theme

  func load(limit: Int, offset: Int) async -> PagedDTO<PersonWorkDTO>? {
    do {
      let resp = try await PersonService.getPersonWorks(
        personId, subjectType: subjectType, limit: limit, offset: offset)
      return resp
    } catch {
      Notifier.shared.alert(error: error)
    }
    return nil
  }

  @ViewBuilder
  private var classicBody: some View {
    ThemedChipPicker(
      selection: $subjectType,
      items: SubjectType.allCases,
      title: \.description
    )
    .onChange(of: subjectType) { _, _ in
      withAnimation(.default) {
        reloader.toggle()
      }
    }
    ScrollView {
      OffsetPagedView<PersonWorkDTO, _>(limit: 10, reloader: reloader, nextPageFunc: load) { item in
        PersonWorksItemView(item: item)
      }
      .emptyPlaceholder {
        ThemedEmptyState(
          systemImage: "square.stack", title: "暂无参与作品", description: "当前筛选下没有作品")
      }
      .padding(8)
    }
    .buttonStyle(.navigation)
  }

  var body: some View {
    Group {
      if theme.isClassic {
        classicBody
      } else {
        GlassPersonWorkListView(personId: personId)
      }
    }
    .navigationTitle("参与作品")
    .navigationBarTitleDisplayMode(.inline)
  }
}
