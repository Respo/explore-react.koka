module demo/layout

import demo/model
import demo/tests/support
import demo/routebar
import demo/showcase
import demo/templates/crud
import demo/templates/wizard
import demo/todo/view
import demo/todo/viewmodel
import demo/lab/view
import demo/testspanel
import library/route
import ui/overlay
import ui/theme
import explore/react

fun render_page_body(item : model, results : list<test_result>) : <current_theme,current_density,hook_scope,hook_state,local_state_read,local_state_write,hook_effects,listener_registry<app_event_effect>,portal,div> vnode
  val r = item.route_name
  val section_name = route_section(r)
  if section_name == "components" then
    components_page(item, results)
  else if section_name == "effects" then
    effects_showcase_page(item, results)
  else if r == "template-crud" then
    crud_template_page(item)
  else if r == "template-wizard" then
    wizard_template_page()
  else if r == "todo" then
    todo_panel(todo_panel_state_of(item))
  else if route_is_lab(r) then
    lab_panel(item)
  else if r == "checks" then
    tests_panel(results, recent_actions = item.recent_actions)
  else
    home_page(item, results)

pub fun render_layout(item : model, results : list<test_result>) : app_view vnode
  with_theme(parse_theme_mode(item.theme_name)) {
    with_density(parse_density_mode(item.density_name)) {
      val section_name = route_section(item.route_name)
      val has_sidebar = section_name == "components" || section_name == "effects" || section_name == "templates"
      val content =
        if has_sidebar then
          div([
            site_sidebar(item.route_name),
            main_el([render_page_body(item, results)], class = "site-main"),
          ], class = "site-docs-layout")
        else
          main_el([render_page_body(item, results)], class = "site-container")
      val toast_items = map(item.toasts, fn(t) Toast_item(toast_notice/id(t), t.title, t.message, t.tone, t.closing))
      div([
        site_header(item),
        content,
        footer([
          p("koka-respo · Experimental React architecture built with Koka algebraic effects (ctl, effect val, portal, row polymorphism).", class = "site-footer-text"),
        ], class = "site-footer"),
        ui_toast_stack(toast_items, on_dismiss = fn(tid) dismiss_toast(tid), on_remove = fn(tid) remove_toast(tid)),
      ], key = "app", class = surface_classes("site-shell"))
    }
  }
