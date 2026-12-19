module demo/routebar

import demo/model
import library/route
import ui/components
import ui/theme
import explore/react

fun top_nav_tab(label : string, route_name : string, active : bool) : app_view vnode
  val cls = if active then "site-nav-tab site-nav-tab-active" else "site-nav-tab"
  button(label, key = "nav-" ++ route_name, class = cls, click = on_click("nav-" ++ route_name) { emit_route(route_name) })

pub fun site_header(item : model) : app_view vnode
  val active_section = route_section(item.route_name)
  val is_slate = item.theme_name == "slate"
  val is_compact = item.density_name == "compact"
  header([
    div([
      div([
        span("λ", class = "site-logo-mark"),
        div([
          strong("koka-respo", class = "site-brand-name"),
          span("Algebraic Effects UI", class = "site-brand-sub"),
        ], class = "site-brand-text"),
      ], class = "site-brand"),
      nav([
        top_nav_tab("Home", "overview", active_section == "overview"),
        top_nav_tab("Components", "components-general", active_section == "components"),
        top_nav_tab("Effects", "effects-suspense", active_section == "effects"),
        top_nav_tab("Templates", "todo", active_section == "templates"),
        top_nav_tab("Checks", "checks", active_section == "checks"),
      ], class = "site-nav"),
      div([
        ui_button(
          if is_slate then "☀ Light" else "☾ Slate",
          size = "sm",
          click = on_click("toggle-theme") {
            set_theme_name(if is_slate then "light" else "slate")
          }),
        ui_button(
          if is_compact then "Comfortable" else "Compact",
          size = "sm",
          click = on_click("toggle-density") {
            set_density_name(if is_compact then "comfortable" else "compact")
          }),
      ], class = "site-header-actions"),
    ], class = "site-header-inner"),
  ], key = "site-header", class = "site-header")

fun sidebar_item(label : string, target_route : string, active_route : string, hint : string = "") : app_view vnode
  val is_active = active_route == target_route
  val cls = if is_active then "site-side-link site-side-link-active" else "site-side-link"
  button(
    if hint == "" then label else label ++ "  ·  " ++ hint,
    key = "side-" ++ target_route,
    class = cls,
    click = on_click("side-" ++ target_route) { emit_route(target_route) })

pub fun site_sidebar(active_route : string) : app_view vnode
  val section_name = route_section(active_route)
  val items =
    if section_name == "components" then
      [
        div([strong("Components", class = "site-side-group-title")], class = "site-side-group-head"),
        sidebar_item("General & Layout", "components-general", active_route),
        sidebar_item("Data Entry (Forms)", "components-forms", active_route),
        sidebar_item("Data Display", "components-display", active_route),
        sidebar_item("Stateful Widgets", "components-state", active_route),
        sidebar_item("Portals & Overlays", "components-overlays", active_route),
      ]
    else if section_name == "effects" then
      [
        div([strong("Algebraic Effects", class = "site-side-group-title")], class = "site-side-group-head"),
        sidebar_item("Suspense (ctl)", "effects-suspense", active_route),
        sidebar_item("Error Boundary (ctl)", "effects-error", active_route),
        sidebar_item("Context (effect val)", "effects-context", active_route),
        sidebar_item("Lifecycle (dom_fx)", "effects-lifecycle", active_route),
      ]
    else if section_name == "templates" then
      [
        div([strong("App Templates", class = "site-side-group-title")], class = "site-side-group-head"),
        sidebar_item("Admin CRUD Console", "template-crud", active_route),
        sidebar_item("Deployment Wizard", "template-wizard", active_route),
        sidebar_item("Task Workspace", "todo", active_route),
        sidebar_item("Incident Ops Console", "lab-board", active_route),
        sidebar_item("Async Command Search", "lab-search", active_route),
      ]
    else Nil
  aside(items, key = "site-sidebar-" ++ section_name, class = "site-sidebar")

// Keep legacy export name for tests that call route_bar directly.
pub fun route_bar(item : model) : app_view vnode
  site_header(item)
