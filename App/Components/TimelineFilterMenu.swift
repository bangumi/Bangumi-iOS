import SwiftUI

struct TimelineFilterMenu: View {
  @Binding var filter: TimelineFilter

  @Environment(\.theme) private var theme

  private let statusOptions: [TimelineFilter] = [
    .status, .statusSay, .statusSign, .statusNickname,
  ]
  private let dailyOptions: [TimelineFilter] = [
    .daily, .dailyAddFriend, .dailyJoinGroup, .dailyCreateGroup, .dailyRegister,
  ]
  private let categoryOptions: [TimelineFilter] = [
    .subject, .progress, .wiki, .blog, .index, .mono, .doujin,
  ]

  @ViewBuilder
  var body: some View {
    if theme.isClassic {
      menu
        .adaptiveButtonStyle(filter.isActive ? .borderedProminent : .bordered)
        .controlSize(.small)
    } else {
      menu
        .buttonStyle(.themedChip(isSelected: filter.isActive))
    }
  }

  private var menu: some View {
    Menu {
      Picker("时间线类型", selection: $filter) {
        Text(TimelineFilter.all.menuTitle).tag(TimelineFilter.all)
        Menu("吐槽") {
          Picker("吐槽", selection: $filter) {
            ForEach(statusOptions) { option in
              Text(option.menuTitle).tag(option)
            }
          }
        }
        Menu("日常") {
          Picker("日常", selection: $filter) {
            ForEach(dailyOptions) { option in
              Text(option.menuTitle).tag(option)
            }
          }
        }
        ForEach(categoryOptions) { option in
          Text(option.menuTitle).tag(option)
        }
      }
    } label: {
      HStack(spacing: 5) {
        Text(filter.isActive ? filter.title : "筛选")
        Image(systemName: "chevron.down")
          .font(.system(size: 9, weight: .semibold))
      }
      .animation(.contentSwap, value: filter)
    }
  }
}
