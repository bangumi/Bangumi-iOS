import OSLog
import SwiftUI

struct SubjectSlimRowView<Accessory: View>: View {
  @AppStorage("titlePreference") var titlePreference: TitlePreference = .original

  let subject: SlimSubjectDTO
  let collectionType: CollectionType
  /// Trailing control pinned to the bottom edge, aligned with the rating line.
  /// When present it owns the collection status, so the cover badge is hidden.
  let accessory: Accessory?

  init(subject: SlimSubjectDTO, collectionType: CollectionType, accessory: Accessory?) {
    self.subject = subject
    self.collectionType = collectionType
    self.accessory = accessory
  }

  /// Meta tags without the one duplicating the category badge, capped at 4.
  private var displayTags: [String] {
    let category = subject.type != .none ? subject.category : nil
    return Array(subject.metaTags.filter { $0 != category }.prefix(4))
  }

  private var rank: Int? {
    guard let rating = subject.rating, rating.rank > 0 else {
      return nil
    }
    return rating.rank
  }

  // Rank is pinned to the top edge and the accessory to the bottom edge, so
  // they line up with the title and the rating line respectively.
  @ViewBuilder
  private var trailingColumn: some View {
    if rank != nil || accessory != nil {
      VStack(alignment: .trailing, spacing: 4) {
        if let rank {
          Label(String(rank), systemImage: "chart.bar.xaxis")
            .labelStyle(.compact)
            .foregroundStyle(.accent)
            .font(.footnote)
        }
        Spacer(minLength: 0)
        if let accessory {
          accessory
        }
      }
      .frame(maxHeight: .infinity)
    }
  }

  var body: some View {
    HStack(alignment: .top) {
      ImageView(img: subject.images?.resize(.r200))
        .imageCollectionStatus(ctype: accessory == nil ? collectionType : nil)
        .imageStyle(width: 90, height: subject.type.coverHeight(for: 90))
        .imageType(.subject)
        .imageNSFW(subject.nsfw)
        .imageNavLink(subject.link)
      VStack(alignment: .leading, spacing: 4) {
        HStack(spacing: 4) {
          VStack(alignment: .leading) {
            HStack(spacing: 4) {
              if subject.type != .none {
                Image(systemName: subject.type.icon)
                  .foregroundStyle(.secondary)
                  .font(.footnote)
              }
              Text(subject.title(with: titlePreference).withLink(subject.link))
                .font(.headline)
                .lineLimit(1)
            }
          }
          Spacer(minLength: 0)
        }

        if let info = subject.info, !info.isEmpty {
          Text(info)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(2)
        }

        if subject.type != .none || !displayTags.isEmpty {
          HStack(spacing: 4) {
            if subject.type != .none {
              BorderView {
                Text(subject.category).lineLimit(1)
              }
            }
            ForEach(displayTags, id: \.self) { tag in
              Text(tag)
                .lineLimit(1)
                .padding(2)
                .background(.secondary.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
          }
          .foregroundStyle(.secondary)
          .font(.caption)
        }

        Spacer(minLength: 0)

        if let rating = subject.rating {
          HStack {
            if rating.total > 10, rating.score > 0 {
              StarsView(score: rating.score, size: 12)
              Text("\(rating.score.rateDisplay)")
                .font(.callout)
                .foregroundStyle(.orange)
              Text("(\(rating.total)人评分)")
                .foregroundStyle(.secondary)
            } else {
              StarsView(score: 0, size: 12)
              Text("(少于10人评分)")
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
          }
          .font(.footnote)
        }
      }
      .padding(.leading, 2)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      trailingColumn
    }
    .fixedSize(horizontal: false, vertical: true)
    .frame(minHeight: subject.type.coverHeight(for: 90))
    .padding(2)
    .clipShape(RoundedRectangle(cornerRadius: 10))
  }
}

extension SubjectSlimRowView where Accessory == EmptyView {
  init(subject: SlimSubjectDTO, collectionType: CollectionType) {
    self.init(subject: subject, collectionType: collectionType, accessory: nil)
  }
}

struct SubjectSlimListItemView: View {
  let subject: SlimSubjectDTO
  let initialCollectionType: CollectionType

  @AppStorage("isAuthenticated") private var isAuthenticated: Bool = false

  @State private var collectionType: CollectionType

  init(subject: SlimSubjectDTO, collectionType: CollectionType) {
    self.subject = subject
    self.initialCollectionType = collectionType
    self._collectionType = State(initialValue: collectionType)
  }

  private func loadCollectionType() async {
    do {
      let db = try await AppContext.shared.getDB()
      collectionType =
        try await db.getCollectionTypes(subjectIds: [subject.id])[subject.id] ?? .none
    } catch {
      Logger.app.error("Failed to load subject collection type: \(error)")
    }
  }

  private func handleSubjectInvalidation(_ notification: Notification) {
    guard ProgressSubjectInvalidation.subjectId(from: notification) == subject.id else {
      return
    }
    Task {
      await loadCollectionType()
    }
  }

  var body: some View {
    CardView {
      SubjectSlimRowView(
        subject: subject, collectionType: collectionType,
        accessory: SubjectCollectionStatusButton.isVisible(
          isAuthenticated: isAuthenticated, collectionType: collectionType)
          ? SubjectCollectionStatusButton(
            subjectId: subject.id,
            subjectType: subject.type,
            collectionType: collectionType,
            reload: loadCollectionType
          ) : nil
      )
    }
    .onChange(of: initialCollectionType) { _, newValue in
      collectionType = newValue
    }
    .onReceive(
      NotificationCenter.default.publisher(for: ProgressSubjectInvalidation.notificationName),
      perform: handleSubjectInvalidation
    )
  }
}
