module demo/todo/view

import demo/model
import demo/todo/events
import demo/todo/state
import demo/todo/viewmodel
import ui/components
import explore/react

fun task_item_view(item : task) : app_view vnode
  val tid = task/id(item)
  val draft_marker = feature_marker("task-draft-" ++ tid.show)
  val (Task_editor_state(editing, draft), dispatch_editor) = use_store(task_editor_store, initial = Task_editor_state(False, item.title))
  val save_current = fn() {
    emit_task(item, Save_task(draft))
    if draft != "" then dispatch_editor(Finish_edit) else ()
  }
  state_effect("focus-editor", [tid.show, if editing then "editing" else "idle"]) {
    if editing then {
      fx_focus(draft_marker)
      fx_flash(draft_marker, "effect-pulse")
    } else ()
  }
  val detail = if editing then
      div([
        input_text(
          draft,
          key = draft_marker,
          class = "input",
          data_effect = draft_marker,
          input = on_input("draft-input") fn(value) dispatch_editor(Change_draft(value)),
          enter = on_enter("save-edit") { save_current() },
          placeholder = "Edit title locally before saving..."),
      ], class = "task-main")
    else
      div([
        strong(item.title, class = if item.done then "task-title task-title-done" else "task-title"),
        ui_tag(if item.done then "done" else "open", tone = if item.done then "green" else "blue"),
      ], class = "task-main")
  val actions = if editing then
      [
        ui_button("Save", variant = "primary", size = "sm", click = on_click("save-edit") { save_current() }),
        ui_button("Cancel", size = "sm", click = on_click("cancel-edit") {
          emit_task(item, Cancel_task)
          dispatch_editor(Cancel_edit(item.title))
        }),
      ]
    else
      [
        ui_button("Edit", size = "sm", click = on_click("start-edit") {
          emit_task(item, Edit_task)
          dispatch_editor(Begin_edit(item.title))
        }),
        ui_button(if item.done then "Undo" else "Done", size = "sm", click = on_click("toggle-task") {
          emit_task(item, Toggle_task)
        }),
        ui_button("Remove", variant = "danger", size = "sm", click = on_click("remove-task") {
          emit_task(item, Remove_task)
        }),
      ]
  li([
    detail,
    div(actions, class = "task-actions"),
  ], key = tid.show, class = "task-item")

fun filter_button(label : string, value : string, active : bool) : app_view vnode
  ui_button(
    label,
    variant = if active then "primary" else "default",
    size = "sm",
    click = on_click("set-filter-" ++ value) { emit_todo(Set_filter(value)) })

pub fun todo_panel(panel_state : todo_panel_state, key : string = "panel") : app_view vnode
  feature_root("todo", key) {
    val node_key = feature_key()
    val draft_marker = feature_marker("draft")
    val note_marker = node_key ++ "-note"
    val visible = visible_panel_tasks(panel_state)
    val total = total_task_count(panel_state)
    val done_count = done_task_count(panel_state)
    val should_focus_draft = has_recent_add_notice(panel_state)
    state_effect("focus-draft", [panel_state.notice, panel_state.draft, total.show]) {
      if should_focus_draft then fx_focus(draft_marker) else ()
    }
    state_effect("pulse-notice", [panel_state.notice, total.show]) {
      if should_focus_draft then fx_flash(note_marker, "effect-pulse") else ()
    }
    val composer_row = div([
      input_text(
        panel_state.draft,
        class = "input",
        data_effect = draft_marker,
        input = on_input("draft-input") fn(value) update_model(fn(m) m(draft = value)),
        enter = on_enter("add-task") { emit_todo(Add_task) },
        placeholder = "Add a task or effect experiment..."),
      ui_button("Add", variant = "primary", click = on_click("add-task") { emit_todo(Add_task) }),
      ui_button("Clear done", click = on_click("clear-completed") { emit_todo(Clear_completed) }),
    ], class = "composer-row")
    val filter_row = div([
      filter_button("All", value = "all", active = panel_state.filter_name == "all"),
      filter_button("Active", value = "active", active = panel_state.filter_name == "active"),
      filter_button("Done", value = "done", active = panel_state.filter_name == "done"),
    ], class = "button-row")
    val list_node = if is-empty(visible) then
        ui_empty_state("No tasks in this view", "Add a task above or switch the filter tab.")
      else
        ul(components(visible, group = "tasks", key = fn(item) task/id(item).show, render = task_item_view), key = "visible-tasks", class = "task-list")
    ui_card(
      "Task Workspace",
      subtitle = "Typed replay-recovered task editors, confirm_prompt algebraic effect, and dom_fx focus/pulse hooks.",
      extra = ui_tag("filter: " ++ panel_state.filter_name, tone = "blue"),
      key = node_key,
      class = "todo-panel",
      children = [
        p(panel_state.notice, key = note_marker, class = "workspace-notice", data_effect = note_marker),
        div([
          ui_stat("Total Tasks", total.show, hint = "domain model"),
          ui_stat("Completed", done_count.show, tone = "success", hint = "filtered view ready"),
          ui_stat("Open", (total - done_count).show, tone = "primary", hint = "active items"),
        ], class = "stats-row"),
        composer_row,
        filter_row,
        list_node,
      ])
  }
