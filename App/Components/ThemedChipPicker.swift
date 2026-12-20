import SwiftUI

/// Horizontally scrolling single-selection chip row. Use instead of
/// `.pickerStyle(.segmented)` when options are many, long, or carry counts.
/// Classic uses system button styles (glass on iOS 26+, bordered before);
/// glass uses `ThemedChipStyle`.
///
/// The row applies `horizontalPadding` inside the scroll content so chips can
/// scroll edge to edge; full-width call sites should not add their own horizontal
/// padding. Inside an already padded container, pass `horizontalPadding: 0`
/// (scroll clipping is disabled so chips still scroll into the padding).
struct ThemedChipPicker<Value: Hashable>: View {
  @Binding var selection: Value
  let items: [Value]
  let horizontalPadding: CGFloat
  let title: (Value) -> String
  let count: (Value) -> Int?

  @Environment(\.theme) private var theme

  init(
    selection: Binding<Value>,
    items: [Value],
    horizontalPadding: CGFloat = 8,
    title: @escaping (Value) -> String,
    count: @escaping (Value) -> Int? = { _ in nil }
  ) {
    self._selection = selection
    self.items = items
    self.horizontalPadding = horizontalPadding
    self.title = title
    self.count = count
  }

  private func select(_ item: Value) {
    guard selection != item else { return }
    Haptics.selection()
    withAnimation(.contentSwap) {
      selection = item
    }
  }

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 6) {
          ForEach(items, id: \.self) { item in
            chip(item)
              .id(item)
          }
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, 2)
      }
      .scrollClipDisabled()
      .onAppear {
        proxy.scrollTo(selection, anchor: .center)
      }
    }
  }

  @ViewBuilder
  private func chip(_ item: Value) -> some View {
    let selected = selection == item
    if theme.isClassic {
      Button {
        select(item)
      } label: {
        chipLabel(
          item,
          countStyle: selected ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.secondary))
      }
      .adaptiveButtonStyle(selected ? .borderedProminent : .bordered)
      .controlSize(.small)
    } else {
      Button {
        select(item)
      } label: {
        chipLabel(
          item,
          countStyle: selected
            ? AnyShapeStyle(Color.white.opacity(0.85)) : AnyShapeStyle(theme.tertiaryText))
      }
      .buttonStyle(.themedChip(isSelected: selected))
    }
  }

  private func chipLabel(_ item: Value, countStyle: AnyShapeStyle) -> some View {
    HStack(spacing: 4) {
      Text(title(item))
      if let value = count(item) {
        Text(glassCompactCount(value))
          .monospacedDigit()
          .foregroundStyle(countStyle)
      }
    }
    .lineLimit(1)
  }
}
