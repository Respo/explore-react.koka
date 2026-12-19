module demo/lab/view

import demo/model
import demo/lab/events
import demo/shared
import demo/lab/state
import library/bridge
import library/search
import ui/components
import explore/react

fun severity_tone(item : incident) : string
  match item.severity
    Severity_p1 -> "red"
    Severity_p2 -> "amber"
    Severity_p3 -> "blue"

fun status_tone(item : incident) : string
  match item.status
    Status_acked -> "green"
    Status_investigating -> "amber"
    Status_firing -> "red"

fun incident_card(item : incident) : app_view vnode
  val iid = incident/id(item)
  val (Incident_local_state(expanded, draft), dispatch_local) = use_store(incident_local_store, initial = Incident_local_state(False, ""))
  val send_current = fn() {
    emit_lab(Send_reply(iid, draft))
    if draft != "" then dispatch_local(Finish_incident_reply) else ()
  }
  val toggle_label = if expanded then "Collapse" else "Expand"
  val preview_text = if draft == "" then "local draft: <empty>" else "local draft: " ++ draft
  val collapsed_text = if draft == "" then "Draft is local and still empty." else "Draft saved locally for this card."
  val detail_node = if expanded then
    div([
      p("server: " ++ item.server_note, class = "mono"),
      p("updated by: " ++ item.updated_by, class = "mono"),
      p(preview_text, class = "mono"),
    ], class = "incident-detail-grid")
  else
    p(collapsed_text, class = "mono")
  article([
    div([
      div([
        strong(item.title, class = "incident-title"),
        span(item.summary, class = "case-detail"),
      ], class = "incident-title-wrap"),
      div([
        ui_tag(item.severity.show_severity, tone = severity_tone(item)),
        ui_tag(item.status.show_status, tone = status_tone(item)),
      ], class = "incident-badges"),
    ], class = "incident-head"),
    div([
      ui_button(toggle_label, size = "sm", click = on_click("toggle-expanded") { dispatch_local(Toggle_incident) }),
      input_text(
        draft,
        key = "lab-draft-" ++ iid.show,
        class = "input incident-input",
        input = on_input("draft-input") fn(value) dispatch_local(Change_incident_draft(value)),
        enter = on_enter("send-reply") { send_current() },
        placeholder = "Local reply draft, per card..."),
      ui_button("Send reply", variant = "primary", size = "sm", click = on_click("send-reply") { send_current() }),
    ], class = "incident-controls"),
    detail_node,
  ], key = "incident-" ++ iid.show, class = "incident-card")

fun incident_grid(lab : workflow_lab) : app_view vnode
  div(components(lab.incidents, group = "incidents", key = fn(item) incident/id(item).show, render = incident_card), class = "incident-grid")

fun activity_panel(lab : workflow_lab) : <div> vnode
  aside([
    strong("Workflow activity", class = "ui-card-title"),
    p("Each sync or reply appends a line verified in Koka tests.", class = "case-detail"),
    ul(map-indexed(lab.activity_log, fn(index, line) li_text(line, key = "activity-" ++ index.show, class = "activity-item")), class = "activity-list"),
  ], class = "mini-panel activity-panel")

fun lab_panel_title(route_name : string) : string
  if route_name == "lab-search" then "Async Command Search"
  else if route_name == "effects-suspense" || route_name == "lab-bridge" then "Suspense & Transition Bridge"
  else "Incident Ops Console"

fun lab_panel_note(route_name : string) : string
  if route_name == "lab-search" then "Debounced auto-run, timeout racing, stale-result retention, and menu catalog search."
  else if route_name == "effects-suspense" || route_name == "lab-bridge" then "Powered by real ctl suspend, transition_suspense, and nested suspense_with boundaries."
  else "Incident workflow composing fine-grained `audit_log`, `clock`, `timer`, `current_operator`, and `lab_api` effects."

fun lab_panel_sections(route_name : string, lab : workflow_lab) : app_view list<vnode>
  if route_name == "lab-search" then
    [render_search_panel(
      lab.search_demo,
      on_input = on_input("search-query") fn(value) emit_lab(Change_search_query(value)),
      on_submit = on_enter("submit-search") { emit_lab(Submit_search) },
      on_select = fn(menu_item) on_click("search-" ++ search_menu_item/id(menu_item)) {
        emit_lab(Search_for(search_menu_item/query_hint(menu_item)))
      })]
  else if route_name == "effects-suspense" || route_name == "lab-bridge" then
    [render_bridge_panel(
      lab.bridge_demo,
      summary = summary_chip,
      on_select = fn(case_name) on_click("bridge-" ++ case_name) {
        emit_lab(Load_bridge_case(case_name))
      })]
  else
    [
      div([
        ui_button("Load mock board", click = on_click("load-board") { emit_lab(Load_board) }),
        ui_button("Run staged sync", variant = "primary", click = on_click("run-sync") { emit_lab(Run_sync) }),
        ui_tag("status: " ++ lab.sync_status, tone = "blue"),
      ], class = "button-row"),
      div([
        incident_grid(lab),
        activity_panel(lab),
      ], class = "lab-body-grid"),
    ]

pub fun lab_panel(item : model, key : string = "panel") : app_view vnode
  feature_root("lab", key) {
    val lab = item.lab
    val open_count = length(filter(lab.incidents, fn(incident_item) match incident_item.status { Status_acked -> False; _ -> True }))
    ui_card(
      lab_panel_title(item.route_name),
      subtitle = lab_panel_note(item.route_name),
      extra = ui_tag("last sync: " ++ lab.last_sync_label, tone = "neutral"),
      key = feature_key(),
      class = "lab-panel",
      children = [
        div([
          ui_stat("Incidents", length(lab.incidents).show),
          ui_stat("Open", open_count.show, tone = if open_count > 0 then "warning" else "success"),
          ui_stat("Last Sync", lab.last_sync_label, tone = "primary"),
        ], class = "stats-row"),
      ] ++ lab_panel_sections(item.route_name, lab))
  }
