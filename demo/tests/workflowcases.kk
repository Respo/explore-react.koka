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
import ui/theme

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

pub fun cooperative_render_budget_test() : <div> test_result
  fun render_items(items : list<string>) : <render_scheduler,div> list<vnode>
    match items
      Nil -> Nil
      Cons(item, rest) -> {
        yield_slice(item)
        Cons(p(item, key = item), render_items(rest))
      }
  val step0 = start_cooperative_render(fn() div(render_items(["a", "b", "c", "d"])))
  val paused_at_a = match step0
    Render_paused(lbl, _, _) -> lbl == "a"
    _ -> False
  val step2 = run_render_budget(2, step0)
  val paused_at_c = match step2
    Render_paused(lbl, _, _) -> lbl == "c"
    _ -> False
  val step_done = run_render_budget(4, step2)
  val done_html = match step_done
    Render_done(node) -> render_node("0", node)
    _ -> ""
  val sync_html = render_node("0", with_sync_render(fn() div(render_items(["a", "b", "c", "d"]))))
  var finalized := 0
  val paused_with_finally = start_cooperative_render(fn() {
    with finally { finalized := finalized + 1 }
    yield_slice("mid")
    "ok"
  })
  val not_finalized_while_paused = finalized == 0
  val _ = cancel_render_step(paused_with_finally)
  val finalized_on_cancel = finalized == 1
  val ok = paused_at_a && paused_at_c && done_html != "" && done_html == sync_html && not_finalized_while_paused && finalized_on_cancel
  Test_result(
    "render_scheduler raw ctl yield_slice pauses without finalizing and unwinds on cancel",
    "a=" ++ paused_at_a.show ++ ", c=" ++ paused_at_c.show ++ ", match=" ++ (done_html == sync_html).show ++ ", paused_fin=" ++ not_finalized_while_paused.show ++ ", cancel_fin=" ++ finalized_on_cancel.show,
    ok)

pub fun transaction_commit_and_rollback_test() : <div> test_result
  val m0 = initial_model()(notice = "clean-before")
  val (res_rb, m_rb, _) = run_coro_action(m0, fn() {
    run_model_transaction {
      update_model(fn(m) m(notice = "dirty-step-1", draft = "dirty-draft"))
      guard_tx(False, "policy-denied")
      update_model(fn(m) m(notice = "unreachable"))
    }
  })
  val rb_ok = match res_rb
    Tx_rolled_back(reason) -> reason == "policy-denied" && m_rb.notice == "clean-before" && m_rb.draft == ""
    _ -> False
  val (res_ok, m_ok, _) = run_coro_action(m0, fn() {
    run_model_transaction {
      update_model(fn(m) m(notice = "step-1"))
      guard_tx(True, "ok")
      update_model(fn(m) m(notice = "committed-final"))
      42
    }
  })
  val commit_ok = match res_ok
    Tx_committed(v) -> v == 42 && m_ok.notice == "committed-final"
    _ -> False
  Test_result(
    "run_model_transaction commits atomically and reverts all writes on ctl rollback",
    "rollback=" ++ rb_ok.show ++ ", commit=" ++ commit_ok.show,
    rb_ok && commit_ok)

pub fun fragment_flattens_nested_children_test() : <div> test_result
  val tree = div([
    strong("Head"),
    fragment([p("One"), fragment([p("Two")]), fragment(Nil)]),
    span("Tail"),
  ])
  val html = render_node("0", tree)
  val ok =
    vnode/children(tree).length == 4 &&
    not(contains(html, "k-fragment")) &&
    not(contains(html, "k-empty")) &&
    contains(html, "<p data-kpath=\"0.1\">One</p><p data-kpath=\"0.2\">Two</p>")
  Test_result(
    "fragment splices nested children directly into parent with zero wrapper nodes",
    "count=" ++ vnode/children(tree).length.show ++ ", clean=" ++ ok.show,
    ok)

pub fun set_text_and_listener_attr_diff_test() : <div> test_result
  val prev_p = p("Old text", key = "p1", class = "note")
  val next_p = p("New text", key = "p1", class = "note")
  val text_patches = diff_node("0", prev_p, next_p)
  val text_ok =
    text_patches.length == 1 &&
    any(text_patches, fn(pt) patch/kind(pt) == "set-text" && patch/value(pt) == "New text")

  val prev_btn = button("Go", key = "b1", click = click_listener("act-1"))
  val next_btn = button("Go!", key = "b1", click = click_listener("act-2"))
  val btn_patches = diff_node("0", prev_btn, next_btn)
  val btn_no_replace = not(any(btn_patches, fn(pt) patch/kind(pt) == "replace"))
  val btn_attr_ok = any(btn_patches, fn(pt) patch/kind(pt) == "set-attr" && patch/name(pt) == "data-k-click" && patch/value(pt) == "act-2")
  val btn_text_ok = any(btn_patches, fn(pt) patch/kind(pt) == "set-text" && patch/value(pt) == "Go!")
  Test_result(
    "diff_node emits set-text for leaf text and set-attr for listener changes without replace",
    "text=" ++ text_ok.show ++ ", no_replace=" ++ btn_no_replace.show ++ ", attr=" ++ btn_attr_ok.show ++ ", btn_text=" ++ btn_text_ok.show,
    text_ok && btn_no_replace && btn_attr_ok && btn_text_ok)

pub fun read_tracker_auto_memo_test() : <div> test_result
  var ver_a := 1
  var ver_b := 1
  var ver_unused := 1
  var runs := 0
  fun version_of(k : string)
    if k == "a" then ver_a
    else if k == "b" then ver_b
    else ver_unused
  fun compute()
    runs := runs + 1
    track_read("a", version_of("a"))
    track_read("b", version_of("b"))
    "a=" ++ ver_a.show ++ ",b=" ++ ver_b.show
  val (rec1, reused1) = memo_reuse(Nothing, version_of, compute)
  // Mutating an unread key must still reuse the memoized value.
  ver_unused := 99
  val (rec2, reused2) = memo_reuse(Just(rec1), version_of, compute)
  // Mutating a tracked key invalidates and recomputes automatically.
  ver_b := 2
  val (rec3, reused3) = memo_reuse(Just(rec2), version_of, compute)
  val ok = not(reused1) && reused2 && not(reused3) && runs == 2 && rec2.value == "a=1,b=1" && rec3.value == "a=1,b=2"
  Test_result(
    "read_tracker memo_reuse skips recompute until a tracked dependency version changes",
    "reused=" ++ reused1.show ++ "/" ++ reused2.show ++ "/" ++ reused3.show ++ ", runs=" ++ runs.show,
    ok)

pub fun resource_cache_suspense_async_loop_test() : <div> test_result
  val render_card = fn() {
    val profile = use_resource("user", "u42", "Loading user u42")
    p("Loaded: " ++ profile)
  }
  // Pass 1: empty cache -> use_resource suspends and collect_suspensions records the request.
  val (node1, missing) = with_resource_cache(Nil) {
    collect_suspensions(fn(req) p("fallback:" ++ req.resource_key), render_card)
  }
  val pass1_ok = render_node("0", node1) == "<p data-kpath=\"0\">fallback:u42</p>" && missing.length == 1
  // Pass 2: feed missing requests into async_task fetcher -> populate cache.
  val fetched = match with_mock_async(fn(req) req.kind ++ "#" ++ req.key ++ "@ok", fn() fetch_suspended_resources(missing))
    Just(entries) -> entries
    Nothing -> Nil
  // Pass 3: re-render with populated cache -> zero suspensions and full content.
  val (node2, missing2) = with_resource_cache(fetched) {
    collect_suspensions(fn(req) p("fallback:" ++ req.resource_key), render_card)
  }
  val pass3_ok = render_node("0", node2) == "<p data-kpath=\"0\">Loaded: user#u42@ok</p>" && missing2.is-empty
  Test_result(
    "resource_cache closes the Suspense -> async_task -> re-render loop",
    "pass1=" ++ pass1_ok.show ++ ", fetched=" ++ fetched.length.show ++ ", pass3=" ++ pass3_ok.show,
    pass1_ok && fetched.length == 1 && pass3_ok)

pub fun use_ref_persists_in_memory_and_omits_snapshot_test() : <div> test_result
  val (_, tree1) = with_component_runtime(Nil, fn() {
    run_component(group = "ref-test", key = "k", render = fn() {
      val (r, _) = use_ref("ephemeral", "first-init")
      val (l, set_l) = use_local("ref:ephemeral", "init")
      if l == "init" then set_l("saved-in-snap") else ()
      p(r ++ ":" ++ l)
    }).fst
  })
  val ((node2, _, _), _) = with_component_runtime(tree1, fn() {
    run_component(group = "ref-test", key = "k", render = fn() {
      val (r, _) = use_ref("ephemeral", "second-fallback-ignored")
      val (l, _) = use_local("ref:ephemeral", "init")
      p(r ++ ":" ++ l)
    })
  })
  val in_mem_ok = contains(render_node("0", node2), "first-init:saved-in-snap")
  val snapshot = encode_state_snapshot(tree1)
  val snap_omits_ref = contains(snapshot, "saved-in-snap") && not(contains(snapshot, "first-init")) && not(contains(snapshot, "respo/ref:"))
  Test_result(
    "use_ref initializes once, isolates namespace from use_local, and omits HMR snapshots",
    "in_mem=" ++ in_mem_ok.show ++ ", snap_omits=" ++ snap_omits_ref.show,
    in_mem_ok && snap_omits_ref)

pub fun keymap_host_collects_lifo_shortcuts_test() : <div> test_result
  val tree = keymap_host {
    on_shortcut("outer-esc", "Escape", click_listener("close-outer"))
    val _ = error_boundary(fn(_) p("recovered")) {
      isolate_shortcuts {
        on_shortcut("aborted-esc", "Escape", click_listener("ghost-close"))
        fail_render(Render_failure("E_KEY", "boom", "test"))
      }
    }
    on_shortcut("inner-esc", "Escape", click_listener("close-inner"))
    on_shortcut("quick-find", "Alt+k", click_listener("open-search"))
    div([p("Body")])
  }
  val html = render_node("0", tree)
  val input_root_html = render_node("0", keymap_host {
    on_shortcut("inp-esc", "Escape", click_listener("close-input"))
    input_text("val")
  })
  val has_outer = contains(html, "data-k-shortcut-payload=\"close-outer\"")
  val has_inner = contains(html, "data-k-shortcut-payload=\"close-inner\"")
  val no_ghost = not(contains(html, "ghost-close"))
  val has_combo = contains(html, "data-k-shortcut-key=\"Alt+k\"")
  val input_root_ok = contains(input_root_html, "data-k-shortcut-payload=\"close-input\"")
  val outer_pos = match html.find("close-outer")
    Just(s) -> s.before.count
    Nothing -> -1
  val inner_pos = match html.find("close-inner")
    Just(s) -> s.before.count
    Nothing -> -1
  val order_ok = outer_pos >= 0 && inner_pos > outer_pos
  Test_result(
    "keymap_host emits LIFO shortcuts, discards aborted ones, and supports void roots",
    "outer=" ++ has_outer.show ++ ", inner=" ++ has_inner.show ++ ", no_ghost=" ++ no_ghost.show ++ ", combo=" ++ has_combo.show ++ ", void_root=" ++ input_root_ok.show ++ ", order=" ++ order_ok.show,
    has_outer && has_inner && no_ghost && has_combo && input_root_ok && order_ok)

pub fun with_form_aggregates_field_validation_test() : <div> test_result
  val (err_msgs, summary_bad) = with_form {
    val e1 = validate_field("service", "Service is required")
    val e2 = validate_field("region", "")
    val e3 = validate_field("replicas", "Must be >= 1")
    [e1, e2, e3]
  }
  val (_, summary_ok) = with_form {
    val _ = validate_field("service", "")
    val _ = validate_field("region", "")
    "ok"
  }
  val ok =
    not(summary_bad.valid) &&
    summary_bad.errors.length == 2 &&
    err_msgs == ["Service is required", "", "Must be >= 1"] &&
    summary_ok.valid &&
    summary_ok.errors.is-empty
  Test_result(
    "with_form collects field validation errors and computes form validity automatically",
    "bad_count=" ++ summary_bad.errors.length.show ++ ", ok_valid=" ++ summary_ok.valid.show,
    ok)

pub fun multi_shot_variant_matrix_test() : <div> test_result
  val variants = collect_variants {
    val th = choose([Theme_light, Theme_slate])
    val dn = choose([Density_comfortable, Density_compact])
    with_theme(th) {
      with_density(dn) {
        theme_name(current_theme) ++ ":" ++ density_name(current_density)
      }
    }
  }
  val expected = ["light:comfortable", "light:compact", "slate:comfortable", "slate:compact"]
  val ok = variants == expected
  Test_result(
    "Multi-shot ctl choose forks a single expression across Theme x Density matrix",
    "variants=" ++ variants.join(","),
    ok)
