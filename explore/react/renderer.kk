module explore/react/renderer

import runtime/dom
import explore/react/core

fun attr_eq(left : attr, right : attr) : bool
  attr/name(left) == attr/name(right) && attr/value(left) == attr/value(right)

fun listener_eq(left : listener, right : listener) : bool
  dom_event_kind_name(listener/kind(left)) == dom_event_kind_name(listener/kind(right)) && listener/payload(left) == listener/payload(right)

fun find_attr(attrs : list<attr>, target_name : string) : <div> maybe<attr>
  match attrs
    Nil -> Nothing
    Cons(item, rest) -> if attr/name(item) == target_name then Just(item) else find_attr(rest, target_name)

fun attrs_eq(left : list<attr>, right : list<attr>) : <div> bool
  match left
    Nil ->
      match right
        Nil -> True
        _ -> False
    Cons(lx, lxs) ->
      match right
        Cons(rx, rxs) -> attr_eq(lx, rx) && attrs_eq(lxs, rxs)
        _ -> False

fun listeners_eq(left : list<listener>, right : list<listener>) : <div> bool
  match left
    Nil ->
      match right
        Nil -> True
        _ -> False
    Cons(lx, lxs) ->
      match right
        Cons(rx, rxs) -> listener_eq(lx, rx) && listeners_eq(lxs, rxs)
        _ -> False

fun child_keys_eq(left : list<vnode>, right : list<vnode>) : <div> bool
  match left
    Nil ->
      match right
        Nil -> True
        _ -> False
    Cons(lx, lxs) ->
      match right
        Cons(rx, rxs) -> vnode/key(lx) == vnode/key(rx) && child_keys_eq(lxs, rxs)
        _ -> False

fun join_path(path : string, index : int) : string
  path ++ "." ++ index.show

fun render_attrs(attrs : list<attr>) : <div> string
  match attrs
    Nil -> ""
    Cons(item, rest) -> " " ++ attr/name(item) ++ "=\"" ++ html_escape(attr/value(item)) ++ "\"" ++ render_attrs(rest)

fun render_listeners(listeners : list<listener>) : <div> string
  match listeners
    Nil -> ""
    Cons(item, rest) ->
      match listener/kind(item)
        Click_event -> " data-k-click=\"" ++ html_escape(listener/payload(item)) ++ "\"" ++ render_listeners(rest)
        Input_event -> " data-k-input=\"" ++ html_escape(listener/payload(item)) ++ "\"" ++ render_listeners(rest)
        Enter_event -> " data-k-enter=\"" ++ html_escape(listener/payload(item)) ++ "\"" ++ render_listeners(rest)

fun render_children(path : string, index : int, children : list<vnode>) : <div> string
  match children
    Nil -> ""
    Cons(child, rest) -> render_node(join_path(path, index), child) ++ render_children(path, index + 1, rest)

fun render_attrs_excluding(attrs : list<attr>, excluded_name : string) : <div> string
  match attrs
    Nil -> ""
    Cons(item, rest) ->
      if attr/name(item) == excluded_name then render_attrs_excluding(rest, excluded_name)
      else " " ++ attr/name(item) ++ "=\"" ++ html_escape(attr/value(item)) ++ "\"" ++ render_attrs_excluding(rest, excluded_name)

fun has_direct_table_rows(parent_tag : string, prev_children : list<vnode>, next_children : list<vnode>) : <div> bool
  if parent_tag != "table" then False
  else any(prev_children, fn(c) vnode/tag(c) == "tr") || any(next_children, fn(c) vnode/tag(c) == "tr")

// Render a VDOM subtree into deterministic HTML so that tests and patching stay stable.
pub fun render_node(path : string, node : vnode) : <div> string
  val path_attr = Attr("data-kpath", path)
  val tag_name = vnode/tag(node)
  if tag_name == "input" then
    "<input" ++ render_attrs(Cons(path_attr, vnode/attrs(node))) ++ render_listeners(vnode/listeners(node)) ++ " />"
  else if tag_name == "textarea" then
    val initial_value = match find_attr(vnode/attrs(node), "value")
      Just(found) -> attr/value(found)
      Nothing -> vnode/text(node)
    "<textarea" ++ render_attrs_excluding(Cons(path_attr, vnode/attrs(node)), "value") ++ render_listeners(vnode/listeners(node)) ++ ">" ++ html_escape(initial_value) ++ "</textarea>"
  else
    val open_tag = "<" ++ tag_name ++ render_attrs(Cons(path_attr, vnode/attrs(node))) ++ render_listeners(vnode/listeners(node))
    open_tag ++ ">" ++ html_escape(vnode/text(node)) ++ render_children(path, 0, vnode/children(node)) ++ "</" ++ tag_name ++ ">"

fun replace_patch(path : string, node : vnode) : <div> list<patch>
  [Patch(path, "replace", "", "", render_node(path, node))]

fun set_attr_patch(path : string, name : string, value : string) : list<patch>
  [Patch(path, "set-attr", name, value, "")]

fun clear_attr_patch(path : string, name : string) : list<patch>
  [Patch(path, "clear-attr", name, "", "")]

fun set_text_patch(path : string, text : string) : list<patch>
  [Patch(path, "set-text", "", text, "")]

fun listener_to_attr(item : listener) : attr
  match listener/kind(item)
    Click_event -> Attr("data-k-click", listener/payload(item))
    Input_event -> Attr("data-k-input", listener/payload(item))
    Enter_event -> Attr("data-k-enter", listener/payload(item))

fun first_per_name(attrs : list<attr>) : <div> list<attr>
  match attrs
    Nil -> Nil
    Cons(item, rest) -> Cons(item, first_per_name(filter(rest, fn(a) attr/name(a) != attr/name(item))))

fun node_all_attrs(node : vnode) : <div> list<attr>
  first_per_name(vnode/attrs(node) ++ map(vnode/listeners(node), listener_to_attr))

fun sync_children_patch(path : string, plan : string, html : string) : list<patch>
  [Patch(path, "sync-children", "", plan, html)]

fun has_key_in(items : list<string>, target : string) : <div> bool
  match items
    Nil -> False
    Cons(head, rest) -> if head == target then True else has_key_in(rest, target)

fun all_unique_non_empty_keys(nodes : list<vnode>, seen : list<string> = Nil) : <div> bool
  match nodes
    Nil -> True
    Cons(node, rest) ->
      val k = vnode/key(node)
      if k == "" || has_key_in(seen, k) then False
      else all_unique_non_empty_keys(rest, Cons(k, seen))

fun find_indexed_by_key(nodes : list<vnode>, target_key : string, index : int = 0) : <div> maybe<(int, vnode)>
  match nodes
    Nil -> Nothing
    Cons(node, rest) ->
      if vnode/key(node) == target_key then Just((index, node))
      else find_indexed_by_key(rest, target_key, index + 1)

fun join_plan_tokens(tokens : list<string>) : <div> string
  match tokens
    Nil -> ""
    Cons(only, Nil) -> only
    Cons(head, rest) -> head ++ "," ++ join_plan_tokens(rest)

fun build_child_sync(path : string, prev_children : list<vnode>, next_children : list<vnode>, next_index : int = 0) : <div> (list<string>, string, list<patch>)
  match next_children
    Nil -> (Nil, "", Nil)
    Cons(next_child, rest) ->
      val child_path = join_path(path, next_index)
      val (token, node_html, child_patches) = match find_indexed_by_key(prev_children, vnode/key(next_child))
        Just((old_idx, old_child)) -> (old_idx.show, "", diff_node(child_path, old_child, next_child))
        Nothing -> ("new", render_node(child_path, next_child), Nil)
      val (rest_tokens, rest_html, rest_patches) = build_child_sync(path, prev_children, rest, next_index + 1)
      (Cons(token, rest_tokens), node_html ++ rest_html, append_patches(child_patches, rest_patches))

fun append_patches(left : list<patch>, right : list<patch>) : <div> list<patch>
  match left
    Nil -> right
    Cons(item, rest) -> Cons(item, append_patches(rest, right))

fun diff_set_attr_patches(path : string, previous : list<attr>, next : list<attr>) : <div> list<patch>
  match next
    Nil -> Nil
    Cons(item, rest) ->
      val tail = diff_set_attr_patches(path, previous, rest)
      match find_attr(previous, attr/name(item))
        Just(found) -> if attr/value(found) == attr/value(item) then tail else append_patches(set_attr_patch(path, attr/name(item), attr/value(item)), tail)
        Nothing -> append_patches(set_attr_patch(path, attr/name(item), attr/value(item)), tail)

fun diff_clear_attr_patches(path : string, previous : list<attr>, next : list<attr>) : <div> list<patch>
  match previous
    Nil -> Nil
    Cons(item, rest) ->
      val tail = diff_clear_attr_patches(path, rest, next)
      match find_attr(next, attr/name(item))
        Just(_) -> tail
        Nothing -> append_patches(clear_attr_patch(path, attr/name(item)), tail)

fun diff_attr_patches(path : string, previous : list<attr>, next : list<attr>) : <div> list<patch>
  append_patches(diff_set_attr_patches(path, previous, next), diff_clear_attr_patches(path, previous, next))

fun diff_children(path : string, index : int, left : list<vnode>, right : list<vnode>) : <div> list<patch>
  match left
    Nil -> Nil
    Cons(lx, lxs) ->
      match right
        Cons(rx, rxs) -> append_patches(diff_node(join_path(path, index), lx, rx), diff_children(path, index + 1, lxs, rxs))
        _ -> Nil

// The initial diff strategy is intentionally small: if tags/keys/attrs/listeners/text differ,
// replace that subtree. This keeps the core readable before pursuing finer-grained patches.
pub fun diff_node(path : string, previous : vnode, next : vnode) : <div> list<patch>
  if vnode/tag(previous) != vnode/tag(next) then replace_patch(path, next)
  else if vnode/key(previous) != vnode/key(next) then replace_patch(path, next)
  else {
    val attr_patches = diff_attr_patches(path, node_all_attrs(previous), node_all_attrs(next))
    val prev_children = vnode/children(previous)
    val next_children = vnode/children(next)
    if vnode/text(previous) != vnode/text(next) then
      if is-empty(prev_children) && is-empty(next_children) && vnode/tag(next) != "textarea" then
        append_patches(attr_patches, set_text_patch(path, vnode/text(next)))
      else
        replace_patch(path, next)
    else if not(child_keys_eq(prev_children, next_children)) then
      if all_unique_non_empty_keys(prev_children) && all_unique_non_empty_keys(next_children) && not(has_direct_table_rows(vnode/tag(previous), prev_children, next_children)) then
        val (tokens, new_html, child_patches) = build_child_sync(path, prev_children, next_children)
        append_patches(
          attr_patches,
          append_patches(sync_children_patch(path, join_plan_tokens(tokens), new_html), child_patches))
      else
        replace_patch(path, next)
    else
      append_patches(attr_patches, diff_children(path, 0, prev_children, next_children))
  }

// Apply previously computed patches through the DOM bridge. The browser remains the only imperative surface.
pub fun apply_patches(root_id : string, patches : list<patch>) : <div,io> ()
  match patches
    Nil -> ()
    Cons(item, rest) ->
      if patch/kind(item) == "replace" then
        patch_html(root_id, patch/path(item), patch/html(item))
      else if patch/kind(item) == "set-attr" then
        patch_attr(root_id, patch/path(item), patch/name(item), patch/value(item))
      else if patch/kind(item) == "clear-attr" then
        clear_attr(root_id, patch/path(item), patch/name(item))
      else if patch/kind(item) == "set-text" then
        patch_text(root_id, patch/path(item), patch/value(item))
      else if patch/kind(item) == "sync-children" then
        sync_children(root_id, patch/path(item), patch/value(item), patch/html(item))
      else
        ()
      apply_patches(root_id, rest)
