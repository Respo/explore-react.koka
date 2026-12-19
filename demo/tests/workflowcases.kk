module demo/tests/workflowcases

import demo/corodemo
import demo/model
import demo/runtimeframe
import demo/seed
import demo/tests/appharness
import demo/tests/support
import explore/react/boundary
import explore/react/core
import explore/react/renderer
import explore/react/runtime
import explore/react/state
import explore/react/workflow
import ui/form
import ui/overlay

fun run_coro_action<a>(owner : model, action : () -> <app_store,browser_host,div> a) : <div> (a, model, list<string>)
  var current := owner
  var audits := Nil
  val result =
    with handler
      fun read_model() current
      fun write_model(next) current := next
    with fun audit(msg) audits := Cons(msg, audits)
    with fun confirm_action(_msg) True
    with val current_operator = "test-operator"
    with fun now_label() "T+00"
    with fun wait_ms(_ms) ()
    with handler
      fun fetch_lab_snapshot() mock_lab_snapshot()
      fun post_lab_reply(_id, msg) msg
    action()
  (result, current, reverse(audits))

pub fun dialog_coroutine_two_step_resume_test() : <div> test_result
  val m0 = initial_model()
  val (step1, m1, audits1) = run_coro_action(m0, fn() start_dialog_flow(fn() release_approval_coroutine("edge-auth")))
  val waiting_confirm = match step1
    Dialog_await_confirm(req, _) -> req.title == "Step 1 · Confirm Coroutine Release"
    _ -> False
  val (step2, m2, _) = run_coro_action(m1, fn() resume_dialog_confirm(step1, True))
  val waiting_prompt = match step2
    Dialog_await_prompt(req, _) -> req.title == "Step 2 · Change Ticket" && req.default_value == "CHG-402"
    _ -> False
  val (step3, m3, audits3) = run_coro_action(m2, fn() resume_dialog_prompt(step2, Just("CHG-999")))
  val done_ok = not(dialog_step_is_active(step3))
  val toast_ok = match m3.toasts
    Cons(t, _) -> t.title == "Coroutine Deployed" && contains(t.message, "CHG-999")
    Nil -> False
  val audit_ok = audits1.is-empty && audits3 == ["[coro-dialog] deployed edge-auth with CHG-999"]
  Test_result(
    "user_dialog ctl suspends and resumes across two modal steps",
    "confirm=" ++ waiting_confirm.show ++ ", prompt=" ++ waiting_prompt.show ++ ", done=" ++ done_ok.show ++ ", toast=" ++ toast_ok.show,
    waiting_confirm && waiting_prompt && done_ok && toast_ok && audit_ok)

pub fun dialog_coroutine_scripted_and_cancel_test() : <div> test_result
  val m0 = initial_model()
  val (_, m_aborted, audits_aborted) = run_coro_action(m0, fn() {
    with_scripted_dialog([False], Nil) {
      release_approval_coroutine("edge-auth")
    }
  })
  val (_, m_cancelled, audits_cancelled) = run_coro_action(m0, fn() {
    with_scripted_dialog([True], [Nothing]) {
      release_approval_coroutine("edge-auth")
    }
  })
  val (_, m_approved, audits_approved) = run_coro_action(m0, fn() {
    with_scripted_dialog([True], [Just("CHG-777")]) {
      release_approval_coroutine("edge-auth")
    }
  })
  val ok =
    audits_aborted == ["[coro-dialog] aborted at step 1 for edge-auth"] &&
    audits_cancelled == ["[coro-dialog] cancelled at step 2 for edge-auth"] &&
    audits_approved == ["[coro-dialog] deployed edge-auth with CHG-777"] &&
    contains(m_approved.notice, "CHG-777") &&
    not(contains(m_aborted.notice, "CHG-777")) &&
    not(contains(m_cancelled.notice, "CHG-777"))
  Test_result(
    "with_scripted_dialog tests multi-step dialog flows synchronously",
    "abort=" ++ audits_aborted.length.show ++ ", cancel=" ++ audits_cancelled.length.show ++ ", approve=" ++ audits_approved.length.show,
    ok)

pub fun async_coroutine_two_stage_and_mock_test() : <div> test_result
  val m0 = initial_model()
  val (step1, m1, _) = run_coro_action(m0, fn() start_async_task(fn() bridge_async_coroutine("edge-auth", 450, 750)))
  val waiting_shell = match step1
    Async_waiting(req, _) -> req.kind == "shell" && req.key == "edge-auth" && req.delay_ms == 450
    _ -> False
  val (step2, m2, _) = run_coro_action(m1, fn() resolve_async_step(step1, "shell:edge-auth"))
  val waiting_detail = match step2
    Async_waiting(req, _) -> req.kind == "detail" && req.key == "edge-auth" && req.delay_ms == 750
    _ -> False
  val (step3, m3, audits3) = run_coro_action(m2, fn() resolve_async_step(step2, "detail:edge-auth"))
  val done_ok = not(async_step_is_waiting(step3)) && m3.coro_async.status == "ready" && m3.coro_async.shell_result == "shell:edge-auth" && m3.coro_async.detail_result == "detail:edge-auth"
  val (mock_res, m_sync, _) = run_coro_action(m0, fn() {
    with_mock_async(fn(req) req.kind ++ "=" ++ req.key) {
      bridge_async_coroutine("queue-drain", 650, 500)
    }
  })
  val sync_ok = mock_res.is-just && m_sync.coro_async.status == "ready" && m_sync.coro_async.detail_result == "detail=queue-drain"
  Test_result(
    "async_task ctl steps through two stages and runs synchronously via with_mock_async",
    "shell=" ++ waiting_shell.show ++ ", detail=" ++ waiting_detail.show ++ ", done=" ++ done_ok.show ++ ", sync=" ++ sync_ok.show,
    waiting_shell && waiting_detail && done_ok && sync_ok && audits3 == ["[coro-async] completed edge-auth"])

pub fun async_coroutine_switch_latest_unwinds_finally_test() : <div> test_result
  val m0 = initial_model()
  // Start first task; it suspends waiting for shell.
  val (step_a1, m1, _) = run_coro_action(m0, fn() start_async_task(fn() bridge_async_coroutine("edge-auth", 450, 750)))
  // Switch to a second task mid-flight: switch_latest_task cancels step_a1 first,
  // unwinding its `with finally` block before starting queue-drain.
  val (step_b1, m2, audits2) = run_coro_action(m1, fn() {
    switch_latest_task(Just(step_a1), fn() bridge_async_coroutine("queue-drain", 650, 500))
  })
  val cancel_fired = audits2 == ["[coro-async] cancelled edge-auth (superseded)"]
  val log_has_cancel = any(m2.coro_async.log, fn(line) contains(line, "[cancel] `edge-auth` (superseded)"))
  val waiting_b = match step_b1
    Async_waiting(req, _) -> req.kind == "shell" && req.key == "queue-drain"
    _ -> False
  // Complete the replacement task and verify it finishes without triggering on_async_cancel.
  val (step_b2, m3, _) = run_coro_action(m2, fn() resolve_async_step(step_b1, "shell:queue-drain"))
  val (step_b3, m4, audits4) = run_coro_action(m3, fn() resolve_async_step(step_b2, "detail:queue-drain"))
  val b_done = not(async_step_is_waiting(step_b3)) && m4.coro_async.status == "ready" && m4.coro_async.active_key == "queue-drain" && audits4 == ["[coro-async] completed queue-drain"]
  Test_result(
    "switch_latest_task cancels superseded continuation and runs on_async_cancel",
    "cancel=" ++ cancel_fired.show ++ ", log=" ++ log_has_cancel.show ++ ", waiting_b=" ++ waiting_b.show ++ ", done_b=" ++ b_done.show,
    cancel_fired && log_has_cancel && waiting_b && b_done)

pub fun coro_dialog_overlay_renders_portal_test() : <div> test_result
  val req = Confirm_request("Step 1 · Confirm Coroutine Release", "Approve deploy?", "Continue", "Abort")
  val m = initial_model()(route_name = "effects-lifecycle", coro_dialog = Coro_dialog_confirm(req))
  val h = app_harness(m)
  val html = render_node("0", h.tree)
  val has_title = contains(html, "Step 1 · Confirm Coroutine Release")
  val has_continue = contains(html, "Continue")
  val has_cards = contains(html, "Coroutine Dialog Flow (ctl + resume)") && contains(html, "Structured Async Coroutine (switch_latest + finally)")
  Test_result(
    "Coroutine dialog overlay mounts via Portal and effects panel renders workflow cards",
    "title=" ++ has_title.show ++ ", btn=" ++ has_continue.show ++ ", cards=" ++ has_cards.show,
    has_title && has_continue && has_cards)

pub fun textarea_value_patch_no_replace_test() : <div> test_result
  val prev = textarea("hello", key = "ta-1", id = "notes-1")
  val next = textarea("hello world", key = "ta-1", id = "notes-1")
  val patches = diff_node("0", prev, next)
  val replace_count = patches.filter(fn(p) patch/kind(p) == "replace").length
  val set_value = any(patches, fn(p) patch/kind(p) == "set-attr" && patch/name(p) == "value" && patch/value(p) == "hello world")
  val html = render_node("0", prev)
  val html_ok = contains(html, ">hello</textarea>") && not(contains(html, " value=\"hello\""))
  Test_result(
    "textarea updates via set-attr value patch without replacing DOM node",
    "replace=" ++ replace_count.show ++ ", set_value=" ++ set_value.show ++ ", html=" ++ html_ok.show,
    replace_count == 0 && set_value && html_ok)

pub fun table_direct_tr_falls_back_to_replace_test() : <div> test_result
  val row1 = tr([td([span("A")])], key = "r1")
  val row2 = tr([td([span("B")])], key = "r2")
  val direct_patches = diff_node("0", table_el([row1, row2], key = "tbl"), table_el([row2], key = "tbl"))
  val tbody_patches = diff_node("0", tbody([row1, row2], key = "tb"), tbody([row2], key = "tb"))
  val direct_replaces = any(direct_patches, fn(p) patch/kind(p) == "replace") && not(any(direct_patches, fn(p) patch/kind(p) == "sync-children"))
  val tbody_syncs = any(tbody_patches, fn(p) patch/kind(p) == "sync-children")
  Test_result(
    "Direct tr children under table fall back to replace while tbody uses sync-children",
    "direct_replace=" ++ direct_replaces.show ++ ", tbody_sync=" ++ tbody_syncs.show,
    direct_replaces && tbody_syncs)

pub fun inner_suspense_preserves_unvisited_child_state_test() : <div> test_result
  val (_, tree1) = with_component_runtime(Nil, fn() {
    run_component(group = "f", key = "k", render = fn() {
      feature_root("inner-susp", "panel") {
        suspense(p("loading")) {
          component("draft-child", "c1") {
            val (draft, set_draft) = use_local("text", "initial")
            if draft == "initial" then set_draft("kept-draft") else ()
            p(draft)
          }
        }
      }
    }).fst
  })
  val (_, tree2) = with_component_runtime(tree1, fn() {
    run_component(group = "f", key = "k", render = fn() {
      feature_root("inner-susp", "panel") {
        suspense(p("loading")) {
          component("draft-child", "c1") {
            val _ = await_resource("data", "c1", "loading", False, "ok")
            val (draft, _) = use_local("text", "initial")
            p(draft)
          }
        }
      }
    }).fst
  })
  val preserved = any(tree2, fn(entry) contains(entry.path, "draft-child") && entry.payload == "kept-draft")
  Test_result(
    "Inner suspense ctl abort preserves unvisited child state across outer feature_root",
    "preserved=" ++ preserved.show ++ ", entries=" ++ tree2.length.show,
    preserved)

pub fun overlay_aria_and_exit_inert_test() : <div> test_result
  val ((open_node, _, _), tree1) = with_component_runtime(Nil, fn() {
    run_component(group = "a11y", key = "m", render = fn() {
      portal_host {
        ui_modal("a11y-1", open = True, title = "Confirm Action", on_close = fn() (), body = fn() [p("Body")])
      }
    })
  })
  val ((exiting_node, _, _), _) = with_component_runtime(tree1, fn() {
    run_component(group = "a11y", key = "m", render = fn() {
      portal_host {
        ui_modal("a11y-1", open = False, title = "Confirm Action", on_close = fn() (), body = fn() [p("Body")])
      }
    })
  })
  val open_html = render_node("0", open_node)
  val exit_html = render_node("0", exiting_node)
  val has_aria = contains(open_html, "role=\"dialog\"") && contains(open_html, "aria-modal=\"true\"") && contains(open_html, "aria-labelledby=\"")
  val has_inert = contains(exit_html, "inert=\"\"") && not(contains(open_html, "inert=\"\""))
  Test_result(
    "ui_modal exposes dialog ARIA semantics and marks exiting shell inert",
    "aria=" ++ has_aria.show ++ ", inert=" ++ has_inert.show,
    has_aria && has_inert)

pub fun coro_prompt_initial_draft_and_exit_retention_test() : <div> test_result
  val req = Prompt_request("Step 2 · Change Ticket", "Enter ticket ID", default_value = "CHG-402", placeholder = "CHG-402")
  val m_open = initial_model()(route_name = "effects-lifecycle", coro_dialog = Coro_dialog_prompt(req))
  val ((node1, _, _), tree1) = with_component_runtime(Nil, fn() {
    run_component(group = "coro-test", key = "p", render = fn() portal_host { coro_dialog_overlay(m_open) })
  })
  val open_html = render_node("0", node1)
  val has_default_first_render = contains(open_html, "value=\"CHG-402\"")
  val m_closed = m_open(coro_dialog = Coro_dialog_none)
  val ((node2, _, _), _) = with_component_runtime(tree1, fn() {
    run_component(group = "coro-test", key = "p", render = fn() portal_host { coro_dialog_overlay(m_closed) })
  })
  val exit_html = render_node("0", node2)
  val retains_content = contains(exit_html, "Step 2 · Change Ticket") && contains(exit_html, "Enter ticket ID") && contains(exit_html, "inert=\"\"")
  Test_result(
    "coro_dialog_overlay uses default draft on first render and retains content during exit",
    "default=" ++ has_default_first_render.show ++ ", retains=" ++ retains_content.show,
    has_default_first_render && retains_content)

pub fun unmounted_presence_exit_completes_phase_test() : <div> test_result
  val scope = "showcase-overlays/page/ui-modal/m1"
  val seed = assoc_named_local_state(Nil, scope, "presence-phase", "exiting")
  val payload = scope ++ "/listeners/click/presence-finish-exit"
  val (handled, updated_tree) = run_local_action(seed, fn() complete_unmounted_presence_exit(payload))
  val phase_after = read_named_local_state(updated_tree, scope, "presence-phase", "")
  Test_result(
    "complete_unmounted_presence_exit closes stored phase when route listener is absent",
    "handled=" ++ handled.show ++ ", phase=" ++ phase_after,
    handled && phase_after == "closed")

pub fun form_field_validation_aria_test() : <div> test_result
  val ((err_node, _, _), _) = with_component_runtime(Nil, fn() {
    run_component(group = "form-a11y", key = "k", render = fn() portal_host {
      div([
        ui_input_field("svc", "Service", "", error = "Required", hint = "Service name", on_change = fn(_) ()),
        ui_input_field("opt", "Optional", "ok", hint = "Helpful note", on_change = fn(_) ()),
        ui_textarea_field("notes", "Notes", "", error = "Too short", on_change = fn(_) ()),
      ])
    })
  })
  val html = render_node("0", err_node)
  val has_invalid = contains(html, "aria-invalid=\"true\"")
  val has_err_desc = contains(html, "aria-describedby=\"err-") && contains(html, "id=\"err-")
  val has_hint_desc = contains(html, "aria-describedby=\"hint-") && contains(html, "id=\"hint-")
  val has_ta_err = contains(html, "aria-describedby=\"ta-err-") && contains(html, "id=\"ta-err-")
  Test_result(
    "Form fields associate error and hint messages via aria-invalid and aria-describedby",
    "invalid=" ++ has_invalid.show ++ ", err=" ++ has_err_desc.show ++ ", hint=" ++ has_hint_desc.show ++ ", ta=" ++ has_ta_err.show,
    has_invalid && has_err_desc && has_hint_desc && has_ta_err)
