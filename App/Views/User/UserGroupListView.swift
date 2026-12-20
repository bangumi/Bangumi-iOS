import SwiftUI

struct UserGroupListView: View {
  let user: SlimUserDTO

  @AppStorage("profile") var profile: Profile = Profile()

  @Environment(\.theme) private var theme

  var title: String {
    if user.username == profile.username {
      return "我参加的小组"
    } else {
      return "\(user.nickname)参加的小组"
    }
  }

  func load(limit: Int, offset: Int) async -> PagedDTO<SlimGroupDTO>? {
    do {
      let resp = try await UserService.getUserGroups(
        username: user.username, limit: limit, offset: offset)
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
      GlassUserGroupListView(user: user)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
  }

  private var classicBody: some View {
    ScrollView {
      OffsetPagedView<SlimGroupDTO, _>(nextPageFunc: load) { item in
        CardView {
          HStack(alignment: .top) {
            ImageView(img: item.icon?.large)
              .imageStyle(width: 60, height: 60)
              .imageType(.icon)
              .imageLink(item.link)
            VStack(alignment: .leading) {
              Text(item.title.withLink(item.link))
                .lineLimit(1)
              Divider()
              Text("\(item.members ?? 0) 位成员")
                .font(.footnote)
                .foregroundStyle(.secondary)
            }.padding(.leading, 4)
          }
        }
      }
      .emptyPlaceholder {
        ThemedEmptyState(
          systemImage: "person.3", title: "暂无小组", description: "还没有加入小组")
      }.padding(8)
    }
    .navigationTitle(title)
    .navigationBarTitleDisplayMode(.inline)
  }
}
