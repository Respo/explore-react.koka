module demo/templates/crud

import demo/model
import ui/components
import ui/display
import ui/form
import ui/overlay
import explore/react

// Enterprise Admin CRUD Console template.
// Stress-tests: global model CRUD + local filters/pagination + Portal Create Modal
// + Portal Inspect/Edit Drawer + NESTED Portal Transfer Modal + Popconfirm + Toasts
// + Error Boundary isolation inside a single cohesive page.

fun role_tone(role : string) : string
  if role == "Admin" then "red"
  else if role == "Engineer" then "blue"
  else "green"

fun role_options() : list<select_option>
  [
    Select_option("Admin", "Admin"),
    Select_option("Engineer", "Engineer"),
    Select_option("Operator", "Operator"),
  ]

fun region_options() : list<select_option>
  [
    Select_option("ap-sg", "ap-sg (Singapore)"),
    Select_option("us-east", "us-east (Virginia)"),
    Select_option("eu-west", "eu-west (Frankfurt)"),
  ]

fun slice_items<a>(items : list<a>, start_idx : int, count : int) : list<a>
  if count <= 0 then Nil
  else match items
    Nil -> Nil
    Cons(head, rest) ->
      if start_idx > 0 then slice_items(rest, start_idx - 1, count)
      else Cons(head, slice_items(rest, 0, count - 1))

fun member_matches(m : directory_member, query : string, role_filter : string, status_filter : string) : bool
  val q = to-lower(trim(query))
  val ok_q = q == "" || to-lower(m.name).contains(q) || to-lower(m.email).contains(q) || to-lower(m.region).contains(q)
  val ok_role = role_filter == "all" || m.role == role_filter
  val ok_status =
    if status_filter == "active" then m.enabled
    else if status_filter == "disabled" then not(m.enabled)
    else True
  ok_q && ok_role && ok_status

fun member_row_view(m : directory_member, on_inspect : (int) -> react_event<app_event_effect> ()) : app_view vnode
  val mid = directory_member/id(m)
  component("member-row", mid.show) {
    tr([
      td([
        div([
          strong(m.name, class = "crud-member-name"),
          span(m.email, class = "case-detail mono"),
        ], class = "crud-member-cell"),
      ]),
      td([ui_tag(m.role, tone = role_tone(m.role))]),
      td_text(m.region, class = "mono"),
      td([ui_progress(m.quota, tone = if m.quota >= 85 then "amber" else "blue", key = "quota-" ++ mid.show)]),
      td([
        ui_switch(
          "member-en-" ++ mid.show,
          m.enabled,
          if m.enabled then "Active" else "Paused",
          on_toggle = fn() emit_directory(Toggle_member_enabled(mid))),
      ]),
      td([
        div([
          ui_button("Inspect", size = "sm", click = on_click("inspect") { on_inspect(mid) }),
          ui_popconfirm(
            "del-member-" ++ mid.show,
            "Delete",
            "Remove " ++ m.name ++ "?",
            description = "This removes the member from the global directory.",
            confirm_label = "Delete",
            placement = "top",
            on_confirm = fn() emit_directory(Delete_member(mid))),
        ], class = "button-row"),
      ]),
    ], key = "member-tr-" ++ mid.show)
  }

fun create_member_modal(open : bool, on_close : () -> react_event<app_event_effect> ()) : app_view vnode
  component("create-member-modal", "form") {
    val (name, set_name) = use_local("name", "")
    val (email, set_email) = use_local("email", "")
    val (role, set_role) = use_local("role", "Engineer")
    val (region, set_region) = use_local("region", "ap-sg")
    val (quota, set_quota) = use_local("quota", 50)
    val (err, set_err) = use_local("err", "")
    val submit = fn() {
      if trim(name) == "" then set_err("Name is required.")
      else if trim(email) == "" || not(email.contains("@")) then set_err("Enter a valid email address.")
      else {
        emit_directory(Add_member(trim(name), trim(email), role, region, quota))
        set_name("")
        set_email("")
        set_err("")
        on_close()
      }
    }
    ui_modal(
      "crud-create",
      open = open,
      title = "Add Directory Member",
      subtitle = "Rendered via create_portal(Portal_modal) with local form state and validation.",
      on_close = fn() { set_err(""); on_close() },
      body = fn() [
        if err == "" then empty() else ui_alert("Validation Error", err, tone = "error"),
        ui_input_field("new-name", "Full Name", name, placeholder = "e.g. Kai Tanaka", on_change = fn(v) { set_name(v); set_err("") }),
        ui_input_field("new-email", "Email Address", email, placeholder = "kai@respo.dev", on_change = fn(v) { set_email(v); set_err("") }),
        div([
          div([
            span("Role", class = "ui-field-label"),
            ui_select("new-role", role_options(), role, on_change = fn(v) set_role(v)),
          ], class = "ui-field"),
          div([
            span("Region", class = "ui-field-label"),
            ui_select("new-region", region_options(), region, on_change = fn(v) set_region(v)),
          ], class = "ui-field"),
        ], class = "preview-grid"),
        ui_input_number("new-quota", "Resource Quota (%)", quota, min_val = 10, max_val = 100, step = 5, on_change = fn(v) set_quota(v)),
      ],
      footer = [
        ui_button("Cancel", click = on_click("create-cancel") { set_err(""); on_close() }),
        ui_button("Create Member", variant = "primary", click = on_click("create-submit") { submit() }),
      ])
  }

fun inspect_member_drawer(
  target : maybe<directory_member>,
  open : bool,
  on_close : () -> react_event<app_event_effect> (),
  on_exited : () -> react_event<app_event_effect> ()
) : app_view vnode
  match target
    Nothing -> empty()
    Just(m) -> {
      val mid = directory_member/id(m)
      component("inspect-member", mid.show) {
        val (draft_name, set_draft_name) = use_local("draft-name", m.name)
        val (draft_role, set_draft_role) = use_local("draft-role", m.role)
        val (draft_region, set_draft_region) = use_local("draft-region", m.region)
        val (draft_quota, set_draft_quota) = use_local("draft-quota", m.quota)
        val (draft_enabled, set_draft_enabled) = use_local("draft-enabled", m.enabled)
        val (was_open, set_was_open) = use_local("was-open", False)
        val (transfer_open, set_transfer_open) = use_local("transfer-open", False)
        val (transfer_role, set_transfer_role) = use_local("transfer-role", "Admin")
        val (transfer_reason, set_transfer_reason) = use_local("transfer-reason", "")
        val fresh_open = open && not(was_open)
        if fresh_open then {
          set_was_open(True)
          if draft_name != m.name then set_draft_name(m.name) else ()
          if draft_role != m.role then set_draft_role(m.role) else ()
          if draft_region != m.region then set_draft_region(m.region) else ()
          if draft_quota != m.quota then set_draft_quota(m.quota) else ()
          if draft_enabled != m.enabled then set_draft_enabled(m.enabled) else ()
        } else if not(open) && was_open then {
          set_was_open(False)
        } else ()
        val eff_name = if fresh_open then m.name else draft_name
        val eff_role = if fresh_open then m.role else draft_role
        val eff_region = if fresh_open then m.region else draft_region
        val eff_quota = if fresh_open then m.quota else draft_quota
        val eff_enabled = if fresh_open then m.enabled else draft_enabled
        ui_drawer(
          "crud-inspect-" ++ mid.show,
          open = open,
          title = m.name,
          subtitle = m.email ++ " · ID #" ++ mid.show,
          extra = ui_tag(m.role, tone = role_tone(m.role)),
          on_close = on_close,
          on_exited = on_exited,
          body = fn() [
            ui_descriptions([
              Desc_item("Current Region", m.region),
              Desc_item("Status", if m.enabled then "Active" else "Paused"),
              Desc_item("Quota", m.quota.show ++ "%"),
              Desc_item("Member ID", "#" ++ mid.show),
            ], columns = 2),
            ui_divider("Edit Profile"),
            ui_input_field("edit-name-" ++ mid.show, "Full Name", eff_name, on_change = fn(v) set_draft_name(v)),
            div([
              div([
                span("Role", class = "ui-field-label"),
                ui_select("edit-role-" ++ mid.show, role_options(), eff_role, on_change = fn(v) set_draft_role(v)),
              ], class = "ui-field"),
              div([
                span("Region", class = "ui-field-label"),
                ui_select("edit-region-" ++ mid.show, region_options(), eff_region, on_change = fn(v) set_draft_region(v)),
              ], class = "ui-field"),
            ], class = "preview-grid"),
            ui_input_number("edit-quota-" ++ mid.show, "Resource Quota (%)", eff_quota, min_val = 0, max_val = 100, step = 5, on_change = fn(v) set_draft_quota(v)),
            ui_switch("edit-enabled-" ++ mid.show, eff_enabled, if eff_enabled then "Account Enabled" else "Account Paused", on_toggle = fn() set_draft_enabled(not(eff_enabled))),
            ui_divider("Privileged Actions"),
            ui_button("Transfer / Escalate Role (Nested Modal)", variant = "dashed", click = on_click("open-transfer") { set_transfer_open(True) }),
            // Nested Portal Modal constructed strictly INSIDE the Drawer body thunk!
            ui_modal(
              "crud-transfer-" ++ mid.show,
              open = transfer_open,
              title = "Transfer / Escalate Role",
              subtitle = "Nested Portal_modal stacked ABOVE the Drawer (press Escape to close only this modal).",
              on_close = fn() set_transfer_open(False),
              body = fn() [
                ui_alert("Nested Portal Active", "This modal sits strictly on top of the Inspect Drawer in .portal-layer-overlays.", tone = "warning"),
                div([
                  span("Target Role", class = "ui-field-label"),
                  ui_select("trf-role-" ++ mid.show, role_options(), transfer_role, on_change = fn(v) set_transfer_role(v)),
                ], class = "ui-field"),
                ui_textarea_field("trf-reason-" ++ mid.show, "Audit Reason", transfer_reason, placeholder = "Explain why this role transfer is needed...", on_change = fn(v) set_transfer_reason(v)),
              ],
              footer = [
                ui_button("Cancel", click = on_click("trf-cancel") { if transfer_open then set_transfer_open(False) else () }),
                ui_button("Confirm Transfer", variant = "primary", click = on_click("trf-confirm") {
                  if transfer_open then {
                    emit_directory(Transfer_member_role(mid, transfer_role, trim(transfer_reason)))
                    set_draft_role(transfer_role)
                    set_transfer_open(False)
                    on_close()
                  } else ()
                }),
              ]),
          ],
          footer = [
            ui_button("Close", click = on_click("drawer-cancel") { if open then on_close() else () }),
            ui_button("Save Changes", variant = "primary", click = on_click("drawer-save") {
              if open then {
                val next_name = if trim(eff_name) == "" then m.name else trim(eff_name)
                emit_directory(Update_member(mid, next_name, eff_role, eff_region, eff_quota, eff_enabled))
                on_close()
              } else ()
            }),
          ])
      }
    }

pub fun crud_template_page(item : model) : app_view vnode
  feature_root("template-crud", "page") {
    val (query, set_query) = use_local("query", "")
    val (role_filter, set_role_filter) = use_local("role-filter", "all")
    val (status_filter, set_status_filter) = use_local("status-filter", "all")
    val (page, set_page) = use_local("page", 1)
    val (create_open, set_create_open) = use_local("create-open", False)
    val (selected_id, set_selected_id) = use_local("selected-id", 0)
    val (last_inspected_id, set_last_inspected_id) = use_local("last-inspected-id", 0)
    val effective_id = if selected_id != 0 then selected_id else last_inspected_id

    val all_members = item.members
    val filtered = filter(all_members, fn(m) member_matches(m, query, role_filter, status_filter))
    val page_size = 4
    val total_filtered = length(filtered)
    val max_page = if total_filtered <= 0 then 1 else (total_filtered + page_size - 1) / page_size
    val safe_page = if page > max_page then max_page else if page < 1 then 1 else page
    val page_rows = slice_items(filtered, (safe_page - 1) * page_size, page_size)

    val active_count = length(filter(all_members, fn(m) m.enabled))
    val admin_count = length(filter(all_members, fn(m) m.role == "Admin"))
    val selected_member = if effective_id == 0 then Nothing else find(all_members, fn(m) directory_member/id(m) == effective_id)

    val table_section = if is-empty(page_rows) then
        ui_empty_state("No members match your filters", "Try clearing the search query or selecting All status.", action = ui_button("Reset Filters", size = "sm", click = on_click("reset-filters") {
          set_query("")
          set_role_filter("all")
          set_status_filter("all")
          set_page(1)
        }))
      else
        div([
          div([
            table_el([
              thead([
                tr([
                  th("Member"),
                  th("Role"),
                  th("Region"),
                  th("Quota"),
                  th("Access"),
                  th("Actions"),
                ]),
              ]),
              tbody(map(page_rows, fn(m) member_row_view(m, fn(mid) { set_last_inspected_id(mid); set_selected_id(mid) }))),
            ], class = "ui-table"),
          ], class = "table-scroll"),
          ui_pagination("crud-pages", safe_page, total_filtered, page_size, on_page = fn(pnum) set_page(pnum)),
        ], class = "stack")

    div([
      ui_breadcrumb(["Templates", "Enterprise Console", "Directory"]),
      div([
        div([
          h1("Enterprise Admin CRUD Console", class = "doc-title"),
          ui_tag("Nested Portals + Global CRUD", tone = "blue"),
        ], class = "doc-title-row"),
        p("Combines global directory state, local filters & pagination, Popconfirm row deletion, a Portal Edit Drawer, a nested Transfer Role Modal, and live Toast notifications.", class = "doc-subtitle"),
      ], class = "doc-header"),

      div([
        ui_stat("Total Members", length(all_members).show, hint = "global model"),
        ui_stat("Active Accounts", active_count.show, tone = "success", hint = "live switch toggle"),
        ui_stat("Admins", admin_count.show, tone = "warning", hint = "escalatable via nested modal"),
        ui_stat("Filtered Matches", total_filtered.show, tone = "primary", hint = "page " ++ safe_page.show ++ " / " ++ max_page.show),
      ], class = "stats-row"),

      ui_card(
        "Team Directory",
        subtitle = "Click Inspect on any row to open the Portal Drawer, then trigger the nested Transfer Modal inside it.",
        extra = ui_button("+ New Member", variant = "primary", size = "sm", click = on_click("open-create") { set_create_open(True) }),
        children = [
          div([
            input_text(query, class = "input crud-search-input", placeholder = "Search name, email, or region...", input = on_input("search") fn(v) { set_query(v); set_page(1) }),
            ui_select(
              "crud-role-filter",
              [Select_option("all", "All Roles")] ++ role_options(),
              role_filter,
              on_change = fn(v) { set_role_filter(v); set_page(1) }),
            ui_segmented(
              "crud-status-filter",
              [
                Select_option("all", "All"),
                Select_option("active", "Active"),
                Select_option("disabled", "Paused"),
              ],
              status_filter,
              on_change = fn(v) { set_status_filter(v); set_page(1) }),
          ], class = "crud-toolbar"),
          table_section,
        ]),

      create_member_modal(create_open, on_close = fn() set_create_open(False)),
      inspect_member_drawer(
        selected_member,
        open = selected_id != 0,
        on_close = fn() set_selected_id(0),
        on_exited = fn() set_last_inspected_id(0)),
    ], key = feature_key(), class = "doc-stack")
  }
