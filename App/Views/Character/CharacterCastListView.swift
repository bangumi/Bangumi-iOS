import Flow
import SwiftUI

struct CharacterCastListView: View {
  let characterId: Int

  @State private var type: CastType = .none
  @State private var reloader = false

  @Environment(\.theme) private var theme

  func load(limit: Int, offset: Int) async -> PagedDTO<CharacterCastDTO>? {
    do {
      let resp = try await CharacterService.getCharacterCasts(
        characterId, type: type, limit: limit, offset: offset)
      return resp
    } catch {
      Notifier.shared.alert(error: error)
    }
    return nil
  }

  @ViewBuilder
  private var classicBody: some View {
    ThemedChipPicker(
      selection: $type,
      items: CastType.allCases,
      title: \.description
    )
    .onChange(of: type) { _, _ in
      withAnimation(.default) {
        reloader.toggle()
      }
    }
    ScrollView {
      OffsetPagedView<CharacterCastDTO, _>(reloader: reloader, nextPageFunc: load) { item in
        CharacterCastItemView(item: item)
      }
      .emptyPlaceholder {
        ThemedEmptyState(
          systemImage: "square.stack", title: "暂无出演作品", description: "当前筛选下没有出演记录")
      }
      .padding(8)
    }
    .buttonStyle(.navigation)
  }

  var body: some View {
    Group {
      if theme.isClassic {
        classicBody
      } else {
        GlassCharacterCastListView(characterId: characterId)
      }
    }
    .navigationTitle("出演作品")
    .navigationBarTitleDisplayMode(.inline)
  }
}
