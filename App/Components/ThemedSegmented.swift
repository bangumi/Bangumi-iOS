import SwiftUI

/// Segmented selection for short, fixed option sets (2–5 items). Use instead of
/// `.pickerStyle(.segmented)`. Classic renders `ClassicTabStrip`; glass renders
/// `GlassSegmented`.
struct ThemedSegmented<Value: Hashable, Label: View>: View {
  @Binding var selection: Value
  let items: [Value]
  let label: (Value) -> Label

  @Environment(\.theme) private var theme

  init(
    selection: Binding<Value>, items: [Value],
    @ViewBuilder label: @escaping (Value) -> Label
  ) {
    self._selection = selection
    self.items = items
    self.label = label
  }

  var body: some View {
    if theme.isClassic {
      ClassicTabStrip(selection: $selection, items: items, label: label)
    } else {
      GlassSegmented(selection: $selection, items: items, label: label)
    }
  }
}

/// Classic-theme tab strip: equal-width text tabs over a hairline, with a sliding
/// accent underline under the selected tab.
struct ClassicTabStrip<Value: Hashable, Label: View>: View {
  @Binding var selection: Value
  let items: [Value]
  let label: (Value) -> Label

  @Namespace private var indicator

  init(
    selection: Binding<Value>, items: [Value],
    @ViewBuilder label: @escaping (Value) -> Label
  ) {
    self._selection = selection
    self.items = items
    self.label = label
  }

  private func select(_ item: Value) {
    guard selection != item else { return }
    Haptics.selection()
    withAnimation(.contentSwap) {
      selection = item
    }
  }

  var body: some View {
    HStack(spacing: 0) {
      ForEach(items, id: \.self) { item in
        tab(item)
      }
    }
    .background(alignment: .bottom) {
      // Not `Divider()`: inside an HStack's background it inherits the
      // horizontal stack axis and draws a vertical line.
      Rectangle()
        .fill(Color(uiColor: .separator))
        .frame(height: 0.5)
    }
  }

  private func tab(_ item: Value) -> some View {
    let selected = selection == item
    return Button {
      select(item)
    } label: {
      label(item)
        .font(.subheadline.weight(selected ? .semibold : .regular))
        .foregroundStyle(selected ? Color.primary : Color.secondary)
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) {
          if selected {
            Capsule()
              .fill(Color.accentColor)
              .frame(height: 2)
              .padding(.horizontal, 12)
              .matchedGeometryEffect(id: "indicator", in: indicator)
          }
        }
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}
