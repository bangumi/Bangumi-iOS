import SwiftUI

enum FriendType {
  case friends
  case followers

  var title: String {
    switch self {
    case .friends:
      return "我的关注"
    case .followers:
      return "关注我的"
    }
  }
}

struct FriendsView: View {
  @State private var reloader = false
  @State private var type: FriendType = .friends

  @Environment(\.theme) private var theme

  func load(limit: Int, offset: Int) async -> PagedDTO<FriendDTO>? {
    do {
      let resp = try await {
        switch type {
        case .friends:
          return try await FriendService.getFriends(limit: limit, offset: offset)
        case .followers:
          return try await FriendService.getFollowers(limit: limit, offset: offset)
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
      GlassFriendsView()
    }
  }

  private var classicBody: some View {
    VStack {
      ClassicTabStrip(selection: $type, items: [FriendType.friends, .followers]) { item in
        Text(item.title)
      }
      .padding(.horizontal, 8)
      .onChange(of: type) { _, _ in
        withAnimation(.default) {
          reloader.toggle()
        }
      }

      ScrollView {
        OffsetPagedView<FriendDTO, _>(reloader: reloader, nextPageFunc: load) { item in
          CardView {
            HStack(alignment: .top) {
              ImageView(img: item.user.avatar?.large)
                .imageStyle(width: 60, height: 60)
                .imageType(.avatar)
                .imageLink(item.user.link)
              VStack(alignment: .leading) {
                HStack {
                  VStack(alignment: .leading) {
                    Text(item.user.nickname.withLink(item.user.link))
                      .lineLimit(1)
                    Text("@\(item.user.username)")
                      .font(.footnote)
                      .foregroundStyle(.secondary)
                      .lineLimit(1)
                    Text(item.createdAt.datetimeDisplay)
                      .font(.footnote)
                      .foregroundStyle(.secondary)
                    if !item.description.isEmpty {
                      Text(item.description)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                  }
                  Spacer()
                }
              }.padding(.leading, 4)
            }
          }
        }
        .emptyPlaceholder {
          ThemedEmptyState(
            systemImage: "person.2", title: "暂无用户", description: "当前列表还是空的")
        }.padding(8)
      }
    }
    .navigationTitle(type.title)
    .navigationBarTitleDisplayMode(.inline)
  }
}
