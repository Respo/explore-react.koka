module demo/dialogs

import library/dialog
import demo/model
import explore/react

fun apply_dialog_update(owner : model, next_update : dialog_update) : <div> model
  owner(dialog = next_update.dialog, notice = next_update.notice)

fun open_dialog_demo(owner : model, kind : dialog_kind, title : string, message : string, prompt_value : string = "", notice : string) : <div> model
  apply_dialog_update(owner, open_dialog(owner.dialog, kind = kind, title = title, message = message, prompt_value = prompt_value, notice = notice))

fun apply_audited_update(owner : model, next_update : dialog_update) : <audit_log,div> model
  match next_update.audit_message
    Just(message) -> {
      audit(message)
      apply_dialog_update(owner, next_update)
    }
    Nothing -> apply_dialog_update(owner, next_update)

fun prompt_submit(owner : model) : <audit_log,div> model
  apply_audited_update(owner, submit_dialog_prompt(owner.dialog, "Prompt dialog submitted through the overlay demo."))

fun dialog_primary_action(owner : model) : <audit_log,div> model
  val current = owner.dialog
  match current.kind
    Dialog_alert -> apply_audited_update(owner, resolve_dialog_primary(current, result_note = "Alert acknowledged.", notice = "Alert overlay acknowledged.", log_line = "[ack] alert overlay", audit_message = "Alert acknowledged."))
    Dialog_dialog -> apply_audited_update(owner, resolve_dialog_primary(current, result_note = "Dialog action completed.", notice = "Dialog overlay primary action completed.", log_line = "[accept] dialog overlay", audit_message = "Dialog action completed."))
    Dialog_drawer -> apply_audited_update(owner, resolve_dialog_primary(current, result_note = "Drawer action completed.", notice = "Drawer overlay primary action completed.", log_line = "[accept] drawer overlay", audit_message = "Drawer action completed."))
    _ -> owner

pub fun handle_dialog_click(payload : string, owner : model) : <audit_log,div> maybe<model>
  if payload == dialog_open_payload("alert") then
    Just(open_dialog_demo(owner, kind = Dialog_alert, title = "Alert demo", message = "A controlled alert surface rendered inside the app tree, powered by owner-free Koka event effects.", notice = "Opened alert overlay demo."))
  else if payload == dialog_open_payload("prompt") then
    Just(open_dialog_demo(owner, kind = Dialog_prompt, title = "Prompt demo", message = "Type 3-8 characters. This mimics a controlled prompt instead of delegating to a native browser API.", prompt_value = "respo", notice = "Opened prompt overlay demo."))
  else if payload == dialog_open_payload("dialog") then
    Just(open_dialog_demo(owner, kind = Dialog_dialog, title = "Dialog demo", message = "This is a centered modal dialog body rendered via the app-owned overlay feature root.", notice = "Opened dialog overlay demo."))
  else if payload == dialog_open_payload("drawer") then
    Just(open_dialog_demo(owner, kind = Dialog_drawer, title = "Drawer demo", message = "This side sheet keeps the background visible while secondary actions happen in a dedicated panel.", notice = "Opened drawer overlay demo."))
  else Nothing

pub fun dialog_demo_case(owner : model) : app_view vnode
  val current = owner.dialog
  div([
    div([
      button("Try Alert", class = "button", click = on_click("open-alert") {
        update_model(fn(m) open_dialog_demo(m, kind = Dialog_alert, title = "Alert demo", message = "A controlled alert surface rendered inside the app tree, powered by owner-free Koka event effects.", notice = "Opened alert overlay demo."))
      }),
      button("Try Prompt", class = "button", click = on_click("open-prompt") {
        update_model(fn(m) open_dialog_demo(m, kind = Dialog_prompt, title = "Prompt demo", message = "Type 3-8 characters. This mimics a controlled prompt instead of delegating to a native browser API.", prompt_value = "respo", notice = "Opened prompt overlay demo."))
      }),
      button("Try Dialog", class = "button button-primary", click = on_click("open-dialog") {
        update_model(fn(m) open_dialog_demo(m, kind = Dialog_dialog, title = "Dialog demo", message = "This is a centered modal dialog body rendered via the app-owned overlay feature root.", notice = "Opened dialog overlay demo."))
      }),
      button("Try Drawer", class = "button button-danger", click = on_click("open-drawer") {
        update_model(fn(m) open_dialog_demo(m, kind = Dialog_drawer, title = "Drawer demo", message = "This side sheet keeps the background visible while secondary actions happen in a dedicated panel.", notice = "Opened drawer overlay demo."))
      }),
    ], class = "button-row"),
    div([
      div([
        strong("Overlay state"),
        p("kind: " ++ (if dialog_is_open(current) then current.kind.show_kind else "<none>"), class = "mono"),
        p("result: " ++ current.result_note, class = "mono"),
      ], class = "mini-panel stack"),
      div([
        strong("Dialog activity"),
        if is-empty(current.activity_log) then p("No overlay interactions yet.", class = "empty") else ul(map-indexed(current.activity_log, fn(index, line) li_text(line, key = "dialog-log-" ++ index.show, class = "activity-item")), class = "activity-list dialog-log-list"),
      ], class = "mini-panel stack"),
    ], class = "preview-grid"),
  ], class = "stack")

fun prompt_body(current : dialog_demo, prompt_input_listener : listener, submit_enter_listener : listener) : <div> list<vnode>
  [
    input_text(current.prompt_value, key = "dialog-prompt-input", class = "input", data_effect = dialog_prompt_focus_marker(), input = prompt_input_listener, enter = submit_enter_listener, placeholder = "3-8 chars"),
    if current.prompt_error == "" then p("Validation runs on submit through the dialog state machine.", class = "case-detail") else p(current.prompt_error, class = "dialog-error"),
  ]

fun dialog_custom_body(current : dialog_demo) : <div> list<vnode>
  [
    div([
      div([
        strong("Intentional layout"),
        p("Overlay controls update domain state via app_store effect — no manual owner forwarding closures.", class = "mono"),
      ], class = "mini-panel stack"),
      div([
        strong("Last result"),
        p(current.result_note, class = "mono"),
      ], class = "mini-panel stack"),
    ], class = "preview-grid"),
  ]

fun parse_dialog_kind(name : string) : dialog_kind
  if name == "alert" then Dialog_alert
  else if name == "prompt" then Dialog_prompt
  else if name == "dialog" then Dialog_dialog
  else if name == "drawer" then Dialog_drawer
  else Dialog_none

fun overlay_spec(current : dialog_demo, prompt_input_listener : listener, submit_enter_listener : listener) : <div> dialog_overlay_spec
  match current.kind
    Dialog_prompt -> Dialog_overlay_spec("dialog-overlay-shell dialog-overlay-center ui-modal-shell", "prompt-overlay", "dialog-overlay-card ui-modal-card", prompt_body(current, prompt_input_listener, submit_enter_listener), Footer_submit("Submit"))
    Dialog_alert -> Dialog_overlay_spec("dialog-overlay-shell dialog-overlay-center ui-modal-shell", "alert-overlay", "dialog-overlay-card ui-modal-card", [p("This alert is state-driven and lives inside the same VDOM tree as the rest of the app.", class = "case-detail")], Footer_primary_only("I read it"))
    Dialog_dialog -> Dialog_overlay_spec("dialog-overlay-shell dialog-overlay-center ui-modal-shell", "dialog-overlay", "dialog-overlay-card ui-modal-card", dialog_custom_body(current), Footer_primary_with_cancel("Run dialog action"))
    _ -> Dialog_overlay_spec("dialog-overlay-shell dialog-overlay-drawer ui-drawer-shell", "drawer-overlay", "dialog-overlay-card drawer-overlay-card ui-drawer-card", dialog_custom_body(current), Footer_primary_with_cancel("Commit drawer"))

pub fun dialog_overlay(owner : model) : app_view vnode
  component("app-dialog-presence", "shell") {
    val current = owner.dialog
    val is_open = dialog_is_open(current)
    val (snap_kind, set_snap_kind) = use_local("snap-kind", "")
    val (snap_title, set_snap_title) = use_local("snap-title", "")
    val (snap_msg, set_snap_msg) = use_local("snap-msg", "")
    val (snap_prompt, set_snap_prompt) = use_local("snap-prompt", "")
    val (snap_error, set_snap_error) = use_local("snap-error", "")
    val (snap_result, set_snap_result) = use_local("snap-result", "")
    if is_open then {
      val kind_name = current.kind.show_kind
      if snap_kind != kind_name then set_snap_kind(kind_name) else ()
      if snap_title != current.title then set_snap_title(current.title) else ()
      if snap_msg != current.message then set_snap_msg(current.message) else ()
      if snap_prompt != current.prompt_value then set_snap_prompt(current.prompt_value) else ()
      if snap_error != current.prompt_error then set_snap_error(current.prompt_error) else ()
      if snap_result != current.result_note then set_snap_result(current.result_note) else ()
    } else ()
    val display_kind = if is_open then current.kind else parse_dialog_kind(snap_kind)
    val duration_ms = match display_kind { Dialog_drawer -> 260; _ -> 220 }
    val presence = use_presence(is_open, duration_ms = duration_ms)
    if not(presence.mounted) then empty()
    else {
      val display = if is_open then current else Dialog_demo(display_kind, snap_title, snap_msg, snap_prompt, snap_error, snap_result, Nil)
      val shell_node = feature_root("overlays", "dialog") {
        val close_overlay = on_click("close-overlay") {
          val cur = read_model()
          if dialog_is_open(cur.dialog) then
            write_model(apply_dialog_update(cur, close_dialog(cur.dialog, result_note = "Overlay dismissed.", notice = "Closed the overlay demo.", log_line = "[close] overlay dismissed")))
          else ()
        }
        val primary_action = on_click("primary-action") {
          val cur = read_model()
          if dialog_is_open(cur.dialog) then write_model(dialog_primary_action(cur)) else ()
        }
        val submit_action = on_click("submit-action") {
          val cur = read_model()
          if dialog_is_open(cur.dialog) then write_model(prompt_submit(cur)) else ()
        }
        val submit_enter = on_enter("submit-action") {
          val cur = read_model()
          if dialog_is_open(cur.dialog) then write_model(prompt_submit(cur)) else ()
        }
        val prompt_input = on_input("prompt-input") fn(value) {
          val cur = read_model()
          if dialog_is_open(cur.dialog) then write_model(cur(dialog = update_dialog_prompt(cur.dialog, value))) else ()
        }
        if is_open then
          state_effect("focus-dialog", [display.kind.show_kind, display.prompt_error, display.title]) {
            fx_focus(dialog_focus_marker(display))
          }
        else ()
        dialog/render_dialog_overlay(
          display,
          spec = overlay_spec(display, prompt_input, submit_enter),
          controls = Dialog_overlay_controls(close_overlay, primary_action, submit_action),
          anim_class = presence_class(presence.phase),
          shell_flag = if presence_is_exiting(presence.phase) then "exiting" else "true")
      }
      val layer = match display_kind
        Dialog_drawer -> Portal_drawer
        _ -> Portal_modal
      create_portal("app-dialog", layer, shell_node)
    }
  }
