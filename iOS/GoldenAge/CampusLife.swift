import JinnianCore
import SwiftUI

struct Records: View {
  let feature: Feature
  @State private var page = 1
  @State private var reload = 0
  init(_ feature: Feature) { self.feature = feature }
  private var endpoint: Endpoint {
    switch feature {
    case .attendance: return .attendance
    case .second: return .second
    case .sport: return .sport
    case .assessment: return .assessment
    case .exitSchool: return .exitSchool
    case .honors: return .honors
    case .survey: return .survey
    case .stay: return .stay
    case .donation: return .donation
    default: return .dorm
    }
  }
  var body: some View {
    List {
      if feature == .dorm {
        DormState()
        Query(.profile, refresh: reload) { person in
          LabeledContent(
            "在校",
            value: person["isInSchool"].text.isEmpty ? "—" : person["isInSchool"].yes ? "是" : "否")
          LabeledContent(
            "在寝", value: person["isInDorm"].text.isEmpty ? "—" : person["isInDorm"].yes ? "是" : "否")
        }
        NavigationLink("住宿备案记录") { Records(.stay) }
      }
      let paged = [Feature.attendance, .survey, .honors, .stay].contains(feature)
      Query(endpoint, paged ? pageFields(page) : [:], refresh: reload) { data in
        switch feature {
        case .sport:
          Fields(
            data,
            [
              ("allMiles", "累计里程"), ("allHours", "总时长"), ("allDays", "运动天数"), ("reward", "奖励"),
              ("punishment", "扣分"),
            ])
          Rows(data["mouthVoList"]) { month in
            NavigationLink {
              List {
                Rows(month["voList"]) { run in
                  Line(run.field("date"), run.joined("minutes", "speed"), run.field("mileage"))
                }
              }.navigationTitle("运动明细")
            } label: {
              Line(month.field("mouth"), month.field("allDays") + " 天", month.field("miles"))
            }
          }
        case .second:
          LabeledContent("第二课堂总分", value: data.field("allGrades", "—"))
          Rows(data["voList"]) { row in
            Line(
              row.field("title", row.field("reward")), row.joined("type", "rewardTime"),
              row.field("grades"))
          }
        case .exitSchool:
          if data == .null { Text("暂无办理信息") }
          Fields(
            data,
            [
              ("escrowFee", "代管费"), ("cardFee", "一卡通"), ("schoolFee", "学费"), ("bookNums", "未还书籍"),
              ("dormKeys", "寝室钥匙"), ("dorm", "寝室"),
            ])
        default:
          Rows(data) { item in record(item) }
          if paged && (data["records"].array != nil || data.array != nil) {
            Pages(number: $page, next: ((try? data.rows().count) ?? 0) >= 20)
          }
        }
      }
    }.navigationTitle(feature.rawValue).refreshable {
      page = 1
      reload += 1
    }
  }
  @ViewBuilder private func record(_ v: Value) -> some View {
    switch feature {
    case .attendance:
      let status = v.field("status", "待确认")
      HistoryLine(v.field("courseName"), v.joined("courseDate", "startTime", "classRoom"),
                  status, tone: ["旷课", "缺勤", "迟到", "早退"].contains(status) ? .orange : .primary)
    case .assessment:
      DisclosureGroup(v.field("term", "综合测评") + "　" + v.field("totalGrades", "—")) {
        Fields(
          v,
          [
            ("classRank", "班级排名"), ("dgrades", "德育"), ("zkcGrades", "课程"), ("zcxGrades", "创新"),
            ("tgrades", "体育"), ("mgrades", "美育"), ("lgrades", "劳育"), ("kfGrades", "扣分"),
          ])
      }
    case .stay:
      Line(v.joined("holidayName", "destination"), v.joined("startDate", "endDate", "remark"))
    case .honors:
      Line(v.field("name", "荣誉"), v.joined("content", "rewardDate", "level"), v.field("grades"))
    case .donation:
      Line(v.field("name", "捐赠记录"), v.joined("collegeName", "createTime"), v.field("money"))
    case .survey:
      Line(
        v.field("name", "问卷"), v.field("description"),
        v["isWrite"].yes ? "已填写" : v.field("formStatus"))
    default:
      Line(
        v.field("area", "公寓"), v.field("accessTime"),
        v["isIn"] == .null ? "" : v["isIn"].yes ? "进入" : "离开")
    }
  }
}

struct Drive: View {
  var parent = "0"
  var title = "云盘"
  @EnvironmentObject private var session: Session
  var body: some View {
    List {
      ForEach(session.isDemo ? [1] : [0, 1], id: \.self) { type in
        Section(type == 0 ? "文件夹" : "文件") {
          Query(
            .drive,
            [
              "parentId": parent, "type": String(type), "currentPage": "1",
              "pageSize": type == 0 ? "500" : "200",
            ]
          ) { list in
            Rows(list) { item in
              if type == 0 && !item.field("id").isEmpty && item.field("id") != parent {
                NavigationLink {
                  Drive(parent: item.field("id"), title: item.field("name"))
                } label: {
                  Label(item.field("name"), systemImage: "folder")
                }
              } else if type == 1 {
                Line(item.field("name"), item.joined("fileType", "updateTime"))
              }
            }
          }
        }
      }
    }.navigationTitle(title)
  }
}

struct Dining: View {
  var body: some View {
    List {
      Section("食堂菜单 · 下单请使用学校原有渠道") {
        Query(.dining) { list in
          Rows(list) { room in
            NavigationLink {
              FoodList(room: room)
            } label: {
              Line(room.field("name", "食堂"), room.field("address"))
            }
          }
        }
      }
    }.navigationTitle("食堂")
  }
}

private struct FoodList: View {
  let room: Value
  @State private var page = 1
  var body: some View {
    List {
      Query(.foods, pageFields(page).merging(["departmentId": room.field("id")]) { _, new in new })
      { data in
        Rows(data) { item in
          Line(item.field("name"), item.field("nums") == "0" ? "售罄" : "", item.field("price"))
        }
        Pages(number: $page, next: ((try? data.rows().count) ?? 0) == 20)
      }
    }.navigationTitle(room.field("name"))
  }
}

struct Electricity: View {
  @State private var page = 1
  var body: some View {
    List {
      NavigationLink("查询宿舍剩余电量") { PowerLevel() }
      Section("充值记录") {
        Query(.electric, pageFields(page)) { data in
          let values =
            data["list"].array != nil
            ? data["list"] : data["data"].array != nil ? data["data"] : data
          Rows(values) { item in
            Line(
              item.joined("buildingName", "roomName"), item.field("createTime"), item.field("price")
            )
          }
          Pages(number: $page, next: ((try? values.rows().count) ?? 0) >= 20)
        }
      }
    }.navigationTitle("电费")
  }
}

struct PowerLevel: View {
  @EnvironmentObject private var session: Session
  var index = 0
  var fields = [String: String]()
  let names = ["选择公寓", "选择楼栋", "选择楼层", "选择房间", "剩余电量"]
  var body: some View {
    List {
      Query([Endpoint.flats, .buildings, .floors, .rooms, .power][index], fields) { data in
        if index == 4 {
          LabeledContent("学校返回余量", value: data.field("rest", data.text.isEmpty ? "—" : data.text))
          Button(session.homeRoom == fields ? "已在本次登录中选用" : "用于丰富首页 · 本次登录") {
            session.homeRoom = fields
            UserDefaults.standard.set(true, forKey: "homeElectric")
          }.disabled(session.homeRoom == fields)
        } else {
          let values =
            data["list"].array != nil
            ? data["list"] : data["data"].array != nil ? data["data"] : data
          Rows(values) { item in
            NavigationLink(item.field("name", item.field("id", "未知"))) {
              PowerLevel(index: index + 1, fields: next(item.field("id")))
            }.disabled(item.field("id").isEmpty)
          }
        }
      }
    }.navigationTitle(names[index])
  }
  func next(_ id: String) -> [String: String] {
    var result = fields
    if index == 3 { result.removeValue(forKey: "floor") }
    result[["flatId", "buildingId", "floor", "roomId"][index]] = id
    return result
  }
}

struct Clubs: View {
  @EnvironmentObject private var session: Session
  @State private var search = ""
  @State private var query = ""
  @State private var page = 1
  var body: some View {
    List {
      Section {
        NavigationLink { MyClubs() } label: { Label("我的社团", systemImage: "person.2.circle.fill") }
      }
      Query(.clubs, params) { data in
        Rows(data) { club in
          NavigationLink {
            List {
              Query(.club, ["sno": club.field("sno")]) { detail in
                HStack {
                  ClubMark(club: detail.clubLogo == nil ? club : detail)
                  Text(detail.field("name", club.field("name"))).font(.headline)
                }
                Fields(
                  detail,
                  [
                    ("name", "社团"), ("category", "类别"), ("deptName", "学院"), ("advisor", "指导老师"),
                    ("monitorName", "负责人"), ("aim", "宗旨"), ("introduction", "简介"),
                    ("applyStatus", "申请状态"),
                  ])
                if detail["isIn"].yes {
                  Label("已加入", systemImage: "checkmark.circle")
                } else if !session.isDemo && detail.field("applyStatus") != "10"
                  && detail.field("sno") == club.field("sno")
                {
                  ConfirmAction("申请加入", detail: detail.field("name")) {
                    try await session.perform(.joinClub(detail.field("sno")))
                  }
                }
              }
            }.navigationTitle(club.field("name", "社团详情"))
          } label: {
            HStack(spacing: 12) {
              ClubMark(club: club)
              Line(club.field("name"), club.joined("category", "deptName"), club.field("peopleNums"))
            }
          }
          .disabled(club.field("sno").isEmpty)
        }
        Pages(number: $page, next: ((try? data.rows().count) ?? 0) >= 20)
      }
    }.navigationTitle("社团").searchable(text: $search, prompt: "输入社团名后搜索")
      .onSubmit(of: .search) {
        page = 1
        query = search
      }
      .onChange(of: search) { _, new in
        if new.isEmpty {
          page = 1
          query = ""
        }
      }
  }
  private var params: [String: String] {
    var fields = pageFields(page)
    if !query.isEmpty { fields["name"] = query }
    return fields
  }
}
