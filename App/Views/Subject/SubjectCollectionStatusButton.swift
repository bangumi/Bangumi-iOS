import SwiftUI

/// Circular collection status button shown on subject list cards. Collected
/// subjects show the status icon on a light tint of the status color;
/// uncollected subjects show an outlined plus. Cards that show this button
/// should not also show the cover collection badge.
struct SubjectCollectionStatusButton: View {
  static func isVisible(isAuthenticated: Bool, collectionType: CollectionType) -> Bool {
    isAuthenticated || collectionType != .none
  }

  let subjectId: Int
  let subjectType: SubjectType
  let collectionType: CollectionType
  var reload: (() async -> Void)? = nil

  @AppStorage("isAuthenticated") private var isAuthenticated: Bool = false

  @Environment(\.theme) private var theme
  @State private var showCollectionBox = false

  private var isCollected: Bool {
    collectionType != .none
  }

  private var title: String {
    isCollected ? collectionType.description(subjectType) : "收藏"
  }

  private var icon: String {
    isCollected ? collectionType.icon : "plus"
  }

  private var tint: Color {
    isCollected ? collectionType.color : theme.accent
  }

  var body: some View {
    if Self.isVisible(isAuthenticated: isAuthenticated, collectionType: collectionType) {
      Button {
        showCollectionBox = true
      } label: {
        Image(systemName: icon)
          .font(.system(size: 12))
          .foregroundStyle(tint)
          .frame(width: 26, height: 26)
          .background {
            if isCollected {
              Circle().fill(tint.opacity(0.15))
            } else {
              Circle().strokeBorder(tint.opacity(0.35), lineWidth: 1)
            }
          }
          .padding(2)
          .contentShape(Circle())
      }
      .buttonStyle(.plain)
      .disabled(!isAuthenticated)
      .accessibilityLabel(isCollected ? "编辑收藏状态：\(title)" : "添加收藏")
      .sheet(isPresented: $showCollectionBox) {
        SubjectCollectionBoxView(subjectId: subjectId, onSaved: reload)
      }
    }
  }
}
