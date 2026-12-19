module demo/tests/boundarycases

import demo/model
import demo/seed
import demo/tests/appharness
import demo/tests/support
import demo/todo/view
import demo/todo/viewmodel
import examples/first_component/component
import library/bridge
import ui/theme
import explore/react/action
import explore/react/boundary
import explore/react/core
import explore/react/inspection
import explore/react/renderer
import explore/react/runtime
import explore/react/state

pub fun use_local_snapshot_test() : <div> test_result
  val scope_name = component_local_path("local-test", "card")
  val (_node, tree, _effects) = run_local_state(Nil, fn() feature_root("local-test", "card") {
    val (count, set_count) = use_local("count", 0)
    val (open, set_open) = use_local("open", False)
    val (label, set_label) = use_local("label", "init")
    set_count(count + 42)
    set_open(not(open))
    set_label(label ++ "-ok")
    p("ok")
  })
  val restored = decode_state_snapshot(encode_state_snapshot(tree))
  val count_val = read_named_local_state(restored, scope_name, "count", -1)
  val open_val = read_named_local_state(restored, scope_name, "open", False)
  val label_val = read_named_local_state(restored, scope_name, "label", "")
  val passed = count_val == 42 && open_val && label_val == "init-ok"
  Test_result(
    "use_local persists bool, int, and string across snapshot",
    "count=" ++ count_val.show ++ ", open=" ++ open_val.show ++ ", label=" ++ label_val,
    passed)

pub fun cross_app_composability_test() : <div> test_result
  with with_test_browser(False, "T+0")
  val h0 = app_harness(initial_model()(route_name = "components-general"))
  val toggle_payload = button_payload_by_text(h0.tree, "Show answer")
  val found_listener = match find_registered_click(h0.registry, toggle_payload)
    Just(_) -> True
    Nothing -> False
  val h1 = app_harness_click_payload(h0, toggle_payload)
  val opened_html = render_node("0", h1.tree)
  val has_hide = opened_html.contains("Hide answer")
  val has_answer = opened_html.contains("State: open")
  Test_result(
    "Standalone first_component embeds directly in app",
    "listener=" ++ found_listener.show ++ ", opened=" ++ has_answer.show ++ ", hide-btn=" ++ has_hide.show,
    found_listener && has_answer && has_hide)

pub fun suspense_nested_isolation_test() : <div> test_result
  val (node, requests) = collect_suspensions(
    fn(req) div([p("outer-fallback:" ++ req.resource_key)])) fn() {
    val shell = await_resource("shell", "edge", "Loading shell", True, "Shell Ready")
    val detail_node = suspense_with(
      fn(req) p("inner-fallback:" ++ req.resource_key)) {
      val detail = await_resource("detail", "trace", "Loading trace", False, "Trace Ready")
      p(detail)
    }
    div([strong(shell), detail_node])
  }
  val html = render_node("0", node)
  val passed = html.contains("Shell Ready") && html.contains("inner-fallback:trace") && not(html.contains("outer-fallback")) && is-empty(requests)
  Test_result(
    "Nested suspense isolates inner fallback",
    "html=" ++ html,
    passed)

pub fun transition_suspense_stale_test() : <div> test_result
  val stale_view = Just(p("stale-shell-v1"))
  val kept = transition_suspense(
    stale_view,
    fn(req) p("skeleton:" ++ req.resource_key)) {
    val _next = await_resource("shell", "v2", "Loading v2", False, "shell-v2")
    p("shell-v2")
  }
  val cold = transition_suspense(
    Nothing,
    fn(req) p("skeleton:" ++ req.resource_key)) {
    val _next = await_resource("shell", "v2", "Loading v2", False, "shell-v2")
    p("shell-v2")
  }
  val bridge_pending_html = render_node("0", render_bridge_stage(bridge_case_by_name("edge-auth"), "note", "edge-auth", "", "pending", "idle"))
  val bridge_refresh_html = render_node("0", render_bridge_stage(bridge_case_by_name("edge-auth"), "note", "queue-drain", "edge-auth", "refreshing", "ready"))
  val passed =
    render_node("0", kept).contains("stale-shell-v1") &&
    render_node("0", cold).contains("skeleton:v2") &&
    bridge_pending_html.contains("Outer fallback (shell)") &&
    bridge_refresh_html.contains("Transition keeps stale content visible")
  Test_result(
    "transition_suspense retains stale shell while refreshing",
    "kept=" ++ render_node("0", kept).contains("stale-shell-v1").show ++ ", cold=" ++ render_node("0", cold).contains("skeleton:v2").show,
    passed)

pub fun ctl_abort_unwinds_hook_scope_test() : <div> test_result
  // Seed a feature with a persistent ordinary child so a bad finish_feature_scope()
  // during an aborted render would erroneously sweep it!
  val (_seed, seeded_tree, _seed_fx) = run_local_state(Nil, fn() feature_root("ctl-test", "root") {
    component("child", "keep") {
      val (_v, set_v) = use_local("v", "initial")
      set_v("preserved")
      p("keep")
    }
  })
  val ((aborted_node, sibling_key), after_tree, _after_fx) = run_local_state(seeded_tree, fn() {
    val suspended_node = suspense_with(fn(_req) p("suspended")) {
      feature_root("ctl-test", "root") {
        val _data = await_resource("res", "x", "wait", False, "ok")
        p("never")
      }
    }
    // Check that the scope stack unwound completely before sibling renders.
    val sibling = feature_root("ctl-test", "sibling") { feature_key() }
    (suspended_node, sibling)
  })
  val keep_scope = component_child_path(component_local_path("ctl-test", "root"), "child", "keep")
  val keep_value = read_named_local_state(after_tree, keep_scope, "v", "swept")
  val passed =
    render_node("0", aborted_node).contains("suspended") &&
    sibling_key == "ctl-test:sibling" &&
    keep_value == "preserved"
  Test_result(
    "ctl abort unwinds scope without sweeping unreached children",
    "sibling=" ++ sibling_key ++ ", child=" ++ keep_value,
    passed)

pub fun error_boundary_isolation_test() : <div> test_result
  val tree = div([
    error_boundary(fn(err) p("caught:" ++ err.code)) {
      guard_render(False, code = "E_BOOM", message = "boom")
      p("unreachable")
    },
    error_boundary(fn(err) p("caught:" ++ err.code)) {
      p("healthy-sibling")
    },
  ])
  val html = render_node("0", tree)
  val passed = html.contains("caught:E_BOOM") && not(html.contains("unreachable")) && html.contains("healthy-sibling")
  Test_result(
    "error_boundary isolates failures to nearest boundary",
    "html=" ++ html,
    passed)

pub fun context_override_test() : <div> test_result
  val resolved = with_theme(Theme_light) {
    with_density(Density_comfortable) {
      val outer = surface_classes("zone")
      val inner = with_theme(Theme_slate) {
        with_density(Density_compact) {
          surface_classes("zone")
        }
      }
      val restored = surface_classes("zone")
      (outer, inner, restored)
    }
  }
  val (outer, inner, restored) = resolved
  val passed =
    outer == "zone theme-light density-comfortable" &&
    inner == "zone theme-slate density-compact" &&
    restored == "zone theme-light density-comfortable"
  Test_result(
    "effect val context propagates and overrides locally",
    outer ++ " -> " ++ inner ++ " -> " ++ restored,
    passed)

pub fun dom_fx_pure_interception_test() : io test_result
  var focused : list<string> := Nil
  var flashed : list<string> := Nil
  with handler
    fun fx_focus(marker) focused := Cons(marker, focused)
    fun fx_flash(marker, class_name) flashed := Cons(marker ++ ":" ++ class_name, flashed)
    fun fx_log(_msg) ()
    fun fx_schedule_timer(_key, _delay, _payload) ()
    fun fx_cancel_timer(_key) ()
  val seeded = initial_model()(draft = "Test dom_fx")
  val h0 = todo_harness(seeded)
  val h1 = with_test_browser(False, "T+0", fn() harness_fire_named_click(h0, "add-task", todo_harness_render))
  val _reg = foldl(h1.effects, empty_effect_registry(), fn(reg, item) run_scheduled_effect(reg, item, fn(_e) ()))
  val focus_ok = any(focused, fn(m) m == "draft")
  val flash_ok = any(flashed, fn(m) m == "todo-note:effect-pulse")
  Test_result(
    "dom_fx intercepts focus and flash in memory",
    "focused=" ++ focused.show ++ ", flashed=" ++ flashed.show,
    focus_ok && flash_ok)
