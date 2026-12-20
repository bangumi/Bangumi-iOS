import SwiftUI

enum IndexListType: CaseIterable {
  case created
  case collect

  var title: String {
    switch self {
    case .created:
      return "创建的目录"
    case .collect:
      return "收藏的目录"
    }
  }
}

struct UserIndexListView: View {
  let user: SlimUserDTO

  @AppStorage("profile") var profile: Profile = Profile()

  @State private var reloader = false
  @State private var type: IndexListType = .created
  @State private var showCreateIndex = false

  @Environment(\.theme) private var theme

  var title: String {
    if user.username == profile.username {
      return "我\(type.title)"
    } else {
      return "\(user.nickname)\(type.title)"
    }
  }

  func load(limit: Int, offset: Int) async -> PagedDTO<SlimIndexDTO>? {
    do {
      let resp = try await {
        switch type {
        case .collect:
          let data = try await UserService.getUserIndexCollections(
            username: user.username, limit: limit, offset: offset)
          return data
        case .created:
          return try await UserService.getUserIndexes(
            username: user.username, limit: limit, offset: offset)
        }
      }()
      return resp
    } catch {
      Notifier.shared.alert(error: error)
    }
    return nil
  }

  var body: some View {
    if theme.isClassic {
      classicBody
    } else {
      glassBody
    }
  }

  private var glassBody: some View {
    GlassUserIndexListView(user: user, type: $type, reloader: reloader)
      .onChange(of: type) { _, _ in
        withAnimation(.default) {
          reloader.toggle()
        }
      }
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        if user.username == profile.username && type == .created {
          ToolbarItem(placement: .primaryAction) {
            Button {
              showCreateIndex = true
            } label: {
              ToolbarCircle {
                Image(systemName: "plus")
              }
            }
            .buttonStyle(.plain)
          }
        }
      }
      .sheet(isPresented: $showCreateIndex) {
        IndexEditSheet {
          withAnimation(.default) {
            reloader.toggle()
          }
        }
      }
  }

  private var classicBody: some View {
    VStack {
      ClassicTabStrip(selection: $type, items: IndexListType.allCases) { item in
        Text(item.title)
      }
      .padding(.horizontal, 8)
      .onChange(of: type) { _, _ in
        withAnimation(.default) {
          reloader.toggle()
        }
      }
      ScrollView {
        OffsetPagedView<SlimIndexDTO, _>(reloader: reloader, nextPageFunc: load) { item in
          IndexItemView(index: item)
        }
        .emptyPlaceholder {
          ThemedEmptyState(
            systemImage: "list.bullet.rectangle", title: "暂无目录", description: "当前分类下没有目录")
        }.padding(8)
      }
    }
    .navigationTitle(title)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if user.username == profile.username && type == .created {
        ToolbarItem(placement: .primaryAction) {
          Button {
            showCreateIndex = true
          } label: {
            Image(systemName: "plus")
          }
        }
      }
    }
    .sheet(isPresented: $showCreateIndex) {
      IndexEditSheet {
        withAnimation(.default) {
          reloader.toggle()
        }
      }
    }
  }
}
