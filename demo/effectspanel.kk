module demo/effectspanel

import demo/corodemo
import demo/dialogs
import demo/model
import demo/tests/support
import ui/components
import explore/react

fun tiny_task_list(key : string, tasks : list<task>) : <div> vnode
  if is-empty(tasks) then p("None", class = "empty")
  else ul(map(tasks, fn(item) li_text(item.title, key = "tiny-" ++ task/id(item).show)), key = key, class = "tiny-list")

fun effect_case(title : string, detail : string, body : vnode) : vnode
  ui_card(title, subtitle = detail, children = [body], key = title, class = "case-item")

fun case_detail(result_name : string, empty_key : string, detail_key : string, empty_text : string, results : list<test_result>) : <div> vnode
  match find(results, fn(item) test_result/name(item) == result_name)
    Nothing -> p(empty_text, key = empty_key, class = "empty")
    Just(item) -> p(test_result/detail(item), key = detail_key, class = "mono")

fun lifecycle_cases(results : list<test_result>) : <div> list<vnode>
  [
    effect_case(
      "Resource setup & cleanup (state_resource)",
      "Managed resources run cleanup before setup on dependency changes and use the dom_fx algebraic effect instead of raw io.",
      p("Switch routes or trigger HMR in dev mode to observe [demo effect] cleanup and [demo effect] setup.", class = "mono")),
    effect_case(
      "Workflow effects (fine-grained)",
      "Workflows compose orthogonal audit_log, timer, clock, current_operator, and lab_api effects.",
      case_detail("Workflow sync captures waits", "workflow-empty", "workflow-detail", "Workflow case unavailable.", results)),
    effect_case(
      "Local state tree",
      "Keyed component state persists across route switches and HMR snapshots without polluting the domain model.",
      case_detail("State tree semantic local state", "local-state-empty", "local-state-detail", "Local state case unavailable.", results)),
    effect_case(
      "Deterministic timer",
      "timer/wait_ms is intercepted in-process by tests so async sequences stay instant and deterministic.",
      case_detail("Timer simulation", "timer-empty", "timer-detail", "Timer case unavailable.", results)),
  ]

pub fun ambient_filter_case(item : model) : <div> vnode
  val active = tasks_for("active", item.tasks)
  val done = tasks_for("done", item.tasks)
  div([
    div([
      strong("Active (with val current_filter = \"active\")"),
      tiny_task_list("active-list", active),
    ], class = "mini-panel"),
    div([
      strong("Done (with val current_filter = \"done\")"),
      tiny_task_list("done-list", done),
    ], class = "mini-panel"),
  ], class = "preview-grid")

pub fun effects_panel(item : model, results : list<test_result>, key : string = "panel") : app_view vnode
  feature_root("effects", key) {
    state_resource(
      name = "route-session",
      deps = [item.route_name],
      cleanup = fn() fx_log("[demo effect] cleanup " ++ item.route_name),
      action = fn() fx_log("[demo effect] setup " ++ item.route_name))
    val cases = if item.route_name == "components-overlays" || item.route_name == "effects-dialogs" then
        [effect_case(
          "Controlled Overlays",
          "Alert, Prompt, Dialog, and Drawer rendered inside the VDOM tree with app_store effect handlers.",
          component("dialogs", "demo") { dialog_demo_case(item) })]
      else
        coro_workflow_demo_cards(item) ++ lifecycle_cases(results)
    div(cases, key = feature_key(), class = "case-grid")
  }
