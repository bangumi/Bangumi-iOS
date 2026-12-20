import SwiftUI

struct SubjectCollectsListView: View {
  let subjectId: Int

  @State private var reloader = false
  @State private var selectedType: CollectionType
  @State private var selectedMode: FilterMode = .all
  @State private var subjectType: SubjectType = .none

  init(subjectId: Int) {
    self.subjectId = subjectId
    self._selectedType = State(initialValue: .none)
  }

  var title: String {
    switch selectedMode {
    case .all:
      return "收藏用户"
    case .friends:
      return "收藏好友"
    }
  }

  func loadCachedSubjectType() async {
    guard let db = await AppContext.shared.databaseIfAvailable() else { return }
    subjectType = (try? await db.getSubjectDTO(subjectId)?.type) ?? .none
  }

  func load(limit: Int, offset: Int) async -> PagedDTO<SubjectCollectDTO>? {
    do {
      let resp = try await SubjectService.getSubjectCollects(
        subjectId,
        type: selectedType,
        mode: selectedMode,
        limit: limit,
        offset: offset
      )
      return resp
    } catch {
      Notifier.shared.alert(error: error)
    }
    return nil
  }

  var body: some View {
    VStack {
      VStack(spacing: 8) {
        ThemedSegmented(selection: $selectedMode, items: FilterMode.allCases) { mode in
          Text(mode.description)
        }
        .padding(.horizontal, 8)
        ThemedChipPicker(
          selection: $selectedType,
          items: CollectionType.allCases,
          title: { $0.description(subjectType) }
        )
      }
      .onChange(of: selectedType) { _, _ in
        withAnimation(.default) {
          reloader.toggle()
        }
      }
      .onChange(of: selectedMode) { _, _ in
        withAnimation(.default) {
          reloader.toggle()
        }
      }

      ScrollView {
        OffsetPagedView<SubjectCollectDTO, _>(limit: 20, reloader: reloader, nextPageFunc: load) {
          item in
          SubjectCollectRowView(collect: item, subjectType: subjectType)
        }
        .emptyPlaceholder {
          ThemedEmptyState(
            systemImage: "person.2", title: "暂无收藏用户", description: "当前筛选下没有用户收藏")
        }.padding(8)
      }
    }
    .navigationTitle(title)
    .navigationBarTitleDisplayMode(.inline)
    .task(id: subjectId) {
      await loadCachedSubjectType()
    }
  }
}

struct SubjectCollectRowView: View {
  let collect: SubjectCollectDTO
  let subjectType: SubjectType

  var typeText: String {
    collect.interest.type.description(subjectType)
  }

  var body: some View {
    CardView {
      HStack(alignment: .top, spacing: 12) {
        ImageView(img: collect.user.avatar?.large)
          .imageStyle(width: 60, height: 60)
          .imageType(.avatar)
          .imageLink(collect.user.link)

        VStack(alignment: .leading, spacing: 4) {
          HStack {
            Text(collect.user.nickname)
              .font(.headline)

            Spacer()

            Label(typeText, systemImage: collect.interest.type.icon)
              .font(.caption)
              .foregroundStyle(.secondary)
          }

          HStack {
            StarsView(score: Float(collect.interest.rate), size: 12)
            Spacer()
            Text(collect.interest.updatedAt.relativeDisplay).monospacedDigit()
              .font(.caption2)
              .foregroundStyle(.tertiary)
          }

          if !collect.interest.tags.isEmpty {
            Text("标签: \(collect.interest.tags.joined(separator: ", "))")
              .font(.caption)
              .foregroundStyle(.secondary)
          }

          if !collect.interest.comment.isEmpty {
            Divider()
            Text(collect.interest.comment)
              .font(.caption)
              .foregroundStyle(.secondary)
          }

        }
      }
    }
  }
}
