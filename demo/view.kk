module demo/view

import demo/corodemo
import demo/dialogs
import demo/model
import demo/tests/support
import demo/layout
import library/dialog
import explore/react

// The app owns one global overlay surface. Keep its feature cleanup at the
// integration boundary instead of exposing component-runtime operations from
// the dialog component module.
fun reconcile_dialog_feature(previous_item : maybe<model>, item : model) : <component_runtime,div> ()
  if not(dialog_is_open(item.dialog)) then
    reset_feature(group = "overlays", key = "dialog")
  else
    match previous_item
      Just(previous) ->
        if previous.dialog.kind.show_kind == item.dialog.kind.show_kind then ()
        else reset_feature(group = "overlays", key = "dialog")
      Nothing -> ()

pub fun render_app_with_runtime(previous_item : maybe<model>, item : model, results : list<test_result>) : <component_runtime,div> (vnode, list<scheduled_effect>, event_registry<app_event_effect>)
  reconcile_dialog_feature(previous_item, item)
  run_component(
    group = "app",
    key = "root",
    render = fn() {
      portal_host {
        val shell_node = render_layout(item, results)
        val _dialog_portal = dialog_overlay(item)
        val _coro_portal = coro_dialog_overlay(item)
        shell_node
      }
    })

pub fun render_app(item : model, results : list<test_result>) : <div> (vnode, list<scheduled_effect>, event_registry<app_event_effect>)
  val (rendered, _runtime_tree) = with_component_runtime(Nil, fn() render_app_with_runtime(Nothing, item, results))
  rendered
