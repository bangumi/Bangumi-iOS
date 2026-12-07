import Foundation

/// Server-side timeline filter (`tml_cat` + optional `tml_type`).
/// `type` is only sent alongside `cat`, matching the `/p1/timeline` contract.
enum TimelineFilter: String, CaseIterable, Identifiable, Hashable {
  case all
  case status
  case statusSay
  case statusSign
  case statusNickname
  case subject
  case progress
  case daily
  case dailyAddFriend
  case dailyJoinGroup
  case dailyCreateGroup
  case dailyRegister
  case wiki
  case blog
  case index
  case mono
  case doujin

  var id: Self { self }

  var cat: TimelineCat? {
    switch self {
    case .all:
      return nil
    case .status, .statusSay, .statusSign, .statusNickname:
      return .status
    case .subject:
      return .subject
    case .progress:
      return .progress
    case .daily, .dailyAddFriend, .dailyJoinGroup, .dailyCreateGroup, .dailyRegister:
      return .daily
    case .wiki:
      return .wiki
    case .blog:
      return .blog
    case .index:
      return .index
    case .mono:
      return .mono
    case .doujin:
      return .doujin
    }
  }

  var type: Int? {
    switch self {
    case .statusSay:
      return 1
    case .statusSign:
      return 0
    case .statusNickname:
      return 2
    case .dailyAddFriend:
      return 2
    case .dailyJoinGroup:
      return 3
    case .dailyCreateGroup:
      return 4
    case .dailyRegister:
      return 1
    default:
      return nil
    }
  }

  var isActive: Bool {
    cat != nil
  }

  var menuTitle: String {
    switch self {
    case .status, .daily:
      return "全部"
    case .statusSay:
      return "仅吐槽"
    default:
      return title
    }
  }

  var title: String {
    switch self {
    case .all:
      return "全部"
    case .status:
      return "吐槽"
    case .statusSay:
      return "吐槽"
    case .statusSign:
      return "更新签名"
    case .statusNickname:
      return "修改昵称"
    case .subject:
      return "收藏"
    case .progress:
      return "进度"
    case .daily:
      return "日常"
    case .dailyAddFriend:
      return "添加好友"
    case .dailyJoinGroup:
      return "加入小组"
    case .dailyCreateGroup:
      return "创建小组"
    case .dailyRegister:
      return "注册"
    case .wiki:
      return "维基"
    case .blog:
      return "日志"
    case .index:
      return "目录"
    case .mono:
      return "人物"
    case .doujin:
      return "天窗"
    }
  }

  func matches(_ item: TimelineDTO) -> Bool {
    if let cat, item.cat != cat {
      return false
    }
    if let type, item.type != type {
      return false
    }
    return true
  }
}
