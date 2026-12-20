import SwiftUI

struct GroupTopicListView: View {
  let name: String

  @AppStorage("hideBlocklist") var hideBlocklist: Bool = false
  @AppStorage("blocklist") var blocklist: [Int] = []

  @Environment(\.theme) private var theme

  var title: String {
    "小组话题"
  }

  func loadTopics(limit: Int, offset: Int) async -> PagedDTO<TopicDTO>? {
    do {
      let resp = try await GroupService.getGroupTopics(name, limit: limit, offset: offset)
      return resp
    } catch {
      Notifier.shared.alert(error: error)
    }
    return nil
  }

  var body: some View {
    content
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
  }

  @ViewBuilder
  private var content: some View {
    if theme.isClassic {
      classicBody
    } else {
      GlassGroupTopicListView(loadTopics: loadTopics)
    }
  }

  private var classicBody: some View {
    ScrollView {
      OffsetPagedView<TopicDTO, _>(nextPageFunc: loadTopics) { topic in
        if !hideBlocklist || !blocklist.contains(topic.creator?.id ?? 0) {
          CardView {
            VStack(alignment: .leading, spacing: 4) {
              HStack {
                NavigationLink(value: NavDestination.groupTopicDetail(topic.id)) {
                  TopicTitleView(
                    title: topic.title,
                    replyCount: topic.replyCount,
                    showsReplyCount: true
                  )
                    .font(.headline)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                }.buttonStyle(.navigation)
                Spacer()
              }
              Divider()
              HStack {
                ImageView(img: topic.creator?.avatar?.large)
                  .imageStyle(width: 24, height: 24)
                  .imageType(.avatar)
                  .imageLink(topic.creator?.link ?? "")
                Text(topic.creator?.nickname ?? "")
                  .lineLimit(1)
                Spacer()
                Text(topic.updatedAt.datetimeDisplay)
                TopicAgeBadge(createdAt: topic.createdAt)
              }
              .font(.footnote)
              .foregroundStyle(.secondary)
            }
          }
        }
      }
      .emptyPlaceholder {
        ThemedEmptyState(
          systemImage: "bubble.left.and.bubble.right", title: "暂无话题", description: "小组里还没有话题")
      }.padding(8)
    }
  }
}
