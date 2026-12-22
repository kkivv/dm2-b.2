import JinnianCore
import SwiftUI

struct Messages: View {
  @EnvironmentObject private var session: Session
  @State private var refresh = 0
  var body: some View {
    List {
      Query(.channels, refresh: refresh) { data in
        Rows(data, empty: "暂无消息") { channel in
          if channel.field("id") != "2" {
            NavigationLink {
              Inbox(channel: channel)
            } label: {
              HStack {
                Image(
                  systemName: channel["isRead"].yes || (Int(channel.field("isRead")) ?? 0) > 0
                    ? "envelope.badge.fill" : "envelope.open"
                )
                .foregroundStyle(Color.pine).frame(width: 36)
                Line(
                  channel.field("appName", "通知"), channel.field("description"),
                  channel.field("lastTime"))
              }
            }.disabled(channel.field("id").isEmpty)
          }
        }
      }
    }.navigationTitle("消息").refreshable { refresh += 1 }.onAppear {
      if session.revision > 0 { refresh += 1 }
    }
  }
}
private struct Inbox: View {
  let channel: Value
  @EnvironmentObject private var session: Session
  @State private var page = 1
  var body: some View {
    List {
      Query(.inbox, ["appId": channel.field("id"), "currentPage": String(page), "pageSize": "99"]) {
        list in
        Rows(list, empty: "暂无通知") { item in
          NavigationLink {
            List {
              Section(item.field("createTime")) {
                Text(item.field("msgOverview", "消息详情")).font(.headline).textSelection(.enabled)
                if let fields = item["contentList"].array {
                  ForEach(fields.indices, id: \.self) { i in
                    Line(fields[i].field("key"), fields[i].field("value")).textSelection(.enabled)
                  }
                }
              }
              if let url = SchoolWeb.address(item.field("url")) {
                WebEntry(name: "学校网页", url: url)
              } else if let feature = Feature.route(item) {
                NavigationLink("打开相关服务") { FeaturePage(feature: feature) }
              }
            }.navigationTitle(item.field("appName", "通知"))
          } label: {
            Line(item.field("msgOverview", "查看内容"), item.field("createTime"))
          }
        }
        Pages(number: $page, next: ((try? list.rows().count) ?? 0) >= 99)
      }
      ConfirmAction("全部标为已读", detail: "将此分类的消息标为已读。", success: "已提交已读状态。") {
        try await session.load(.read, ["appId": channel.field("id"), "showLoading": "true"])
      }
    }.navigationTitle(channel.field("appName", "通知"))
  }
}

struct Profile: View {
  @EnvironmentObject private var session: Session
  @AppStorage("appearance") private var appearance = 0
  @State private var refresh = 0
  @State private var leaving = false
  var body: some View {
    List {
      Section {
        Query(.profile, refresh: refresh) { data in
          HStack(spacing: 16) {
            AvatarView(owner: session.avatarOwner).id(session.avatarOwner)
            VStack(alignment: .leading, spacing: 5) {
              HStack(spacing: 12) {
                Text(data.field("name", "校园用户"))
                  .font(.title2.bold())

                let dorm = data["isInDorm"]
                let school = data["isInSchool"]

                HStack(spacing: 4) {
                  Circle()
                    .fill(dorm.text.isEmpty ? Color.gray : dorm.yes ? Color.green : Color.orange)
                    .frame(width: 6, height: 6)

                  Text(dorm.text.isEmpty ? "寝室未知" : dorm.yes ? "在寝" : "离寝")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }

                HStack(spacing: 4) {
                  Circle()
                    .fill(school.text.isEmpty ? Color.gray : school.yes ? Color.green : Color.orange)
                    .frame(width: 6, height: 6)

                  Text(school.text.isEmpty ? "学校未知" : school.yes ? "在校" : "离校")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
              }
              if !data.field("days").isEmpty {
                Text("相遇第 \(data.field("days")) 天").foregroundStyle(.secondary)
              }
            }
          }.padding(.vertical, 8)
        }
        NavigationLink("学生画像与证件照") { StudentInfo() }
        NavigationLink("我的待办") { TasksView() }
        NavigationLink("我参加的活动") { Events(mine: true) }
        NavigationLink("我的预约") { LibraryHistory() }
        NavigationLink("一卡通") { Wallet() }
      }
      Section("偏好设置") {
        Picker("外观", selection: $appearance) {
          Text("跟随系统").tag(0)
          Text("浅色").tag(1)
          Text("深色").tag(2)
        }
        NavigationLink("首页常用") { Shortcuts() }
        NavigationLink("课程提醒") { CourseAlertSettings() }
        NavigationLink("运行记录") {
          List {
            Section("最近 30 次请求 · 仅当前会话") {
              if session.activity.isEmpty { Text("暂无记录") }
              ForEach(session.activity.indices, id: \.self) { i in
                Text(session.activity[i]).font(.footnote.monospaced())
              }
            }
          }.navigationTitle("运行记录")
        }
        NavigationLink("关于金年 Pro") {
          List {
            LeafMark()
            LabeledContent("版本", value: "0.2 · B 批")
            Link("天气数据 · Open-Meteo (CC BY 4.0)", destination: URL(string: "https://open-meteo.com/")!)
            Link("省市区数据 · Vant 2.2.0 (MIT)", destination: URL(string: "https://www.npmjs.com/package/@vant/area-data")!)
            Text("非学校官方应用。仅在你选择真实登录后使用学校服务。保持登录与记住密码可分开选择。退出后仍可自动填入已保存的账号密码，登录页可彻底忘记。")
            Text("课表按中国标准时间展示。学校网页可能需要再次登录。在线功能尚待学校环境核验，重要结果请以学校记录为准。")
            Text("参考 GoldenAge Pro 3.6.2 学生版 · AGPL-3.0。")
          }.navigationTitle("关于")
        }
      }
      Button(session.isDemo ? "结束体验" : "退出登录", role: .destructive) { leaving = true }
        .disabled(session.writing)
        .confirmationDialog("确认退出？", isPresented: $leaving, titleVisibility: .visible) {
          Button("退出", role: .destructive) { session.signOut() }
          Button("取消", role: .cancel) {}
        }
    }.navigationTitle("我的").refreshable { refresh += 1 }
  }
}

struct EventLink: View {
  let row: Value
  var body: some View {
    NavigationLink {
      EventInfo(id: row.field("id", row.field("activityId")))
    } label: {
      Line(
        row.field("theme", row.field("activityName", "校园活动")),
        row.joined("activityTime", "activityAddress"), row.field("communityName"))
    }.disabled(row.field("id", row.field("activityId")).isEmpty)
  }
}

struct Events: View {
  @EnvironmentObject private var session: Session
  @State private var page = 1
  @State private var refresh = 0
  @State private var search = ""
  var mine = false
  var body: some View {
    List {
      if mine {
        CreditSections(refresh: refresh)
      } else {
        Section {
          NavigationLink { Events(mine: true) } label: {
            Label("我参加的活动", systemImage: "person.crop.circle.badge.checkmark")
              .font(.headline).foregroundStyle(Color.indigo)
          }
        }
      }
      Section(mine ? "参与记录" : "全部活动") {
      Query(mine ? .mine : .events, params, refresh: refresh) { data in
        Rows(data, empty: "暂无活动") { item in
          if search.isEmpty
            || item.joined("theme", "activityName", "communityName")
              .localizedCaseInsensitiveContains(search)
          {
            EventLink(row: item)
          }
        }
        Pages(number: $page, next: ((try? data.rows().count) ?? 0) >= 20)
      }
      }
    }.navigationTitle(mine ? "我参加的活动" : "校园活动")
      .onAppear { if session.revision > 0 { refresh += 1 } }
      .searchable(text: $search, prompt: "搜索本页活动").refreshable { refresh += 1 }
  }
  private var params: [String: String] {
    var p = pageFields(page)
    if mine { p["status"] = "全部" }
    return p
  }
}

struct EventInfo: View {
  let id: String
  @EnvironmentObject private var session: Session
  @State private var refresh = 0
  var body: some View {
    List {
      Query(.event, ["id": id], refresh: refresh) { event in
        Section {
          Text(event.field("theme", "活动信息")).font(.title2.bold())
          Fields(
            event,
            [
              ("communityName", "主办方"), ("activityTime", "时间"), ("activityAddress", "地点"),
              ("activityTarget", "对象"), ("peopleNums", "计划人数"), ("activityFlow", "安排"),
            ])
        }
        if event.field("id") == id {
          if event["isCancelRegister"].yes {
            ConfirmAction("取消报名", detail: event.field("theme")) {
              try await session.load(.cancelJoin, ["id": id])
            }
          } else if event["isApply"].yes {
            Label("已报名", systemImage: "checkmark.circle")
          } else if event["isPublic"].yes && event["isRegister"].yes {
            ConfirmAction("报名", detail: event.field("theme")) {
              try await session.load(.join, ["id": id])
            }
          } else {
            Text("当前没有可用的报名操作")
          }
        }
        if !session.isDemo && event.field("id") == id && event["isApply"].yes
          && event["isPublic"].yes && event["isAppraise"].yes && !event["isHasAppraise"].yes
        {
          NavigationLink("活动评价") { ActivityRating(id: id) }
        }
        NavigationLink("核对我的活动") { Events(mine: true) }
      }.id(refresh)
    }.navigationTitle("活动详情").refreshable { refresh += 1 }
  }
}

struct Agenda: View {
  @EnvironmentObject private var session: Session
  @State private var month = Date()
  @State private var adding = false
  var body: some View {
    List {
      DatePicker("选择月份中的任一天", selection: $month, displayedComponents: .date)
      Section(CampusTime.format(month, "yyyy年 M月")) {
        Query(.agenda, ["monthStr": CampusTime.format(month, "yyyy-MM")], refresh: session.revision)
        { data in
          Rows(data, empty: "本月没有日程") { day in
            if let list = day["dataList"].array, !list.isEmpty {
              Text(day.field("date")).font(.headline)
              ForEach(list.indices, id: \.self) { i in
                Line(
                  list[i].field("title", "日程"), list[i].field("content"),
                  list[i].field("reminderTime"))
              }
            }
          }
        }
      }
    }.navigationTitle("日程")
      .toolbar { Button("新建") { adding = true } }
      .sheet(isPresented: $adding) { NewAgenda(date: month) }
  }
}
private struct NewAgenda: View {
  @EnvironmentObject private var session: Session
  @Environment(\.dismiss) private var dismiss
  @State var date: Date
  @State private var title = ""
  @State private var notes = ""
  var body: some View {
    NavigationStack {
      Form {
        TextField("标题", text: $title)
        DatePicker("时间", selection: $date)
        TextField("内容", text: $notes, axis: .vertical)
        ConfirmAction("保存日程", detail: title + "\n" + CampusTime.format(date, "yyyy-MM-dd HH:mm")) {
          try await session.load(
            .addAgenda,
            [
              "title": title, "content": notes,
              "reminderTime": CampusTime.format(date, "yyyy-MM-dd HH:mm:00"),
            ])
        }.disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
      }.navigationTitle("新建日程").toolbar { Button("关闭") { dismiss() } }
    }
  }
}
