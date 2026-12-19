module examples/algebraic_effects/main

import explore/react
import explore/react/renderer
import ui/theme

fun render_card(title : string, ready : bool, fail : bool) : <current_theme,div> vnode
  val theme_label = theme_name(current_theme)
  error_boundary(fn(err) div([p("Error [" ++ err.code ++ "]: " ++ err.message, class = "error")], class = "card")) {
    guard_render(not(fail), code = "E_CARD", message = title ++ " failed to render", source = title)
    suspense_with(fn(req) div([p("Loading " ++ req.resource_kind ++ ": " ++ req.resource_key)], class = "skeleton")) {
      val body = await_resource("card", title, "Loading content", ready, "Ready in theme=" ++ theme_label)
      div([strong(title), p(body)], class = "card")
    }
  }

fun main() : io ()
  with_theme(Theme_light) {
    val ok_node = render_card("Overview", ready = True, fail = False)
    val loading_node = render_card("Analytics", ready = False, fail = False)
    val failed_node = render_card("Billing", ready = True, fail = True)
    val slate_override = with_theme(Theme_slate) {
      render_card("Dark Widget", ready = True, fail = False)
    }
    println("OK: " ++ render_node("0", ok_node))
    println("Suspended: " ++ render_node("1", loading_node))
    println("ErrorBoundary: " ++ render_node("2", failed_node))
    println("ContextOverride: " ++ render_node("3", slate_override))
  }
