import SwiftUI

struct SearchHistorySection: View {
  var onSelect: (String) -> Void

  private static let classicCollapsedLimit = 5

  @AppStorage("searchHistory") private var history: [String] = []

  @Environment(\.theme) private var theme

  @State private var expanded = false

  private func clear() {
    withAnimation(.default) {
      SearchHistory.clear()
      expanded = false
    }
  }

  private func remove(_ item: String) {
    withAnimation(.default) {
      SearchHistory.remove(item)
    }
  }

  var body: some View {
    if !history.isEmpty {
      if theme.isClassic {
        classicBody
      } else {
        glassBody
      }
    }
  }

  // MARK: - Classic

  private var classicVisibleHistory: [String] {
    if expanded {
      return history
    }
    return Array(history.prefix(Self.classicCollapsedLimit))
  }

  private var classicBody: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline) {
        Text("最近搜索")
          .font(.headline)
        Spacer()
        Button("清空", action: clear)
          .font(.subheadline)
      }
      VStack(spacing: 0) {
        ForEach(classicVisibleHistory, id: \.self) { item in
          classicRow(item)
          if item != classicVisibleHistory.last {
            Divider()
              .padding(.leading, 30)
          }
        }
        if history.count > Self.classicCollapsedLimit {
          Divider()
          classicExpandButton
        }
      }
    }
  }

  private func classicRow(_ item: String) -> some View {
    HStack(spacing: 0) {
      Button {
        onSelect(item)
      } label: {
        HStack(spacing: 10) {
          Image(systemName: "clock")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(width: 20)
          Text(item)
            .lineLimit(1)
            .foregroundStyle(.primary)
          Spacer(minLength: 8)
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      Button {
        remove(item)
      } label: {
        Image(systemName: "xmark")
          .font(.caption.weight(.semibold))
          .foregroundStyle(.tertiary)
          .frame(width: 32, height: 32)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
    }
    .contextMenu {
      Button("删除此记录", systemImage: "trash", role: .destructive) {
        remove(item)
      }
    }
  }

  private var classicExpandButton: some View {
    Button {
      withAnimation(.layoutShift) {
        expanded.toggle()
      }
    } label: {
      HStack(spacing: 4) {
        Text(expanded ? "收起" : "显示全部 \(history.count) 条")
        Image(systemName: "chevron.down")
          .font(.caption.weight(.semibold))
          .rotationEffect(.degrees(expanded ? 180 : 0))
      }
      .font(.subheadline)
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity)
      .padding(.vertical, 10)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  // MARK: - Glass

  private var glassBody: some View {
    VStack(alignment: .leading, spacing: 10) {
      ThemedSectionHeader("搜索历史", systemImage: "clock.arrow.circlepath") {
        Button("清空", action: clear)
      }
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 80), spacing: 8)],
        alignment: .leading,
        spacing: 8
      ) {
        ForEach(history, id: \.self) { item in
          Button {
            onSelect(item)
          } label: {
            Text(item)
              .lineLimit(1)
          }
          .buttonStyle(.themedChip(isSelected: false))
          .contextMenu {
            Button("删除此记录", systemImage: "trash", role: .destructive) {
              remove(item)
            }
          }
        }
      }
    }
  }
}
