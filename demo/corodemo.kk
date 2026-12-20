module demo/corodemo

import demo/model
import ui/components
import ui/display
import ui/form
import ui/overlay
import ui/theme
import explore/react

// Showcases Koka's resumable `ctl` + `resume` workflows:
// 1. `user_dialog`: multi-step confirm -> prompt flow written in straight-line code
//    with zero manual modal state machine.
// 2. `async_task`: two-stage async fetch pipeline with `switch_latest` cancellation
//    that deterministically unwinds `with finally` cleanup blocks.

pub fun coro_dialog_view_of<a,e::E>(step : dialog_step<a,e>) : coro_dialog_view
  match step
    Dialog_done(_) -> Coro_dialog_none
    Dialog_await_confirm(req, _) -> Coro_dialog_confirm(req)
    Dialog_await_prompt(req, _) -> Coro_dialog_prompt(req)

fun append_coro_log(current : coro_async_state, line : string) : list<string>
  take(Cons(line, current.log), 8)

fun update_coro_async(owner : model, next_state : coro_async_state) : model
  owner(coro_async = next_state)

// Straight-line multi-step release approval coroutine:
// suspends at `ask_confirm`, resumes into `ask_prompt`, then commits to `app_store`.
pub fun release_approval_coroutine(service_name : string) : <user_dialog,app_store,browser_host,div> ()
  val confirmed = ask_confirm(Confirm_request(
    title = "Step 1 · Confirm Coroutine Release",
    message = "Approve deploying `" ++ service_name ++ "` to production? This modal is driven by a suspended Koka `ctl` continuation.",
    confirm_label = "Continue to Ticket →",
    cancel_label = "Abort"))
  if not(confirmed) then {
    audit("[coro-dialog] aborted at step 1 for " ++ service_name)
    push_toast("Coroutine Aborted", "Cancelled at Step 1 before requesting ticket.", tone = "warning")
  } else {
    match ask_prompt(Prompt_request(
      title = "Step 2 · Change Ticket",
      message = "Enter a change ticket ID to resume the continuation and finalize `" ++ service_name ++ "`.",
      default_value = "CHG-402",
      placeholder = "e.g. CHG-402",
      confirm_label = "Resume & Deploy",
      cancel_label = "Cancel"))
      Nothing -> {
        audit("[coro-dialog] cancelled at step 2 for " ++ service_name)
        push_toast("Ticket Cancelled", "Step 2 dismissed; continuation exited cleanly.", tone = "info")
      }
      Just(ticket) -> {
        val clean = trim(ticket)
        val final_ticket = if clean == "" then "CHG-AUTO" else clean
        audit("[coro-dialog] deployed " ++ service_name ++ " with " ++ final_ticket)
        update_model(fn(m) {
          val cur_lab = m.lab
          val next_lab = cur_lab(activity_log = Cons("[coro] Deployed " ++ service_name ++ " (" ++ final_ticket ++ ")", cur_lab.activity_log))
          m(lab = next_lab, notice = "Coroutine deployed " ++ service_name ++ " with " ++ final_ticket ++ ".")
        })
        push_toast(
          "Coroutine Deployed",
          service_name ++ " authorized with " ++ final_ticket ++ " via two-step `ctl` resume.",
          tone = "success")
      }
  }

// Two-stage structured async pipeline with deterministic `on_async_cancel` cleanup.
// Launching a new key on the same channel cancels the in-flight continuation
// before starting the replacement task — no manual `request_id` checks needed.
pub fun bridge_async_coroutine(case_key : string, shell_ms : int, detail_ms : int) : <async_task,app_store,browser_host,div> ()
  with on_async_cancel(fn(reason) {
    audit("[coro-async] cancelled " ++ case_key ++ " (" ++ reason ++ ")")
    update_model(fn(m) {
      val cur = m.coro_async
      update_coro_async(m, cur(log = append_coro_log(cur, "[cancel] `" ++ case_key ++ "` (" ++ reason ++ ")")))
    })
  })
  update_model(fn(m) {
    val cur = m.coro_async
    update_coro_async(m, Coro_async_state(
      status = "loading-shell",
      active_key = case_key,
      shell_result = "",
      detail_result = "",
      log = append_coro_log(cur, "[start] `" ++ case_key ++ "` awaiting shell (" ++ shell_ms.show ++ "ms)")))
  })
  val shell_payload = await_fetch("shell", case_key, shell_ms)
  update_model(fn(m) {
    val cur = m.coro_async
    update_coro_async(m, cur(
      status = "loading-detail",
      shell_result = shell_payload,
      log = append_coro_log(cur, "[shell] resolved `" ++ shell_payload ++ "`, awaiting detail (" ++ detail_ms.show ++ "ms)")))
  })
  val detail_payload = await_fetch("detail", case_key, detail_ms)
  audit("[coro-async] completed " ++ case_key)
  update_model(fn(m) {
    val cur = m.coro_async
    update_coro_async(m, cur(
      status = "ready",
      detail_result = detail_payload,
      log = append_coro_log(cur, "[done] `" ++ case_key ++ "` completed (" ++ detail_payload ++ ")")))
  })

pub fun coro_workflow_demo_cards(item : model) : app_view list<vnode>
  val async_state = item.coro_async
  val status_tone =
    if async_state.status == "ready" then "green"
    else if async_state.status == "idle" then "default"
    else "amber"
  [
    ui_card(
      "Coroutine Dialog Flow (ctl + resume)",
      subtitle = "Multi-step confirm → prompt written as straight-line Koka code. Clicking suspends the continuation into a Portal Modal and resumes directly on user response.",
      extra = ui_tag("one-shot ctl", tone = "blue"),
      key = "coro-dialog-card",
      class = "case-item",
      children = [
        div([
          ui_button("Run 2-Step Coroutine Approval", variant = "primary", click = on_click("launch-coro-dialog") {
            launch_dialog_flow { release_approval_coroutine("edge-auth-gateway") }
          }),
          ui_button("Run for Queue Worker", click = on_click("launch-coro-dialog-queue") {
            launch_dialog_flow { release_approval_coroutine("replay-queue-worker") }
          }),
        ], class = "button-row"),
        p("Last notice: " ++ item.notice, class = "mono"),
      ]),
    ui_card(
      "Structured Async Coroutine (switch_latest + finally)",
      subtitle = "Two-stage `await_fetch` pipeline with zero `request_id` boilerplate. Click another target mid-flight to cancel the suspended continuation and watch `with finally` fire.",
      extra = ui_tag(async_state.status, tone = status_tone),
      key = "coro-async-card",
      class = "case-item",
      children = [
        div([
          ui_button("Fetch edge-auth", variant = if async_state.active_key == "edge-auth" then "primary" else "default", click = on_click("coro-async-edge") {
            launch_async_task("bridge-coro") { bridge_async_coroutine("edge-auth", 450, 750) }
          }),
          ui_button("Fetch queue-drain", variant = if async_state.active_key == "queue-drain" then "primary" else "default", click = on_click("coro-async-queue") {
            launch_async_task("bridge-coro") { bridge_async_coroutine("queue-drain", 650, 500) }
          }),
          ui_button("Fetch image-burst", variant = if async_state.active_key == "image-burst" then "primary" else "default", click = on_click("coro-async-image") {
            launch_async_task("bridge-coro") { bridge_async_coroutine("image-burst", 350, 900) }
          }),
        ], class = "button-row"),
        ui_descriptions([
          Desc_item("Active Key", if async_state.active_key == "" then "<idle>" else async_state.active_key),
          Desc_item("Shell", if async_state.shell_result == "" then "-" else async_state.shell_result),
          Desc_item("Detail", if async_state.detail_result == "" then "-" else async_state.detail_result),
        ], columns = 3),
        if is-empty(async_state.log) then p("Click any fetch button, then rapidly switch to another to observe deterministic `finally` cancellation.", class = "case-detail")
        else ul(map-indexed(async_state.log, fn(idx, line) li_text(line, key = "coro-log-" ++ idx.show, class = "activity-item")), class = "activity-list"),
      ]),
    ui_card(
      "Transactional Update (transaction + ctl rollback)",
      subtitle = "Multi-step `app_store` mutations wrapped in `run_model_transaction`. If a later validation step calls `rollback(reason)`, all earlier writes revert atomically.",
      extra = ui_tag("ctl rollback", tone = "green"),
      key = "coro-tx-card",
      class = "case-item",
      children = [
        div([
          ui_button("Commit 2-Step Update", variant = "primary", click = on_click("tx-commit") {
            val res = run_model_transaction {
              update_model(fn(m) m(notice = "TX step 1 wrote notice"))
              guard_tx(True, "ok")
              update_model(fn(m) m(notice = "TX committed: both steps applied atomically."))
            }
            match res
              Tx_committed(_) -> push_toast("Transaction Committed", "Both model writes committed atomically.", tone = "success")
              Tx_rolled_back(reason) -> push_toast("Transaction Rolled Back", reason, tone = "error")
          }),
          ui_button("Trigger Rollback Mid-Way", variant = "danger", click = on_click("tx-rollback") {
            val res = run_model_transaction {
              update_model(fn(m) m(notice = "DIRTY_UNCOMMITTED_WRITE"))
              guard_tx(False, "Quota policy rejected step 2 — step 1 reverted atomically.")
            }
            match res
              Tx_committed(_) -> ()
              Tx_rolled_back(reason) -> push_toast("Transaction Rolled Back", reason, tone = "warning")
          }),
        ], class = "button-row"),
        p("Current model notice: " ++ item.notice, class = "mono"),
      ]),
    ui_card(
      "Suspense Resource Cache Loop (use_resource + async_task)",
      subtitle = "React 19 `use()`-style cache read: cache hits render synchronously, misses `ctl suspend` into a fallback and fetch via `async_task`.",
      extra = ui_tag(item.resource_cache.length.show ++ " cached", tone = if is-empty(item.resource_cache) then "amber" else "green"),
      key = "coro-resource-card",
      class = "case-item",
      children = [
        component("coro-resource-demo", "box") {
          val (selected_key, set_selected_key) = use_local("res-key", "edge-auth")
          val load_target = fn(target_key : string) {
            set_selected_key(target_key)
            val cur_model = read_model()
            val already_cached = any(cur_model.resource_cache, fn(e) e.kind == "metric" && e.key == target_key)
            if not(already_cached) then {
              val expected_gen = cur_model.resource_cache_gen
              launch_async_task("resource-cache-" ++ target_key) {
                val payload = await_fetch("metric", target_key, 420)
                update_model(fn(m) {
                  if m.resource_cache_gen == expected_gen then
                    m(resource_cache = put_resource_entry(m.resource_cache, "metric", target_key, payload ++ " (p99=18ms)"))
                  else m
                })
              }
            } else ()
          }
          val rendered_metric = with_resource_cache(item.resource_cache) {
            suspense_with(fn(req) ui_alert("Suspended: " ++ req.label, "Cache miss triggered `ctl suspend`; click a target to populate via `async_task`.", tone = "info")) {
              val value = use_resource("metric", selected_key, "metric:" ++ selected_key)
              ui_alert("Cache Hit: " ++ selected_key, value, tone = "success")
            }
          }
          div([
            div([
              ui_button("Load edge-auth", variant = if selected_key == "edge-auth" then "primary" else "default", click = on_click("res-edge") { load_target("edge-auth") }),
              ui_button("Load queue-drain", variant = if selected_key == "queue-drain" then "primary" else "default", click = on_click("res-queue") { load_target("queue-drain") }),
              ui_button("Clear Cache (Re-Suspend)", click = on_click("res-clear") {
                update_model(fn(m) m(resource_cache = Nil, resource_cache_gen = m.resource_cache_gen + 1))
              }),
            ], class = "button-row"),
            rendered_metric,
          ], class = "stack")
        },
      ]),
    ui_card(
      "Multi-Shot ctl Variant Matrix (collect_variants)",
      subtitle = "Single component expression forked across (Light | Slate) × (Comfortable | Compact) via multi-shot `ctl choose` — something React Hooks cannot fork in one render.",
      extra = ui_tag("multi-shot ctl", tone = "blue"),
      key = "coro-matrix-card",
      class = "case-item",
      children = [
        div(
          collect_variants {
            val th = choose([Theme_light, Theme_slate])
            val dn = choose([Density_comfortable, Density_compact])
            with_theme(th) {
              with_density(dn) {
                val label = theme_name(current_theme) ++ " · " ++ density_name(current_density)
                div([
                  strong(label),
                  p("Forked from one expression via `ctl choose`.", class = "case-detail"),
                ], key = "var-" ++ label, class = surface_classes("mini-panel stack"))
              }
            }
          },
          class = "preview-grid"),
      ]),
  ]

// Global Portal overlay that renders whichever `user_dialog` request is
// currently suspended in the host continuation ref.
pub fun coro_dialog_overlay(item : model) : app_view vnode
  feature_root("overlays", "coro-dialog") {
    val (draft, set_draft) = use_ref("prompt-draft", "")
    val (prompt_init, set_prompt_init) = use_ref("prompt-init", False)
    val (snap_kind, set_snap_kind) = use_ref("snap-kind", "")
    val (snap_title, set_snap_title) = use_ref("snap-title", "")
    val (snap_msg, set_snap_msg) = use_ref("snap-msg", "")
    val (snap_confirm, set_snap_confirm) = use_ref("snap-confirm", "Confirm")
    val (snap_cancel, set_snap_cancel) = use_ref("snap-cancel", "Cancel")
    val (snap_placeholder, set_snap_placeholder) = use_ref("snap-placeholder", "")

    val effective_draft = match item.coro_dialog
      Coro_dialog_prompt(req) -> {
        if not(prompt_init) then {
          set_prompt_init(True)
          set_draft(req.default_value)
          req.default_value
        } else draft
      }
      _ -> {
        if prompt_init then set_prompt_init(False) else ()
        draft
      }

    match item.coro_dialog
      Coro_dialog_confirm(req) -> {
        if snap_kind != "confirm" then set_snap_kind("confirm") else ()
        if snap_title != req.title then set_snap_title(req.title) else ()
        if snap_msg != req.message then set_snap_msg(req.message) else ()
        if snap_confirm != req.confirm_label then set_snap_confirm(req.confirm_label) else ()
        if snap_cancel != req.cancel_label then set_snap_cancel(req.cancel_label) else ()
      }
      Coro_dialog_prompt(req) -> {
        if snap_kind != "prompt" then set_snap_kind("prompt") else ()
        if snap_title != req.title then set_snap_title(req.title) else ()
        if snap_msg != req.message then set_snap_msg(req.message) else ()
        if snap_confirm != req.confirm_label then set_snap_confirm(req.confirm_label) else ()
        if snap_cancel != req.cancel_label then set_snap_cancel(req.cancel_label) else ()
        if snap_placeholder != req.placeholder then set_snap_placeholder(req.placeholder) else ()
      }
      Coro_dialog_none -> ()

    val is_open = match item.coro_dialog
      Coro_dialog_none -> False
      _ -> True

    val display_view = match item.coro_dialog
      Coro_dialog_none ->
        if snap_kind == "confirm" then
          Coro_dialog_confirm(Confirm_request(snap_title, snap_msg, snap_confirm, snap_cancel))
        else if snap_kind == "prompt" then
          Coro_dialog_prompt(Prompt_request(snap_title, snap_msg, effective_draft, snap_placeholder, snap_confirm, snap_cancel))
        else Coro_dialog_none
      active -> active

    val (title, subtitle, body_nodes, footer_nodes) = match display_view
      Coro_dialog_none -> ("", "", Nil, Nil)
      Coro_dialog_confirm(req) -> (
        req.title,
        "Suspended `user_dialog` continuation — choose an action to resume.",
        [p(req.message, class = "case-detail")],
        [
          ui_button(req.cancel_label, click = on_click("coro-cancel") { if is_open then dismiss_dialog_flow() else () }),
          ui_button(req.confirm_label, variant = "primary", click = on_click("coro-confirm") { if is_open then respond_dialog_confirm(True) else () }),
        ])
      Coro_dialog_prompt(req) -> (
        req.title,
        "Suspended `user_dialog` continuation — submit to pass `Just(value)` into `resume`.",
        [
          p(req.message, class = "case-detail"),
          ui_input_field("coro-prompt-input", "Input", effective_draft, placeholder = req.placeholder, on_change = fn(v) if is_open then set_draft(v) else ()),
        ],
        [
          ui_button(req.cancel_label, click = on_click("coro-prompt-cancel") { if is_open then dismiss_dialog_flow() else () }),
          ui_button(req.confirm_label, variant = "primary", click = on_click("coro-prompt-submit") { if is_open then respond_dialog_prompt(Just(effective_draft)) else () }),
        ])

    match display_view
      Coro_dialog_none -> empty()
      _ ->
        ui_modal(
          "coro-dialog-modal",
          open = is_open,
          title = title,
          subtitle = subtitle,
          on_close = fn() if is_open then dismiss_dialog_flow() else (),
          on_exited = fn() set_snap_kind(""),
          body = fn() body_nodes,
          footer = footer_nodes)
  }
