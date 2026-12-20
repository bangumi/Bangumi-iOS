import OSLog
import SwiftUI

struct SubjectReviewListView: View {
  let subjectId: Int

  @AppStorage("hideBlocklist") var hideBlocklist: Bool = false
  @AppStorage("blocklist") var blocklist: [Int] = []

  @State private var reloader = false

  func load(limit: Int, offset: Int) async -> PagedDTO<SubjectReviewDTO>? {
    do {
      let resp = try await SubjectService.getSubjectReviews(subjectId, limit: limit, offset: offset)
      return resp
    } catch {
      Notifier.shared.alert(error: error)
    }
    return nil
  }

  var body: some View {
    ScrollView {
      OffsetPagedView<SubjectReviewDTO, _>(reloader: reloader, nextPageFunc: load) { review in
        if !hideBlocklist || !blocklist.contains(review.user.id) {
          SubjectReviewItemView(item: review)
        }
      }
      .emptyPlaceholder {
        ThemedEmptyState(
          systemImage: "doc.richtext", title: "暂无评论", description: "还没有人写评论")
      }.padding(.horizontal, 8)
    }
    .buttonStyle(.navigation)
    .navigationTitle("评论")
    .navigationBarTitleDisplayMode(.inline)
  }
}
