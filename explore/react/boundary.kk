module explore/react/boundary

import explore/react/core

// Algebraic control-flow boundaries using Koka's non-resuming `ctl` operations.
// Unlike tail-resumptive Reader/State effects, `suspense` and `render_error`
// abort the active subtree directly to the nearest enclosing boundary while
// `finally` keeps hook scopes consistent.

pub struct suspend_request(resource_kind : string, resource_key : string, label : string)

pub effect suspense
  ctl suspend(request : suspend_request) : a

pub fun suspense_with<e::E>(
  fallback : (suspend_request) -> e vnode,
  render : () -> <suspense|e> vnode
) : e vnode
  with ctl suspend(req) fallback(req)
  render()

pub fun suspense<e::E>(
  fallback : vnode,
  render : () -> <suspense|e> vnode
) : e vnode
  suspense_with(fn(_req) fallback, render)

pub fun await_maybe<a,e::E>(
  kind : string,
  key : string,
  label : string,
  value : maybe<a>
) : <suspense|e> a
  match value
    Just(v) -> v
    Nothing -> suspend(Suspend_request(kind, key, label))

pub fun await_resource<a,e::E>(
  kind : string,
  key : string,
  label : string,
  ready : bool,
  value : a
) : <suspense|e> a
  if ready then value else suspend(Suspend_request(kind, key, label))

// Stale-while-revalidate boundary: when a previous render is available,
// keep showing it on suspension instead of collapsing back to a skeleton.
pub fun transition_suspense<e::E>(
  stale : maybe<vnode>,
  fallback : (suspend_request) -> e vnode,
  render : () -> <suspense|e> vnode
) : e vnode
  with ctl suspend(req)
    match stale
      Just(previous) -> previous
      Nothing -> fallback(req)
  render()

pub fun collect_suspensions<a,e::E>(
  fallback : (suspend_request) -> e a,
  render : () -> <suspense|e> a
) : e (a, list<suspend_request>)
  var requests := Nil
  with return(result) (result, reverse(requests))
  with ctl suspend(req) {
    requests := Cons(req, requests)
    fallback(req)
  }
  render()

pub struct render_failure(code : string, message : string, source : string)

pub effect render_error
  ctl fail_render(failure : render_failure) : a

pub fun error_boundary<e::E>(
  fallback : (render_failure) -> e vnode,
  render : () -> <render_error|e> vnode
) : e vnode
  with ctl fail_render(err) fallback(err)
  render()

pub fun guard_render<e::E>(
  condition : bool,
  code : string,
  message : string,
  source : string = ""
) : <render_error|e> ()
  if condition then () else fail_render(Render_failure(code, message, source))

pub fun unwrap_render<a,e::E>(
  value : maybe<a>,
  code : string,
  message : string,
  source : string = ""
) : <render_error|e> a
  match value
    Just(v) -> v
    Nothing -> fail_render(Render_failure(code, message, source))

// ---------- Algebraic Portals (React Portal equivalent) ----------
// Any deeply nested component can emit overlays, drawers, popovers, or toasts
// into the `portal` effect without worrying about ancestor `overflow: hidden`
// or z-index stacking contexts. `portal_host` collects them in emission order
// and mounts them under `.portal-root` at the app root while inheriting theme
// and density CSS custom properties.

pub type portal_layer
  Portal_popover
  Portal_modal
  Portal_drawer
  Portal_toast

pub struct portal_entry(id : string, layer : portal_layer, node : vnode)

pub effect portal
  fun emit_portal(entry : portal_entry) : ()

pub fun create_portal(id : string, layer : portal_layer, node : vnode) : <portal,div> vnode
  emit_portal(Portal_entry(id, layer, node))
  empty()

pub fun collect_portals<a,e::E>(action : () -> <portal,div|e> a) : <div|e> (a, list<portal_entry>)
  var entries := Nil
  with return(result) (result, reverse(entries))
  with fun emit_portal(entry) entries := Cons(entry, entries)
  action()

pub fun discard_portals<a,e::E>(action : () -> <portal,div|e> a) : <div|e> a
  with fun emit_portal(_entry) ()
  action()

// Buffers emitted portals and forwards them to the enclosing `portal` effect
// only if `render()` completes normally. If `render()` aborts through `ctl`
// (`suspense` or `error_boundary`), buffered portals are discarded cleanly so
// no ghost modal leaks onto the screen.
pub fun isolate_portals<e::E>(render : () -> <portal,div|e> vnode) : <portal,div|e> vnode
  var buffered := Nil
  val result = {
    with fun emit_portal(entry) buffered := Cons(entry, buffered)
    render()
  }
  foreach(reverse(buffered), fn(entry) emit_portal(entry))
  result

fun is_toast_layer(layer : portal_layer) : bool
  match layer
    Portal_toast -> True
    _ -> False

fun wrap_portal_entry(entry : portal_entry) : vnode
  val layer_name = match entry.layer
    Portal_popover -> "popover"
    Portal_modal -> "modal"
    Portal_drawer -> "drawer"
    Portal_toast -> "toast"
  div([entry.node], key = "portal-" ++ entry.id, class = "portal-entry portal-entry-" ++ layer_name)

pub fun portal_host<e::E>(render : () -> <portal,div|e> vnode) : <div|e> vnode
  val (root_node, entries) = collect_portals(render)
  val overlays = filter(entries, fn(item) not(is_toast_layer(item.layer)))
  val toasts = filter(entries, fn(item) is_toast_layer(item.layer))
  val portal_root = div([
    div(map(overlays, wrap_portal_entry), key = "__portal_overlays", class = "portal-layer-overlays"),
    div(map(toasts, wrap_portal_entry), key = "__portal_toasts", class = "portal-layer-toasts"),
  ], key = "__portal_root", class = "portal-root")
  root_node(children = append(vnode/children(root_node), [portal_root]))

// ---------- Declarative Keymap Stack (`keymap` effect) ----------
// Components declare keyboard shortcuts (e.g. "Escape", "Alt+k") during render.
// Later entries take precedence (LIFO), so nested overlays override outer ones
// without hardcoding DOM selectors in the JS host.

pub struct shortcut_entry(id : string, key_name : string, payload : string)

pub effect keymap
  fun register_shortcut(entry : shortcut_entry) : ()

pub fun on_shortcut(id : string, key_name : string, action_listener : listener) : <keymap> ()
  register_shortcut(Shortcut_entry(id, key_name, listener/payload(action_listener)))

pub fun collect_shortcuts<a,e::E>(action : () -> <keymap|e> a) : e (a, list<shortcut_entry>)
  var entries := Nil
  with return(result) (result, reverse(entries))
  with fun register_shortcut(entry) entries := Cons(entry, entries)
  action()

// Buffers shortcut registrations and forwards them to the enclosing `keymap`
// only if `render()` completes normally. If `render()` aborts through `ctl`
// (`suspense` or `error_boundary`), buffered shortcuts are discarded cleanly.
pub fun isolate_shortcuts<e::E>(render : () -> <keymap,div|e> vnode) : <keymap,div|e> vnode
  var buffered := Nil
  val result = {
    with override
      fun register_shortcut(entry) buffered := Cons(entry, buffered)
    render()
  }
  foreach(reverse(buffered), fn(entry) register_shortcut(entry))
  result

pub fun keymap_host<e::E>(render : () -> <keymap,div|e> vnode) : <div|e> vnode
  val (root_node, shortcuts) = collect_shortcuts(render)
  if is-empty(shortcuts) then root_node
  else {
    val shortcut_nodes = map(shortcuts, fn(s) {
      el("span", "shortcut-" ++ s.id, [
        class_attr("k-empty"),
        text_attr("data-k-shortcut-key", s.key_name),
        text_attr("data-k-shortcut-payload", s.payload),
      ], Nil, "", Nil)
    })
    val host_el = div(shortcut_nodes, key = "__keymap_host", class = "k-empty")
    val tag_name = vnode/tag(root_node)
    if tag_name == "input" || tag_name == "textarea" then
      div([root_node, host_el], key = "__keymap_root", class = "keymap-root")
    else
      root_node(children = append(vnode/children(root_node), [host_el]))
  }
