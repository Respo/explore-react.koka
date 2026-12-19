module ui/components

import explore/react

// Pure, owner-free reusable UI components inspired by Ant Design.
// Every stateful widget is polymorphic over `e` (`: react<e> vnode`) so it
// drops into any application without adapters or global model coupling.

fun no_ui_click() : listener
  click_listener("")

pub fun ui_button(
  label : string,
  variant : string = "default",
  size : string = "md",
  class : string = "",
  key : string = "",
  click : listener = no_ui_click()
) : vnode
  val size_class = if size == "sm" then " ui-btn-sm" else if size == "lg" then " ui-btn-lg" else ""
  val extra = if class == "" then "" else " " ++ class
  button(label, key = key, class = "ui-btn ui-btn-" ++ variant ++ size_class ++ extra, click = click)

pub fun ui_tag(label : string, tone : string = "neutral", key : string = "") : vnode
  span(label, key = key, class = "ui-tag ui-tag-" ++ tone)

pub fun ui_alert(
  title : string,
  message : string,
  tone : string = "info",
  action : vnode = empty(),
  key : string = ""
) : vnode
  div([
    div([
      strong(title, class = "ui-alert-title"),
      p(message, class = "ui-alert-message"),
    ], class = "ui-alert-body"),
    div([action], class = "ui-alert-action"),
  ], key = key, class = "ui-alert ui-alert-" ++ tone)

pub fun ui_card(
  title : string,
  children : list<vnode>,
  subtitle : string = "",
  extra : vnode = empty(),
  key : string = "",
  class : string = ""
) : vnode
  val cls = if class == "" then "ui-card" else "ui-card " ++ class
  val head_left = if subtitle == "" then
      div([h3(title, class = "ui-card-title")], class = "ui-card-head-main")
    else
      div([
        h3(title, class = "ui-card-title"),
        p(subtitle, class = "ui-card-subtitle"),
      ], class = "ui-card-head-main")
  article([
    div([
      head_left,
      div([extra], class = "ui-card-extra"),
    ], class = "ui-card-head"),
    div(children, class = "ui-card-body"),
  ], key = key, class = cls)

pub fun ui_stat(label : string, value : string, hint : string = "", tone : string = "default", key : string = "") : vnode
  div([
    span(label, class = "ui-stat-label"),
    strong(value, class = "ui-stat-value ui-stat-" ++ tone),
    if hint == "" then empty() else span(hint, class = "ui-stat-hint"),
  ], key = key, class = "ui-stat")

pub fun ui_skeleton(title : string, note : string, key : string = "") : vnode
  div([
    strong(title, class = "ui-skeleton-title"),
    p(note, class = "ui-skeleton-note"),
    div([
      span("", class = "ui-skeleton-bar ui-skeleton-wide"),
      span("", class = "ui-skeleton-bar ui-skeleton-mid"),
      span("", class = "ui-skeleton-bar ui-skeleton-short"),
    ], class = "ui-skeleton-lines"),
  ], key = key, class = "ui-skeleton")

pub fun ui_empty_state(title : string, note : string, action : vnode = empty(), key : string = "") : vnode
  div([
    span("∅", class = "ui-empty-glyph"),
    strong(title, class = "ui-empty-title"),
    p(note, class = "ui-empty-note"),
    action,
  ], key = key, class = "ui-empty-state")

pub fun ui_code_block(code : string, key : string = "") : vnode
  pre(code, key = key, class = "ui-code-block")

// Ant Design-style CodeBox: interactive preview + description + collapsible Koka source.
pub fun ui_demo_box<e::E>(
  id : string,
  title : string,
  description : string,
  code : string,
  preview : vnode
) : react<e> vnode
  component("demo-box", id) {
    val (expanded, set_expanded) = use_local("code-open", False)
    article([
      div([preview], class = "demo-box-preview"),
      div([
        div([
          strong(title, class = "demo-box-title"),
          p(description, class = "demo-box-desc"),
        ], class = "demo-box-meta"),
        div([
          ui_button(
            if expanded then "Hide Code" else "</> Code",
            variant = if expanded then "primary" else "text",
            size = "sm",
            click = on_click("toggle-code") { set_expanded(not(expanded)) }),
        ], class = "demo-box-actions"),
      ], class = "demo-box-bar"),
      if expanded then div([ui_code_block(code, key = id ++ "-code")], class = "demo-box-code") else empty(),
    ], key = "demo-box-" ++ id, class = "demo-box")
  }

pub struct tab_item(id : string, label : string, content : vnode)

pub fun ui_tabs<e::E>(tabs_id : string, items : list<tab_item>, default_id : string = "") : react<e> vnode
  component("ui-tabs", tabs_id) {
    val initial_id = match items
      Cons(first, _) -> if default_id == "" then tab_item/id(first) else default_id
      Nil -> ""
    val (active_id, set_active) = use_local("active-tab", initial_id)
    val selected = match find(items, fn(item) tab_item/id(item) == active_id)
      Just(found) -> Just(found)
      Nothing -> match items
        Cons(first, _) -> Just(first)
        Nil -> Nothing
    val current_id = match selected
      Just(item) -> tab_item/id(item)
      Nothing -> ""
    div([
      div(
        map(items, fn(item) {
          val tid = tab_item/id(item)
          val is_active = tid == current_id
          button(
            item.label,
            key = "tab-btn-" ++ tid,
            class = if is_active then "ui-tab ui-tab-active" else "ui-tab",
            click = on_click("tab-" ++ tid) { set_active(tid) })
        }),
        class = "ui-tabs-bar"),
      div(
        [match selected { Just(item) -> item.content; Nothing -> empty() }],
        class = "ui-tabs-panel"),
    ], key = "ui-tabs-" ++ tabs_id, class = "ui-tabs")
  }

pub struct accordion_item(id : string, title : string, body : string)

pub fun ui_accordion<e::E>(acc_id : string, items : list<accordion_item>) : react<e> vnode
  component("ui-accordion", acc_id) {
    val (open_id, set_open_id) = use_local("open-item", match items { Cons(first, _) -> accordion_item/id(first); Nil -> "" })
    div(
      map(items, fn(item) {
        val aid = accordion_item/id(item)
        val is_open = aid == open_id
        div([
          button(
            (if is_open then "▾ " else "▸ ") ++ item.title,
            key = "acc-btn-" ++ aid,
            class = if is_open then "ui-acc-head ui-acc-head-open" else "ui-acc-head",
            click = on_click("acc-" ++ aid) { set_open_id(if is_open then "" else aid) }),
          if is_open then p(item.body, class = "ui-acc-body") else empty(),
        ], key = "acc-" ++ aid, class = "ui-acc-item")
      }),
      key = "ui-accordion-" ++ acc_id,
      class = "ui-accordion")
  }

pub fun ui_counter_widget<e::E>(id : string, label : string, initial : int = 0) : react<e> vnode
  component("ui-counter", id) {
    val (count, set_count) = use_local("count", initial)
    div([
      span(label, class = "ui-counter-label"),
      div([
        ui_button("-", size = "sm", click = on_click("dec") { set_count(count - 1) }),
        strong(count.show, class = "ui-counter-value"),
        ui_button("+", variant = "primary", size = "sm", click = on_click("inc") { set_count(count + 1) }),
        ui_button("Reset", variant = "text", size = "sm", click = on_click("reset") { set_count(initial) }),
      ], class = "ui-counter-controls"),
    ], key = "ui-counter-" ++ id, class = "ui-counter")
  }

pub fun ui_divider(label : string = "", key : string = "") : vnode
  if label == "" then
    hr(key = key, class = "ui-divider")
  else
    div([
      span("", class = "ui-divider-line"),
      span(label, class = "ui-divider-label"),
      span("", class = "ui-divider-line"),
    ], key = key, class = "ui-divider-labeled")

pub fun ui_badge(label : string, count : int, tone : string = "blue", key : string = "") : vnode
  val count_node : vnode =
    if count <= 0 then empty()
    else span(if count > 99 then "99+" else count.show, class = "ui-badge-pill ui-badge-" ++ tone)
  div([
    span(label, class = "ui-badge-label"),
    count_node,
  ], key = key, class = "ui-badge")

pub fun ui_progress(percent : int, label : string = "", tone : string = "blue", key : string = "") : vnode
  val clamped = if percent < 0 then 0 else if percent > 100 then 100 else percent
  val head = if label == "" then
      div([span(clamped.show ++ "%", class = "ui-progress-pct")], class = "ui-progress-head")
    else
      div([
        span(label, class = "ui-progress-label"),
        span(clamped.show ++ "%", class = "ui-progress-pct"),
      ], class = "ui-progress-head")
  div([
    head,
    div([
      span("", class = "ui-progress-fill ui-progress-" ++ tone, extra_attrs = [text_attr("style", "width:" ++ clamped.show ++ "%")]),
    ], class = "ui-progress-track"),
  ], key = key, class = "ui-progress")

pub struct desc_item(label : string, value : string)

pub fun ui_descriptions(items : list<desc_item>, columns : int = 2, key : string = "") : vnode
  val col_class = if columns >= 3 then "ui-desc-grid ui-desc-3" else if columns == 1 then "ui-desc-grid ui-desc-1" else "ui-desc-grid ui-desc-2"
  div(
    map-indexed(items, fn(index, item) {
      div([
        span(item.label, class = "ui-desc-label"),
        strong(item.value, class = "ui-desc-value"),
      ], key = "desc-" ++ index.show, class = "ui-desc-cell")
    }),
    key = key,
    class = col_class)

pub fun ui_result(
  status : string,
  title : string,
  subtitle : string,
  extra : vnode = empty(),
  key : string = ""
) : vnode
  val icon =
    if status == "success" then "✓"
    else if status == "error" then "✕"
    else if status == "warning" then "!"
    else "i"
  div([
    div([span(icon, class = "ui-result-glyph")], class = "ui-result-icon ui-result-" ++ status),
    h3(title, class = "ui-result-title"),
    p(subtitle, class = "ui-result-subtitle"),
    div([extra], class = "ui-result-extra"),
  ], key = key, class = "ui-result")
