import SwiftUI

struct SubjectRelationListView: View {
  let subjectId: Int

  @AppStorage("titlePreference") var titlePreference: TitlePreference = .original

  @State private var subjectType: SubjectType = .none
  @State private var reloader = false

  func load(limit: Int, offset: Int) async -> PagedDTO<SubjectRelationDTO>? {
    do {
      let resp = try await SubjectService.getSubjectRelations(
        subjectId, type: subjectType, limit: limit, offset: offset)
      return resp
    } catch {
      Notifier.shared.alert(error: error)
    }
    return nil
  }

  var body: some View {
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
      OffsetPagedView<SubjectRelationDTO, _>(reloader: reloader, nextPageFunc: load) { item in
        CardView {
          HStack {
            ImageView(img: item.subject.images?.resize(.r200))
              .imageStyle(width: 60, height: 60)
              .imageType(.subject)
              .imageNavLink(item.subject.link)
            VStack(alignment: .leading) {
              HStack {
                VStack(alignment: .leading) {
                  Text(item.subject.title(with: titlePreference).withLink(item.subject.link))
                    .lineLimit(1)
                  Label(item.relation.cn, systemImage: item.subject.type.icon)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
                Spacer()
              }
            }.padding(.leading, 4)
          }
        }
      }
      .emptyPlaceholder {
        ThemedEmptyState(
          systemImage: "square.stack", title: "暂无关联条目", description: "当前筛选下没有关联条目")
      }.padding(8)
    }
    .navigationTitle("关联条目")
    .navigationBarTitleDisplayMode(.inline)
  }
}
