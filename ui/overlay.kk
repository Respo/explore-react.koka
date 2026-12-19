module ui/overlay

import explore/react

// Portal-powered Ant Design-inspired overlay components with declarative
// enter/exit animations driven by `use_presence`, `state_resource`, and
// cancellable `dom_fx` timers (no imperative `cloneNode` hacks).
//
// `ui_modal` and `ui_drawer` accept `body : () -> react<e> list<vnode>` so
// each overlay emits its OWN portal BEFORE evaluating its body — guaranteeing
// that nested portals always stack strictly ABOVE their parent and LIFO
// `Escape` dismissal closes the topmost active layer first.

fun exit_inert_attrs(is_exiting : bool) : list<attr>
  if is_exiting then [text_attr("inert", "")] else Nil

fun dialog_title_id(tag_prefix : string) : <hook_scope> string
  tag_prefix ++ "-" ++ current_hook_scope_name().replace-all("/", "-")

pub fun ui_modal<e::E>(
  modal_id : string,
  open : bool,
  title : string,
  body : () -> react<e> list<vnode>,
  subtitle : string = "",
  on_close : () -> react_event<e> (),
  on_exited : () -> react_event<e> () = fn() (),
  footer : list<vnode> = Nil
) : react<e> vnode
  component("ui-modal", modal_id) {
    val presence = use_presence(open, duration_ms = 220, on_exited = on_exited)
    if not(presence.mounted) then empty()
    else {
      val title_id = dialog_title_id("modal-title")
      val (body_nodes, nested_portals) = collect_portals(body)
      val close_listener = on_click("close") { if open then on_close() else () }
      val close_id = listener/payload(close_listener)
      val is_exiting = presence_is_exiting(presence.phase)
      val shell_flag = if is_exiting then "exiting" else "true"
      val anim_cls = presence_class(presence.phase)
      val backdrop = el(
        "div",
        "modal-backdrop-" ++ modal_id,
        [class_attr("dialog-backdrop"), text_attr("aria-hidden", "true")],
        [close_listener],
        "",
        Nil)
      val head = div([
        div([
          strong(title, id = title_id, class = "ui-modal-title"),
          if subtitle == "" then empty() else p(subtitle, class = "ui-modal-subtitle"),
        ], class = "stack"),
        button("×", key = "modal-x-" ++ modal_id, class = "ui-btn ui-btn-text ui-btn-sm ui-close-x", extra_attrs = [text_attr("aria-label", "Close")], click = close_listener),
      ], class = "dialog-header")
      val foot_node : vnode = if is-empty(footer) then empty() else div(footer, class = "button-row dialog-actions")
      val card = article([
        head,
        div(body_nodes, class = "dialog-panel-body"),
        foot_node,
      ],
      key = "modal-card-" ++ modal_id,
      class = "dialog-overlay-card ui-modal-card",
      extra_attrs = [
        text_attr("role", "dialog"),
        text_attr("aria-modal", "true"),
        text_attr("aria-labelledby", title_id),
        text_attr("tabindex", "-1"),
      ])
      val shell = section([
        backdrop,
        card,
      ],
      key = "modal-shell-" ++ modal_id,
      extra_attrs = [
        class_attr("dialog-overlay-shell dialog-overlay-center ui-modal-shell " ++ anim_cls),
        text_attr("data-k-dialog-shell", shell_flag),
        text_attr("data-k-dialog-surface", "modal"),
        text_attr("data-k-dialog-close", close_id),
      ] ++ exit_inert_attrs(is_exiting))
      // Emit parent modal FIRST, then forward nested portals so they paint ON TOP.
      emit_portal(Portal_entry("modal-" ++ modal_id, Portal_modal, shell))
      foreach(nested_portals, fn(entry) emit_portal(entry))
      empty()
    }
  }

pub fun ui_drawer<e::E>(
  drawer_id : string,
  open : bool,
  title : string,
  body : () -> react<e> list<vnode>,
  subtitle : string = "",
  extra : vnode = empty(),
  on_close : () -> react_event<e> (),
  on_exited : () -> react_event<e> () = fn() (),
  footer : list<vnode> = Nil
) : react<e> vnode
  component("ui-drawer", drawer_id) {
    val presence = use_presence(open, duration_ms = 260, on_exited = on_exited)
    if not(presence.mounted) then empty()
    else {
      val title_id = dialog_title_id("drawer-title")
      val (body_nodes, nested_portals) = collect_portals(body)
      val close_listener = on_click("close") { if open then on_close() else () }
      val close_id = listener/payload(close_listener)
      val is_exiting = presence_is_exiting(presence.phase)
      val shell_flag = if is_exiting then "exiting" else "true"
      val anim_cls = presence_class(presence.phase)
      val backdrop = el(
        "div",
        "drawer-backdrop-" ++ drawer_id,
        [class_attr("dialog-backdrop"), text_attr("aria-hidden", "true")],
        [close_listener],
        "",
        Nil)
      val head = div([
        div([
          strong(title, id = title_id, class = "ui-modal-title"),
          if subtitle == "" then empty() else p(subtitle, class = "ui-modal-subtitle"),
        ], class = "stack"),
        div([
          extra,
          button("×", key = "drawer-x-" ++ drawer_id, class = "ui-btn ui-btn-text ui-btn-sm ui-close-x", extra_attrs = [text_attr("aria-label", "Close")], click = close_listener),
        ], class = "button-row"),
      ], class = "dialog-header")
      val foot_node : vnode = if is-empty(footer) then empty() else div(footer, class = "button-row dialog-actions ui-drawer-footer")
      val card = article([
        head,
        div(body_nodes, class = "dialog-panel-body ui-drawer-body"),
        foot_node,
      ],
      key = "drawer-card-" ++ drawer_id,
      class = "dialog-overlay-card drawer-overlay-card ui-drawer-card",
      extra_attrs = [
        text_attr("role", "dialog"),
        text_attr("aria-modal", "true"),
        text_attr("aria-labelledby", title_id),
        text_attr("tabindex", "-1"),
      ])
      val shell = section([
        backdrop,
        card,
      ],
      key = "drawer-shell-" ++ drawer_id,
      extra_attrs = [
        class_attr("dialog-overlay-shell dialog-overlay-drawer ui-drawer-shell " ++ anim_cls),
        text_attr("data-k-dialog-shell", shell_flag),
        text_attr("data-k-dialog-surface", "drawer"),
        text_attr("data-k-dialog-close", close_id),
      ] ++ exit_inert_attrs(is_exiting))
      // Emit parent drawer FIRST, then forward nested portals so they paint ON TOP.
      emit_portal(Portal_entry("drawer-" ++ drawer_id, Portal_drawer, shell))
      foreach(nested_portals, fn(entry) emit_portal(entry))
      empty()
    }
  }

pub fun ui_popconfirm<e::E>(
  pop_id : string,
  trigger_label : string,
  title : string,
  on_confirm : () -> react_event<e> (),
  description : string = "",
  confirm_label : string = "Confirm",
  trigger_variant : string = "danger",
  placement : string = "bottom"
) : react<e> vnode
  component("ui-popconfirm", pop_id) {
    val (is_open, set_open) = use_local("open", False)
    val presence = use_presence(is_open, duration_ms = 170)
    val place_cls = if placement == "top" then " ui-popover-top" else ""
    val is_exiting = presence_is_exiting(presence.phase)
    val bubble : vnode = if not(presence.mounted) then empty() else
      div([
        strong(title, class = "ui-popover-title"),
        if description == "" then empty() else p(description, class = "ui-popover-desc"),
        div([
          button("Cancel", key = "pc-cancel-" ++ pop_id, class = "ui-btn ui-btn-default ui-btn-sm", click = on_click("cancel") { if is_open then set_open(False) else () }),
          button(confirm_label, key = "pc-ok-" ++ pop_id, class = "ui-btn ui-btn-danger ui-btn-sm", click = on_click("confirm") {
            if is_open then {
              set_open(False)
              on_confirm()
            } else ()
          }),
        ], class = "button-row ui-popconfirm-actions"),
      ], key = "pc-card-" ++ pop_id, class = "ui-popover-card ui-popconfirm-card" ++ place_cls ++ " " ++ presence_class(presence.phase), extra_attrs = exit_inert_attrs(is_exiting))
    div([
      button(trigger_label, key = "pc-trig-" ++ pop_id, class = "ui-btn ui-btn-" ++ trigger_variant ++ " ui-btn-sm", click = on_click("toggle") { set_open(not(is_open)) }),
      bubble,
    ], key = "ui-popconfirm-" ++ pop_id, class = "ui-popover-wrap")
  }

pub struct menu_action(id : string, label : string, danger : bool = False)

pub fun ui_dropdown<e::E>(
  drop_id : string,
  trigger_label : string,
  items : list<menu_action>,
  on_select : (string) -> react_event<e> ()
) : react<e> vnode
  component("ui-dropdown", drop_id) {
    val (is_open, set_open) = use_local("open", False)
    val presence = use_presence(is_open, duration_ms = 170)
    val is_exiting = presence_is_exiting(presence.phase)
    val menu : vnode = if not(presence.mounted) then empty() else
      div(
        map(items, fn(item) {
          val aid = menu_action/id(item)
          val cls = if item.danger then "ui-dropdown-item ui-dropdown-danger" else "ui-dropdown-item"
          button(
            item.label,
            key = "dd-item-" ++ aid,
            class = cls,
            click = on_click("pick-" ++ aid) {
              if is_open then {
                set_open(False)
                on_select(aid)
              } else ()
            })
        }),
        key = "dd-menu-" ++ drop_id,
        class = "ui-popover-card ui-dropdown-menu " ++ presence_class(presence.phase),
        extra_attrs = exit_inert_attrs(is_exiting))
    div([
      button(trigger_label ++ (if is_open then "  ▴" else "  ▾"), key = "dd-trig-" ++ drop_id, class = "ui-btn ui-btn-default ui-btn-sm", click = on_click("toggle") { set_open(not(is_open)) }),
      menu,
    ], key = "ui-dropdown-" ++ drop_id, class = "ui-popover-wrap")
  }

pub fun ui_popover<e::E>(
  pop_id : string,
  trigger_label : string,
  title : string,
  body : list<vnode>
) : react<e> vnode
  component("ui-popover", pop_id) {
    val (is_open, set_open) = use_local("open", False)
    val presence = use_presence(is_open, duration_ms = 170)
    val is_exiting = presence_is_exiting(presence.phase)
    val card : vnode = if not(presence.mounted) then empty() else
      div([
        div([
          strong(title, class = "ui-popover-title"),
          button("×", key = "pop-close-" ++ pop_id, class = "ui-btn ui-btn-text ui-btn-sm ui-close-x", extra_attrs = [text_attr("aria-label", "Close")], click = on_click("close") { if is_open then set_open(False) else () }),
        ], class = "ui-popover-head"),
        div(body, class = "stack"),
      ], key = "pop-card-" ++ pop_id, class = "ui-popover-card " ++ presence_class(presence.phase), extra_attrs = exit_inert_attrs(is_exiting))
    div([
      button(trigger_label, key = "pop-trig-" ++ pop_id, class = "ui-btn ui-btn-default ui-btn-sm", click = on_click("toggle") { set_open(not(is_open)) }),
      card,
    ], key = "ui-popover-" ++ pop_id, class = "ui-popover-wrap")
  }

pub struct toast_item(id : int, title : string, message : string, tone : string, closing : bool = False)

fun toast_card_view<e::E>(
  item : toast_item,
  on_dismiss : (int) -> react_event<e> (),
  on_remove : (int) -> react_event<e> ()
) : react<e> vnode
  val tid = toast_item/id(item)
  component("toast-item", tid.show) {
    val presence = use_presence(not(item.closing), duration_ms = 220, on_exited = fn() on_remove(tid))
    val is_exiting = presence_is_exiting(presence.phase)
    if not(presence.mounted) then el("span", "toast-empty-" ++ tid.show, [class_attr("k-empty")], Nil, "", Nil)
    else div([
      div([
        strong(item.title, class = "ui-toast-title"),
        p(item.message, class = "ui-toast-message"),
      ], class = "ui-toast-body"),
      button("×", key = "toast-x-" ++ tid.show, class = "ui-btn ui-btn-text ui-btn-sm ui-close-x", extra_attrs = [text_attr("aria-label", "Dismiss")], click = on_click("dismiss") { if not(item.closing) then on_dismiss(tid) else () }),
    ], key = "toast-" ++ tid.show, class = "ui-toast-item ui-toast-" ++ item.tone ++ " " ++ presence_class(presence.phase), extra_attrs = exit_inert_attrs(is_exiting))
  }

pub fun ui_toast_stack<e::E>(
  items : list<toast_item>,
  on_dismiss : (int) -> react_event<e> (),
  on_remove : (int) -> react_event<e> () = fn(_id) ()
) : react<e> vnode
  if is-empty(items) then empty()
  else component("ui-toasts", "global") {
    val cards = map(items, fn(item) toast_card_view(item, on_dismiss, on_remove))
    create_portal("toast-stack", Portal_toast, div(cards, key = "toast-list", class = "ui-toast-stack"))
  }
