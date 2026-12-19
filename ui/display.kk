module ui/display

import explore/react

// Ant Design-inspired navigation and data display components.

pub fun ui_breadcrumb(items : list<string>, key : string = "") : vnode
  val count = length(items)
  div(
    map-indexed(items, fn(index, label) {
      val is_last = index == count - 1
      val seg = span(label, class = if is_last then "ui-bc-current" else "ui-bc-item")
      if is_last then seg
      else div([seg, span("/", class = "ui-bc-sep")], key = "bc-" ++ index.show, class = "ui-bc-group")
    }),
    key = key,
    class = "ui-breadcrumb")

pub struct step_item(title : string, description : string)

pub fun ui_steps(current : int, items : list<step_item>, key : string = "") : vnode
  div(
    map-indexed(items, fn(index, item) {
      val status =
        if index < current then "done"
        else if index == current then "active"
        else "wait"
      val dot_text = if index < current then "✓" else (index + 1).show
      div([
        span(dot_text, class = "ui-step-dot ui-step-dot-" ++ status),
        div([
          strong(item.title, class = "ui-step-title"),
          if item.description == "" then empty() else span(item.description, class = "ui-step-desc"),
        ], class = "ui-step-meta"),
      ], key = "step-" ++ index.show, class = "ui-step ui-step-" ++ status)
    }),
    key = key,
    class = "ui-steps")

fun build_page_numbers(current : int, total_pages : int) : <div> list<int>
  list(1, total_pages)

pub fun ui_pagination<e::E>(
  pag_id : string,
  current_page : int,
  total_items : int,
  page_size : int,
  on_page : (int) -> react_event<e> ()
) : react<e> vnode
  component("ui-pagination", pag_id) {
    val safe_size = if page_size <= 0 then 1 else page_size
    val total_pages = if total_items <= 0 then 1 else (total_items + safe_size - 1) / safe_size
    val clamped = if current_page < 1 then 1 else if current_page > total_pages then total_pages else current_page
    val prev_target = if clamped > 1 then clamped - 1 else 1
    val next_target = if clamped < total_pages then clamped + 1 else total_pages
    val page_btns = map(build_page_numbers(clamped, total_pages), fn(page_num) {
      val active = page_num == clamped
      button(
        page_num.show,
        key = "page-" ++ page_num.show,
        class = if active then "ui-page-btn ui-page-active" else "ui-page-btn",
        click = on_click("page-" ++ page_num.show) { on_page(page_num) })
    })
    div([
      span(total_items.show ++ " items", class = "ui-page-summary"),
      div(
        [button("‹ Prev", key = "page-prev", class = "ui-page-btn", click = on_click("prev") { on_page(prev_target) })] ++
        page_btns ++
        [button("Next ›", key = "page-next", class = "ui-page-btn", click = on_click("next") { on_page(next_target) })],
        class = "ui-page-controls"),
    ], key = "ui-pagination-" ++ pag_id, class = "ui-pagination")
  }

pub struct timeline_item(time_label : string, title : string, detail : string, tone : string = "blue")

pub fun ui_timeline(items : list<timeline_item>, key : string = "") : vnode
  ul(
    map-indexed(items, fn(index, item) {
      li([
        span("", class = "ui-tl-dot ui-tl-dot-" ++ item.tone),
        div([
          div([
            strong(item.title, class = "ui-tl-title"),
            span(item.time_label, class = "ui-tl-time mono"),
          ], class = "ui-tl-head"),
          if item.detail == "" then empty() else p(item.detail, class = "ui-tl-detail"),
        ], class = "ui-tl-content"),
      ], key = "tl-" ++ index.show, class = "ui-tl-item")
    }),
    key = key,
    class = "ui-timeline")
