module demo/model

import library/bridge
import library/dialog
import library/route
import library/search
import explore/react

pub type incident_severity
  Severity_p1
  Severity_p2
  Severity_p3

pub fun show_severity(s : incident_severity) : string
  match s
    Severity_p1 -> "p1"
    Severity_p2 -> "p2"
    Severity_p3 -> "p3"

pub type incident_status
  Status_firing
  Status_investigating
  Status_acked

pub fun show_status(s : incident_status) : string
  match s
    Status_firing -> "firing"
    Status_investigating -> "investigating"
    Status_acked -> "acked"

// Orthogonal, fine-grained algebraic host effects. Workflows and tests only
// declare or handle the exact subset they depend on.
pub effect audit_log
  fun audit(message : string) : ()

pub effect confirm_prompt
  fun confirm_action(message : string) : bool

pub effect clock
  fun now_label() : string

pub effect timer
  fun wait_ms(delay : int) : ()

pub effect val current_operator : string

pub effect lab_api
  fun fetch_lab_snapshot() : lab_snapshot
  fun post_lab_reply(incident_id : int, message : string) : string

pub alias browser_host = <audit_log,confirm_prompt,clock,timer,current_operator,lab_api>

pub effect val current_filter : string

pub alias filter_context_effect = <current_filter>
pub alias bridge_request_effect = <request_bridge_resource>
pub alias bridge_demo_effect = <audit_log,request_bridge_resource>
pub alias snapshot_host_effect = <audit_log,clock,lab_api>
pub alias sync_host_effect = <audit_log,clock,timer,lab_api>
pub alias reply_host_effect = <audit_log,clock,timer,current_operator,lab_api>
pub alias lab_action_effect = <audit_log,clock,timer,current_operator,lab_api,request_bridge_resource>

pub struct task
  id : int
  title : string
  done : bool

pub struct incident
  id : int
  title : string
  severity : incident_severity
  status : incident_status
  summary : string
  server_note : string
  updated_by : string

pub struct lab_snapshot
  incidents : list<incident>
  summary : string

pub struct workflow_lab
  incidents : list<incident>
  activity_log : list<string>
  sync_status : string
  last_sync_label : string
  bridge_demo : suspense_bridge_demo
  search_demo : search_demo

pub struct directory_member
  id : int
  name : string
  email : string
  role : string
  region : string
  quota : int
  enabled : bool

pub struct toast_notice
  id : int
  title : string
  message : string
  tone : string
  closing : bool

pub type coro_dialog_view
  Coro_dialog_none
  Coro_dialog_confirm(request : confirm_request)
  Coro_dialog_prompt(request : prompt_request)

pub struct coro_async_state
  status : string
  active_key : string
  shell_result : string
  detail_result : string
  log : list<string>

pub struct model
  tasks : list<task>
  draft : string
  next_id : int
  filter_name : string
  notice : string
  route_name : string
  lab : workflow_lab
  dialog : dialog_demo
  theme_name : string
  density_name : string
  recent_actions : list<string>
  members : list<directory_member>
  next_member_id : int
  toasts : list<toast_notice>
  next_toast_id : int
  coro_dialog : coro_dialog_view
  coro_async : coro_async_state
  resource_cache : list<resource_entry>
  resource_cache_gen : int

// Owner-free domain state effect: event handlers read and update the app model
// through an algebraic effect instead of threading `owner -> owner` closures.
pub effect app_store
  fun read_model() : model
  fun write_model(next : model) : ()

pub fun update_model<e::E>(f : (model) -> <app_store,div|e> model) : <app_store,div|e> ()
  write_model(f(read_model()))

pub fun run_model_transaction<a,e::E>(action : () -> <transaction,app_store,div|e> a) : <app_store,div|e> tx_result<a>
  with_transaction(
    snapshot = fn() read_model(),
    restore = fn(prev) write_model(prev),
    action = action)

pub alias coro_effect = <app_store,browser_host,div>

// Host-managed resumable `ctl` workflow launchers. Ordinary components invoke
// these inside `on_click` without ever touching host refs or continuation state.
pub effect coroutine_host
  fun launch_dialog_flow(flow : () -> <user_dialog|coro_effect> ()) : ()
  fun respond_dialog_confirm(accepted : bool) : ()
  fun respond_dialog_prompt(answer : maybe<string>) : ()
  fun dismiss_dialog_flow() : ()
  fun launch_async_task(channel : string, flow : () -> <async_task|coro_effect> ()) : ()

pub alias app_event_effect = <app_store,browser_host,request_bridge_resource,coroutine_host>
pub alias browser_event_effect = <action_observation,app_store,browser_host,request_bridge_resource,coroutine_host,local_state_read,local_state_write>

// Application views simply bind `react<e>` to `app_event_effect`. Any generic
// component typed `: react<e> vnode` composes directly inside `app_view`.
pub alias app_view = react<app_event_effect>

fun task_visible(item : task) : filter_context_effect bool
  if current_filter == "active" then not(item.done)
  else if current_filter == "done" then item.done
  else True

pub fun visible_tasks(tasks : list<task>) : <filter_context_effect,div> list<task>
  filter(tasks, task_visible)

pub fun tasks_for(filter_name : string, tasks : list<task>) : <div> list<task>
  with val current_filter = filter_name
  visible_tasks(tasks)

pub val route_action_codec : action_codec<route_action> = Action_codec(
  schema = "app/route-action",
  version = 1,
  decode = fn(version, payload) if version == 1 then decode_route_action(payload) else Nothing,
  encode = route_action_payload)

pub fun dispatch_route_action(action : route_action, item : model) : <action_observation,div> model
  val route_name = normalize_route(route_action_target(action))
  emit_action(source = "domain", target = "app/route", codec = route_action_codec, action = action)
  item(route_name = route_name)

pub fun emit_route(route_name : string) : <action_observation,app_store,div> ()
  write_model(dispatch_route_action(Navigate(route_name), read_model()))

pub fun handle_route_click(payload : string, item : model) : <action_observation,div> maybe<model>
  decode_route_action(payload).map(fn(action) dispatch_route_action(action, item))

pub fun set_theme_name(name : string) : <app_store,div> ()
  val normalized = if name == "slate" then "slate" else "light"
  update_model(fn(m) m(theme_name = normalized, notice = "Switched global theme context to `" ++ normalized ++ "`."))

pub fun set_density_name(name : string) : <app_store,div> ()
  val normalized = if name == "compact" then "compact" else "comfortable"
  update_model(fn(m) m(density_name = normalized, notice = "Switched global density context to `" ++ normalized ++ "`."))

fun take_toasts(items : list<toast_notice>, limit : int) : list<toast_notice>
  if limit <= 0 then Nil
  else match items
    Nil -> Nil
    Cons(head, rest) -> Cons(head, take_toasts(rest, limit - 1))

pub fun push_toast(title : string, message : string, tone : string = "info") : <app_store,div> ()
  update_model(fn(m) {
    val item = Toast_notice(m.next_toast_id, title, message, tone, False)
    m(
      toasts = take_toasts(Cons(item, m.toasts), 4),
      next_toast_id = m.next_toast_id + 1)
  })

pub fun dismiss_toast(target_id : int) : <app_store,div> ()
  update_model(fn(m) {
    val next_toasts = map(m.toasts, fn(item) {
      if toast_notice/id(item) == target_id then item(closing = True) else item
    })
    m(toasts = next_toasts)
  })

pub fun remove_toast(target_id : int) : <app_store,div> ()
  update_model(fn(m) m(toasts = filter(m.toasts, fn(item) toast_notice/id(item) != target_id)))

pub type directory_action
  Add_member(name : string, email : string, role : string, region : string, quota : int)
  Update_member(target_id : int, name : string, role : string, region : string, quota : int, enabled : bool)
  Toggle_member_enabled(target_id : int)
  Transfer_member_role(target_id : int, new_role : string, reason : string)
  Delete_member(target_id : int)
  Record_deployment(service_name : string, strategy : string, replicas : int, region : string)

fun encode_directory_action(action : directory_action) : string
  match action
    Add_member(name, _email, role, region, quota) -> "add|" ++ encode_action_field(name) ++ "|" ++ role ++ "|" ++ region ++ "|" ++ quota.show
    Update_member(tid, name, role, region, quota, enabled) -> "upd|" ++ tid.show ++ "|" ++ encode_action_field(name) ++ "|" ++ role ++ "|" ++ region ++ "|" ++ quota.show ++ "|" ++ enabled.show
    Toggle_member_enabled(tid) -> "tog|" ++ tid.show
    Transfer_member_role(tid, new_role, reason) -> "trf|" ++ tid.show ++ "|" ++ new_role ++ "|" ++ encode_action_field(reason)
    Delete_member(tid) -> "del|" ++ tid.show
    Record_deployment(svc, strategy, replicas, region) -> "dep|" ++ encode_action_field(svc) ++ "|" ++ strategy ++ "|" ++ replicas.show ++ "|" ++ region

pub val directory_action_codec : action_codec<directory_action> = Action_codec(
  schema = "app/directory-action",
  version = 1,
  decode = fn(_version, _payload) Nothing,
  encode = encode_directory_action)

pub fun emit_directory(action : directory_action) : <action_observation,app_store,div> ()
  emit_action(source = "domain", target = "templates/directory", codec = directory_action_codec, action = action)
  match action
    Add_member(name, email, role, region, quota) -> {
      update_model(fn(m) {
        val next_item = Directory_member(m.next_member_id, name, email, role, region, quota, True)
        m(
          members = Cons(next_item, m.members),
          next_member_id = m.next_member_id + 1,
          notice = "Added member " ++ name ++ ".")
      })
      push_toast("Member Created", name ++ " added as " ++ role ++ " in " ++ region ++ ".", tone = "success")
    }
    Update_member(tid, name, role, region, quota, enabled) -> {
      update_model(fn(m) {
        val next_members = map(m.members, fn(item) {
          if directory_member/id(item) == tid then item(name = name, role = role, region = region, quota = quota, enabled = enabled)
          else item
        })
        m(members = next_members, notice = "Updated member " ++ name ++ ".")
      })
      push_toast("Changes Saved", name ++ " updated (" ++ role ++ ", " ++ quota.show ++ "% quota).", tone = "success")
    }
    Toggle_member_enabled(tid) -> {
      val current = read_model()
      val label = match find(current.members, fn(item) directory_member/id(item) == tid)
        Just(found) -> found.name ++ (if found.enabled then " disabled." else " enabled.")
        Nothing -> "Member updated."
      update_model(fn(m) {
        val next_members = map(m.members, fn(item) {
          if directory_member/id(item) == tid then item(enabled = not(item.enabled))
          else item
        })
        m(members = next_members)
      })
      push_toast("Access Updated", label, tone = "info")
    }
    Transfer_member_role(tid, new_role, reason) -> {
      update_model(fn(m) {
        val next_members = map(m.members, fn(item) {
          if directory_member/id(item) == tid then item(role = new_role)
          else item
        })
        m(members = next_members, notice = "Transferred member #" ++ tid.show ++ " to " ++ new_role ++ ".")
      })
      push_toast("Role Transferred", "Member #" ++ tid.show ++ " moved to " ++ new_role ++ (if reason == "" then "." else " — " ++ reason), tone = "warning")
    }
    Delete_member(tid) -> {
      update_model(fn(m) m(members = filter(m.members, fn(item) directory_member/id(item) != tid), notice = "Deleted member #" ++ tid.show ++ "."))
      push_toast("Member Deleted", "Removed member #" ++ tid.show ++ " from directory.", tone = "error")
    }
    Record_deployment(service_name, strategy, replicas, region) -> {
      val log_line = "[deploy] " ++ service_name ++ " -> " ++ region ++ " (" ++ strategy ++ ", " ++ replicas.show ++ " replicas)"
      update_model(fn(m) {
        val lab = m.lab
        m(
          lab = lab(activity_log = lab.activity_log ++ [log_line], last_sync_label = "deployed", sync_status = "deployed"),
          notice = "Release launched for " ++ service_name ++ ".")
      })
      push_toast("Release Launched", service_name ++ " rolling out to " ++ region ++ " (" ++ strategy ++ ").", tone = "success")
    }

pub fun reduce_click(payload : string, item : model) : <action_observation,div> model
  match handle_route_click(payload, item)
    Just(next_item) -> next_item
    Nothing -> item(notice = "Unknown action: " ++ payload)

pub fun reduce_input(channel : string, value : string, item : model) : <div> model
  item(notice = "Unhandled input channel: " ++ channel ++ " = " ++ value)
