module demo/tests/uicases

import demo/model
import demo/seed
import demo/tests/appharness
import demo/tests/support
import library/dialog
import ui/components
import ui/display
import ui/form
import ui/overlay
import explore/react/action
import explore/react/boundary
import explore/react/core
import explore/react/inspection
import explore/react/renderer
import explore/react/runtime
import explore/react/state

pub fun portal_lifts_to_root_test() : <div> test_result
  val ((node, _tree, _fx), registry) = run_event_registry(fn() run_local_state(Nil, fn() {
    portal_host {
      div([
        component("inner", "deep") {
          val modal_node = create_portal(
            "deep-modal",
            Portal_modal,
            button("Portal Action", click = on_click("fire") { () }))
          div([p("Inner body"), modal_node], class = "clipped")
        },
      ], class = "app-shell")
    }
  }))
  val html = render_node("0", node)
  val in_root = html.contains("__portal_root") || html.contains("portal-root")
  val has_overlay_layer = html.contains("portal-layer-overlays")
  val has_btn = html.contains("Portal Action")
  val listener_ok = match find_registered_click_by_semantic(registry, "fire")
    Just(_) -> True
    Nothing -> False
  Test_result(
    "create_portal lifts node to app root while keeping listeners",
    "root=" ++ in_root.show ++ ", layer=" ++ has_overlay_layer.show ++ ", listener=" ++ listener_ok.show,
    in_root && has_overlay_layer && has_btn && listener_ok)

fun index_of_text(haystack : string, needle : string) : int
  match haystack.find(needle)
    Just(slice) -> slice.before.string.count
    Nothing -> -1

pub fun nested_portal_order_test() : <div> test_result
  val (node, _tree, _fx) = run_local_state(Nil, fn() {
    portal_host {
      div([
        create_portal("outer", Portal_modal, p("outer-modal-body")),
        create_portal("inner", Portal_drawer, p("inner-drawer-body")),
        create_portal("notice", Portal_toast, p("toast-body")),
      ], class = "app")
    }
  })
  val html = render_node("0", node)
  val overlays_idx = index_of_text(html, "portal-layer-overlays")
  val outer_idx = index_of_text(html, "outer-modal-body")
  val inner_idx = index_of_text(html, "inner-drawer-body")
  val toasts_idx = index_of_text(html, "portal-layer-toasts")
  val toast_body_idx = index_of_text(html, "toast-body")
  val ordered =
    overlays_idx >= 0 &&
    overlays_idx < outer_idx &&
    outer_idx < inner_idx &&
    inner_idx < toasts_idx &&
    toasts_idx < toast_body_idx
  Test_result(
    "Nested portals preserve stacking order with toasts on top",
    "outer=" ++ outer_idx.show ++ ", inner=" ++ inner_idx.show ++ ", toasts=" ++ toasts_idx.show,
    ordered)

pub fun isolate_portals_discards_on_ctl_abort_test() : <div> test_result
  val (node, entries) = collect_portals(fn() {
    error_boundary(fn(err) p("fallback:" ++ err.code)) {
      isolate_portals {
        val _ghost = create_portal("ghost-modal", Portal_modal, p("should-not-leak"))
        guard_render(False, code = "E_ABORT", message = "boom")
        p("unreachable")
      }
    }
  })
  val html = render_node("0", node)
  val passed = html.contains("fallback:E_ABORT") && is-empty(entries)
  Test_result(
    "isolate_portals discards buffered portals on ctl abort",
    "entries=" ++ length(entries).show ++ ", html=" ++ html,
    passed)

pub fun ui_form_widgets_test() : <div> test_result
  with with_test_browser(False, "T+0")
  val h0 = app_harness(initial_model()(route_name = "components-forms"))
  val html0 = render_node("0", h0.tree)
  val has_controls =
    html0.contains("ui-switch") &&
    html0.contains("ui-checkbox") &&
    html0.contains("ui-segmented") &&
    html0.contains("ui-radio-group") &&
    html0.contains("ui-select") &&
    html0.contains("ui-textarea")
  val clean = is-empty(h0.registry.warnings)
  Test_result(
    "Data Entry components render cleanly without listener warnings",
    "controls=" ++ has_controls.show ++ ", warnings=" ++ length(h0.registry.warnings).show,
    has_controls && clean)

pub fun crud_template_flow_test() : <div> test_result
  with with_test_browser(False, "T+0")
  val h0 = app_harness(initial_model()(route_name = "template-crud"))
  val start_count = length(h0.owner.members)
  // Open Inspect drawer on row 1 (Lin Chen)
  val h1 = app_harness_click_payload(h0, keyed_button_payload(h0.tree, "member-tr-1", "Inspect"))
  val drawer_open = vnode_find_key(h1.tree, "portal-drawer-crud-inspect-1").is-just
  // Open nested Transfer Role modal inside the drawer
  val h2 = app_harness_click_payload(h1, button_payload_by_text(h1.tree, "Transfer / Escalate Role (Nested Modal)"))
  val both_open =
    vnode_find_key(h2.tree, "portal-drawer-crud-inspect-1").is-just &&
    vnode_find_key(h2.tree, "portal-modal-crud-transfer-1").is-just
  // Confirm transfer -> updates member & pushes Toast!
  val h3 = app_harness_click_payload(h2, button_payload_by_text(h2.tree, "Confirm Transfer"))
  val toast_added = length(h3.owner.toasts) >= 1 && render_node("0", h3.tree).contains("portal-layer-toasts")
  // Delete row 2 via Popconfirm -> confirm
  val h4 = app_harness_click_payload(h3, keyed_button_payload(h3.tree, "member-tr-2", "Delete"))
  val confirm_payload = match vnode_find_key(h4.tree, "pc-ok-del-member-2")
    Just(node) -> vnode_click_payload(node)
    Nothing -> ""
  val h5 = app_harness_click_payload(h4, confirm_payload)
  val after_delete = length(h5.owner.members)
  val clean = is-empty(h0.registry.warnings) && is-empty(h2.registry.warnings) && is-empty(h5.registry.warnings)
  Test_result(
    "CRUD template handles Drawer, nested Modal, Popconfirm, and Toasts",
    "drawer=" ++ drawer_open.show ++ ", nested=" ++ both_open.show ++ ", toast=" ++ toast_added.show ++ ", count=" ++ start_count.show ++ "->" ++ after_delete.show,
    drawer_open && both_open && toast_added && after_delete == start_count - 1 && clean)

pub fun wizard_template_flow_test() : <div> test_result
  with with_test_browser(False, "T+0")
  val h0 = app_harness(initial_model()(route_name = "template-wizard"))
  val h1 = app_harness_click_payload(h0, button_payload_by_text(h0.tree, "Next: Rollout Strategy →"))
  val h2 = app_harness_click_payload(h1, button_payload_by_text(h1.tree, "Next: Review & Gate →"))
  val has_slate_preview = render_node("0", h2.tree).contains("theme-slate density-compact")
  val h3 = app_harness_click_payload(h2, button_payload_by_text(h2.tree, "Launch Release (Open Gate Modal)"))
  val gate_open = vnode_find_key(h3.tree, "portal-modal-wiz-launch-gate").is-just
  val h4 = app_harness_click_payload(h3, button_payload_by_text(h3.tree, "Confirm & Launch"))
  val result_html = render_node("0", h4.tree)
  val launched = result_html.contains("Release Launched:") && any(h4.owner.lab.activity_log, fn(line) line.contains("[deploy]"))
  val toast_ok = length(h4.owner.toasts) >= 1
  val clean = is-empty(h0.registry.warnings) && is-empty(h3.registry.warnings) && is-empty(h4.registry.warnings)
  Test_result(
    "Wizard template completes multi-step flow with Context preview and Portal gate",
    "slate=" ++ has_slate_preview.show ++ ", gate=" ++ gate_open.show ++ ", launched=" ++ launched.show ++ ", toast=" ++ toast_ok.show,
    has_slate_preview && gate_open && launched && toast_ok && clean)

pub fun nested_modal_drawer_dom_order_test() : <div> test_result
  val ((node, _tree, _fx), _registry) = run_event_registry(fn() run_local_state(Nil, fn() {
    portal_host {
      ui_modal(
        "order-outer",
        open = True,
        title = "Outer Modal",
        on_close = fn() (),
        body = fn() [
          ui_drawer(
            "order-inner",
            open = True,
            title = "Inner Drawer",
            on_close = fn() (),
            body = fn() [p("Nested body")]),
        ])
    }
  }))
  val html = render_node("0", node)
  val modal_idx = index_of_text(html, "ui-modal-shell")
  val drawer_idx = index_of_text(html, "ui-drawer-shell")
  val ordered = modal_idx >= 0 && drawer_idx > modal_idx
  Test_result(
    "Lazy body() emits parent Modal strictly before nested Drawer",
    "modal=" ++ modal_idx.show ++ ", drawer=" ++ drawer_idx.show,
    ordered)

alias test_modal_event = <>

fun render_test_modal(tree : list<state_entry>, is_open : bool) : <div> (vnode, list<state_entry>, list<scheduled_effect>, event_registry<test_modal_event>)
  val ((node, next_tree, effects), registry) = run_event_registry(fn() run_local_state(tree, fn() {
    portal_host {
      ui_modal("pres-test", open = is_open, title = "Presence Modal", on_close = fn() (), body = fn() [p("hello")])
    }
  }))
  (node, next_tree, effects, registry)

fun capture_dom_timers<a,e::E>(action : () -> <dom_fx|e> a) : e (a, list<(string, int, string)>, list<string>)
  var scheduled : list<(string, int, string)> := Nil
  var cancelled : list<string> := Nil
  with return(res) (res, reverse(scheduled), reverse(cancelled))
  with handler
    fun fx_focus(_m) ()
    fun fx_flash(_m, _c) ()
    fun fx_log(_m) ()
    fun fx_schedule_timer(k, ms, payload) scheduled := Cons((k, ms, payload), scheduled)
    fun fx_cancel_timer(k) cancelled := Cons(k, cancelled)
  action()

fun run_test_effects(fx : list<scheduled_effect>, reg : list<registered_effect>) : <dom_fx,io> list<registered_effect>
  foldl(fx, reg, fn(acc, item) run_scheduled_effect(acc, item, fn(_e) ()))

fun fire_presence_exit(tree : list<state_entry>, reg : event_registry<test_modal_event>) : <div> list<state_entry>
  match find_registered_click_by_semantic(reg, "presence-finish-exit")
    Nothing -> tree
    Just(found) -> {
      val (_unit, next_t) = discard_actions(fn() run_local_action(tree, fn() run_registered_click(found)))
      next_t
    }

pub fun presence_exit_and_set_attr_patch_test() : io test_result
  val (open_node, t1, fx1, _r1) = render_test_modal(Nil, True)
  val (reg1, _s1, _c1) = capture_dom_timers(fn() run_test_effects(fx1, empty_effect_registry()))
  val (exiting_node, t2, fx2, r2) = render_test_modal(t1, False)
  val (_reg2, scheduled, _c2) = capture_dom_timers(fn() run_test_effects(fx2, reg1))
  val t3 = fire_presence_exit(t2, r2)
  val (closed_node, _t4, _fx4, _r4) = render_test_modal(t3, False)
  val patches = diff_node("0", open_node, exiting_node)
  val replace_count = length(filter(patches, fn(item) patch/kind(item) == "replace"))
  val set_attr_count = length(filter(patches, fn(item) patch/kind(item) == "set-attr"))
  val exiting_html = render_node("0", exiting_node)
  val timer_ok = match scheduled
    [(_k, ms, payload)] -> ms == 220 && payload != ""
    _ -> False
  val closed_html = render_node("0", closed_node)
  val passed =
    render_node("0", open_node).contains("anim-open") &&
    exiting_html.contains("anim-exiting") &&
    exiting_html.contains("data-k-dialog-shell=\"exiting\"") &&
    replace_count == 0 &&
    set_attr_count >= 1 &&
    timer_ok &&
    not(closed_html.contains("ui-modal-shell"))
  Test_result(
    "use_presence animates exit via set-attr patches and schedules timer",
    "replace=" ++ replace_count.show ++ ", set-attr=" ++ set_attr_count.show ++ ", timer=" ++ timer_ok.show ++ ", unmounted=" ++ not(closed_html.contains("ui-modal-shell")).show,
    passed)

pub fun presence_reopen_cancels_exit_timer_test() : io test_result
  val (_n1, t1, fx1, _r1) = render_test_modal(Nil, True)
  val (reg1, _s1, _c1) = capture_dom_timers(fn() run_test_effects(fx1, empty_effect_registry()))
  val (_n2, t2, fx2, _r2) = render_test_modal(t1, False)
  val (reg2, scheduled, _c2) = capture_dom_timers(fn() run_test_effects(fx2, reg1))
  val (reopen_node, _t3, fx3, _r3) = render_test_modal(t2, True)
  val (_reg3, _s3, cancelled) = capture_dom_timers(fn() run_test_effects(fx3, reg2))
  val scheduled_key = match scheduled
    [(k, _ms, _p)] -> k
    _ -> ""
  val was_cancelled = any(cancelled, fn(k) k == scheduled_key && scheduled_key != "")
  val back_open = render_node("0", reopen_node).contains("anim-open")
  Test_result(
    "use_presence cancels exit timer when re-opened mid-exit",
    "scheduled=" ++ scheduled_key ++ ", cancelled=" ++ was_cancelled.show ++ ", open=" ++ back_open.show,
    was_cancelled && back_open)

fun render_keyed_portal_test(modal_open : bool, drawer_open : bool) : <div> vnode
  val ((node, _t, _fx), _reg) = run_event_registry(fn() run_local_state(Nil, fn() {
    portal_host {
      div([
        p("app-body", key = "app-body"),
        ui_modal(
          "sync-m",
          open = modal_open,
          title = "Sync Modal",
          on_close = fn() (),
          body = fn() [
            ui_drawer(
              "sync-d",
              open = drawer_open,
              title = "Sync Drawer",
              on_close = fn() (),
              body = fn() [p("drawer-body")]),
          ]),
      ], key = "app-root")
    }
  }))
  node

pub fun portal_keyed_sync_no_root_replace_test() : <div> test_result
  val closed = render_keyed_portal_test(False, False)
  val open1 = render_keyed_portal_test(True, False)
  val open2 = render_keyed_portal_test(True, True)
  val p1 = diff_node("0", closed, open1)
  val p2 = diff_node("0", open1, open2)
  val r1 = length(filter(p1, fn(item) patch/kind(item) == "replace"))
  val r2 = length(filter(p2, fn(item) patch/kind(item) == "replace"))
  val s1 = any(p1, fn(item) patch/kind(item) == "sync-children" && patch/value(item) == "new")
  val s2 = any(p2, fn(item) patch/kind(item) == "sync-children" && patch/value(item) == "0,new")
  val passed = r1 == 0 && r2 == 0 && s1 && s2
  Test_result(
    "Keyed portal sync avoids full-root replace patches",
    "r1=" ++ r1.show ++ ", r2=" ++ r2.show ++ ", s1=" ++ s1.show ++ ", s2=" ++ s2.show,
    passed)

pub fun dialog_overlay_presence_preserves_content_test() : <div> test_result
  with with_test_browser(False, "T+0")
  val (opened, _audits) = capture_dialog_click(dialog_base_model(), dialog_open_payload("alert"))
  val h0 = app_harness(opened)
  val h1 = app_harness_click_payload(h0, button_payload_by_text(h0.tree, "I read it"))
  val exiting_html = render_node("0", h1.tree)
  val root_patches = diff_node("0", h0.tree, h1.tree)
  val root_replaced = any(root_patches, fn(item) patch/kind(item) == "replace" && patch/path(item) == "0")
  val shell_replaces = match (vnode_find_key(h0.tree, "alert-overlay-shell"), vnode_find_key(h1.tree, "alert-overlay-shell"))
    (Just(s0), Just(s1)) -> length(filter(diff_node("shell", s0, s1), fn(item) patch/kind(item) == "replace"))
    _ -> -1
  val finish_id = match find_registered_click_by_semantic(h1.registry, "presence-finish-exit")
    Just(found) -> registered_click/id(found)
    Nothing -> ""
  val h2 = if finish_id == "" then h1 else app_harness_click_payload(h1, finish_id)
  val closed_html = render_node("0", h2.tree)
  val content_kept = exiting_html.contains("Alert demo") && exiting_html.contains("controlled alert surface")
  val exiting_ok = exiting_html.contains("anim-exiting") && exiting_html.contains("data-k-dialog-shell=\"exiting\"")
  val unmounted_ok = finish_id != "" && not(closed_html.contains("alert-overlay-shell"))
  val passed = not(root_replaced) && shell_replaces == 0 && content_kept && exiting_ok && unmounted_ok
  Test_result(
    "App dialog overlay preserves content while animating exit",
    "root_replace=" ++ root_replaced.show ++ ", shell_replace=" ++ shell_replaces.show ++ ", kept=" ++ content_kept.show ++ ", exiting=" ++ exiting_ok.show ++ ", unmounted=" ++ unmounted_ok.show,
    passed)
