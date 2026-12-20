module explore/react/state

import explore/react/action
import explore/react/boundary
import explore/react/core

pub effect local_state_read
  fun use_named_state<a>(entry_slot : state_slot, codec : state_codec<a>, fallback : a) : a

pub effect local_state_write
  fun set_named_state<a>(entry_slot : state_slot, codec : state_codec<a>, value : a) : ()
  fun init_named_state<a>(entry_slot : state_slot, codec : state_codec<a>, initial : a) : a
  fun update_named_state<a>(entry_slot : state_slot, codec : state_codec<a>, fallback : a, update : (a) -> a) : ()
  fun clear_local_state(path : string) : ()

pub effect dom_fx
  fun fx_focus(marker : string) : ()
  fun fx_flash(marker : string, class_name : string) : ()
  fun fx_log(message : string) : ()
  fun fx_schedule_timer(timer_key : string, delay_ms : int, payload : string) : ()
  fun fx_cancel_timer(timer_key : string) : ()

pub effect hook_effects
  fun use_named_effect(effect_slot : state_slot, deps : list<string>, cleanup : () -> <dom_fx,io> (), action : () -> <dom_fx,io> ()) : ()
  fun use_effect(deps : list<string>, cleanup : () -> <dom_fx,io> (), action : () -> <dom_fx,io> ()) : ()

pub effect hook_scope
  fun push_hook_scope(scope_name : string) : ()
  fun push_feature_scope(group_name : string, key_name : string) : ()
  fun visit_component_scope(scope_name : string) : ()
  fun finish_feature_scope() : ()
  fun abort_feature_scope() : ()
  fun mark_feature_aborted() : ()
  fun pop_hook_scope() : ()
  fun current_hook_scope_name() : string
  fun resolve_feature_key(default_key : string) : string
  fun resolve_feature_marker(name : string, default_key : string) : string

pub effect component_runtime
  fun get_component_state_entries() : list<state_entry>
  fun set_component_state_entries(tree : list<state_entry>) : ()

pub effect hook_state
  fun use_state<a>(fallback : a, ?state_codec : state_codec<a>) : a
  fun use_state_pair<a>(fallback : a, ?state_codec : state_codec<a>) : (a, (a) -> <local_state_write,div> ())

pub alias react_event<e::E> = <action_observation,local_state_read,local_state_write,div|e>

pub effect listener_registry<e::E>
  fun register_listener(entry_slot : state_slot, registration : listener_registration<e>) : listener

// The complete capability row available while rendering any stateful component.
// Components are polymorphic over their event effect `e`, so generic components
// compose directly into any application without owner-type adapters.
pub alias react<e::E> = <hook_scope,hook_state,local_state_read,local_state_write,hook_effects,listener_registry<e>,portal,div>

pub type listener_registration<e::E>
  Click_registration(semantic_name : string, run_click : () -> react_event<e> ())
  Input_registration(semantic_name : string, run_input : (string) -> react_event<e> ())
  Enter_registration(semantic_name : string, run_enter : () -> react_event<e> ())

pub struct state_slot(path : string)

// The runtime tree is deliberately type-erased, but every cell keeps enough
// schema information to be decoded by newer code after a hot reload.
pub struct state_codec<a>(schema : string, version : int, decode : (int, string) -> maybe<a>, encode : (a) -> string)

pub struct state_entry(path : string, schema : string, version : int, payload : string)

// Recovery stays explicit at the store definition while the component always
// sees the same `(state, dispatch)` pair. Snapshot stores persist encoded state;
// replay stores persist a session-compacted list of pure component actions.
pub type replay_action_mode
  Replay_start
  Replay_replace(slot : string)
  Replay_reset

pub type store_recovery<s,a>
  Snapshot_recovery(codec : state_codec<s>)
  Replay_recovery(replay : (a) -> replay_action_mode)

pub struct store_spec<s,a>(
  name : string,
  action_codec : action_codec<a>,
  reduce : (s, a) -> s,
  recovery : store_recovery<s,a>)
pub alias store_dispatch<a> = (a) -> <action_observation,local_state_write,div> ()

pub fun snapshot_store<s,a>(
  name : string,
  state_codec : state_codec<s>,
  action_codec : action_codec<a>,
  reduce : (s, a) -> s
) : store_spec<s,a>
  Store_spec(
    name = name,
    action_codec = action_codec,
    reduce = reduce,
    recovery = Snapshot_recovery(state_codec))

pub fun replay_store<s,a>(
  name : string,
  action_codec : action_codec<a>,
  replay : (a) -> replay_action_mode,
  reduce : (s, a) -> s
) : store_spec<s,a>
  Store_spec(
    name = name,
    action_codec = action_codec,
    reduce = reduce,
    recovery = Replay_recovery(replay))

inline extern snapshot_escape(text : string) : string
  js inline "encodeURIComponent(#1)"

inline extern snapshot_unescape(text : string) : string
  js inline "((s) => { try { return decodeURIComponent(s); } catch (_) { return ''; } })(#1)"

inline extern snapshot_unescape_valid(text : string) : bool
  js inline "((s) => { try { decodeURIComponent(s); return true; } catch (_) { return false; } })(#1)"

pub type scheduled_effect_kind
  Effect_install
  Effect_cleanup

// Render produces lifecycle transitions, while the host owns the live cleanup
// registry. Cleanup closures never enter the serializable component tree.
pub struct scheduled_effect(
  path : string,
  kind : scheduled_effect_kind,
  run : () -> <dom_fx,io> (),
  cleanup : () -> <dom_fx,io> ())
pub struct registered_click<e::E>(id : string, semantic_name : string, run : () -> react_event<e> ())
pub struct registered_input<e::E>(id : string, semantic_name : string, run : (string) -> react_event<e> ())
pub struct event_registry<e::E>(clicks : list<registered_click<e>>, inputs : list<registered_input<e>>, warnings : list<string>)
struct hook_frame(
  scope_name : string,
  next_state_index : int,
  next_effect_index : int,
  feature_group_name : string,
  feature_key_name : string)
struct feature_visit_frame(root_scope : string, visited_scopes : list<string>, aborted : bool)

fun state_codec_read(item : state_codec<a>, entry : state_entry) : maybe<a>
  item.decode.(entry.version, entry.payload)

fun state_codec_write(item : state_codec<a>, path : string, value : a) : state_entry
  State_entry(path, item.schema, item.version, item.encode.(value))

fun join_slot_path(base : string, name : string) : string
  if base == "" then name else base ++ "/" ++ name

fun normalize_slot_name(name : string) : string
  val encoded = snapshot_escape(name)
  match list(name)
    Nil -> "__"
    Cons(head, _rest) ->
      if head >= '0' && head <= '9' then "_" ++ encoded
      else if head == '_' then "__" ++ encoded
      else encoded

fun named_slot(base : string, name : string) : state_slot
  State_slot(join_slot_path(base, normalize_slot_name(name)))

fun hook_state_slot(scope_base : string, index : int) : state_slot
  State_slot(join_slot_path(join_slot_path(scope_base, "state"), index.show))

fun hook_effect_slot(scope_base : string, index : int) : state_slot
  State_slot(join_slot_path(join_slot_path(scope_base, "effect"), index.show))

fun child_scope(scope_base : string, group_name : string, key_name : string) : string
  join_slot_path(join_slot_path(scope_base, normalize_slot_name(group_name)), normalize_slot_name(key_name))

// Stable component paths are exposed for runtime inspection and tests. Business
// code declares boundaries through `component(...)` instead of coordinating a
// child store by path. Slot and hook ordering remain internal.
pub fun component_child_path(scope_base : string, group_name : string, key_name : string) : string
  child_scope(scope_base, group_name, key_name)

// For code that needs to inspect or mutate hook-managed state outside the component body,
// prefer semantic hook slot names over manual indices. Runtime hook ordering still stays internal.
fun hook_named_state_slot(scope_base : string, name : string) : state_slot
  named_slot(join_slot_path(scope_base, "state"), name)

fun hook_named_effect_slot(scope_base : string, name : string) : state_slot
  named_slot(join_slot_path(scope_base, "effect"), name)

fun named_listener_slot(scope_base : string, kind : dom_event_kind, name : string) : state_slot
  State_slot(join_slot_path(join_slot_path(join_slot_path(scope_base, "listeners"), dom_event_kind_name(kind)), normalize_slot_name(name)))

pub val string/state_codec : state_codec<string> = State_codec(
  schema = "respo/string",
  version = 1,
  decode = fn(version, payload) if version == 1 then Just(payload) else Nothing,
  encode = fn(value) value)

pub val int/state_codec : state_codec<int> = State_codec(
  schema = "respo/int",
  version = 1,
  decode = fn(version, payload) if version == 1 then parse-int(payload) else Nothing,
  encode = fn(value) value.show)

pub val bool/state_codec : state_codec<bool> = State_codec(
  schema = "respo/bool",
  version = 1,
  decode = fn(version, payload) {
    if version != 1 then Nothing
    else if payload == "true" then Just(True)
    else if payload == "false" then Just(False)
    else Nothing
  },
  encode = fn(value) if value then "true" else "false")

pub fun with_component_runtime<a,e>(tree : list<state_entry>, action : () -> <component_runtime|e> a) : e (a, list<state_entry>)
  var next_tree := tree
  with return(result) (result, next_tree)
  with handler
    fun get_component_state_entries() next_tree
    fun set_component_state_entries(next_value) next_tree := next_value
  action()

fun append_registered_click<e::E>(items : list<registered_click<e>>, item : registered_click<e>) : <div> list<registered_click<e>>
  match items
    Nil -> [item]
    Cons(head, rest) -> Cons(head, append_registered_click(rest, item))

fun append_registered_input<e::E>(items : list<registered_input<e>>, item : registered_input<e>) : <div> list<registered_input<e>>
  match items
    Nil -> [item]
    Cons(head, rest) -> Cons(head, append_registered_input(rest, item))

fun find_click_in_list<e::E>(items : list<registered_click<e>>, target_id : string) : <div> maybe<registered_click<e>>
  match items
    Nil -> Nothing
    Cons(item, rest) -> if registered_click/id(item) == target_id then Just(item) else find_click_in_list(rest, target_id)

fun find_input_in_list<e::E>(items : list<registered_input<e>>, target_id : string) : <div> maybe<registered_input<e>>
  match items
    Nil -> Nothing
    Cons(item, rest) -> if registered_input/id(item) == target_id then Just(item) else find_input_in_list(rest, target_id)

fun state_value(tree : list<state_entry>, entry_slot : state_slot, fallback : a, ?state_codec : state_codec<a>) : <div> a
  match find_state(tree, state_slot/path(entry_slot))
    Just(item) ->
      if item.schema != state_codec.schema then fallback
      else state_codec_read(state_codec, item).default(fallback)
    _ -> fallback

fun assoc_slot_value(tree : list<state_entry>, entry_slot : state_slot, value : a, ?state_codec : state_codec<a>) : <div> list<state_entry>
  assoc_entry(tree, state_codec_write(state_codec, state_slot/path(entry_slot), value))

fun use_named_state_pair(entry_slot : state_slot, fallback : a, ?state_codec : state_codec<a>) : <local_state_read,div> (a, (a) -> <local_state_write,div> ())
  (use_named_state(entry_slot, state_codec, fallback), fn(value) set_named_state(entry_slot, state_codec, value))

// React-like hook helpers: `component(...)` declares one stable keyed child,
// and plain `use_state(...)` / `use_effect(...)` then consume numbered slots automatically.
// Raw scope-path handling remains private to the framework.

fun with_hook_scope(scope_name : string, action : () -> <hook_scope|e> a) : <hook_scope|e> a
  push_hook_scope(scope_name)
  var completed := False
  with finally {
    if not(completed) then mark_feature_aborted() else ()
    pop_hook_scope()
  }
  val result = action()
  completed := True
  result

fun component_at(scope_name : string, render : () -> <hook_scope|e> a) : <hook_scope|e> a
  with_hook_scope(scope_name, render)

fun with_feature_scope(group : string, key : string, action : () -> <hook_scope|e> a) : <hook_scope|e> a
  push_feature_scope(group, key)
  var completed := False
  with finally
    if completed then finish_feature_scope() else abort_feature_scope()
    pop_hook_scope()
  val result = action()
  completed := True
  result

// A feature root has absolute identity, so its state can survive layout moves,
// temporary unmounts, and hot replacement. Public feature components should
// expose their key when more than one instance can appear in the same tree.
pub fun feature_root(group : string, key : string, render : () -> <hook_scope|e> a) : <hook_scope|e> a
  with_feature_scope(group, key, render)

// A feature's persistent runtime key and its sibling VDOM key serve different
// jobs. Keep the historical singleton VDOM key for the default instance while
// deriving a unique one for additional instances.
pub fun feature_node_key(group : string, key : string, default_key : string = "panel") : string
  val group_name = normalize_slot_name(group)
  if key == default_key then group_name else group_name ++ ":" ++ normalize_slot_name(key)

// DOM effects query by marker, so repeated feature instances need the same key
// discipline as stores and listeners. The default instance keeps legacy marker
// names to preserve browser behavior and existing snapshots/tests.
pub fun feature_dom_marker(group : string, key : string, name : string, default_key : string = "panel") : string
  val marker_name = normalize_slot_name(name)
  if key == default_key then marker_name else feature_node_key(group, key, default_key) ++ ":" ++ marker_name

// Business components already declare their stable identity at `feature_root`.
// Descendants can derive VDOM keys and DOM markers from that boundary instead
// of forwarding the same `key` prop through every helper component.
pub fun feature_key(default_key : string = "panel") : <hook_scope,div> string
  resolve_feature_key(default_key)

pub fun feature_marker(name : string, default_key : string = "panel") : <hook_scope,div> string
  resolve_feature_marker(name, default_key)

// A normal keyed child component is relative to its current parent scope.
pub fun component(group : string, key : string, render : () -> <hook_scope|e> a) : <hook_scope|e> a
  val scope_name = child_scope(current_hook_scope_name(), group, key)
  visit_component_scope(scope_name)
  component_at(scope_name, render)

// Render a keyed collection of child components without exposing scope-path
// construction or repeating a one-line `map(... component(...))` helper.
pub fun components<a,e>(
  items : list<a>,
  group : string,
  key : (a) -> string,
  render : (a) -> <hook_scope|e> vnode
) : <hook_scope|e> list<vnode>
  map(items, fn(item) component(group, key(item)) { render(item) })

pub fun component_local_path(group_name : string, key_name : string) : string
  component_child_path("", group_name, key_name)

fun local_named_state_slot(name : string) : <hook_scope,div> state_slot
  hook_named_state_slot(current_hook_scope_name(), name)

fun local_named_effect_slot(name : string) : <hook_scope,div> state_slot
  hook_named_effect_slot(current_hook_scope_name(), name)

// The component-state surface deliberately starts with `state`: it makes local
// state stand out from regular values, while named arguments keep identity and
// initialization visible at every call site.
pub fun use_local<a>(name : string, initial : a, ?state_codec : state_codec<a>) : <hook_scope,local_state_read,div> (a, (a) -> <local_state_write,div> ())
  use_named_state_pair(local_named_state_slot(name), initial)

pub fun state<a>(name : string, initial : a, ?state_codec : state_codec<a>) : <hook_scope,local_state_read,div> a
  use_named_state(local_named_state_slot(name), state_codec, initial)

pub fun state_pair<a>(name : string, initial : a, ?state_codec : state_codec<a>) : <hook_scope,local_state_read,div> (a, (a) -> <local_state_write,div> ())
  use_named_state_pair(local_named_state_slot(name), initial)

fun encode_replay_actions<a>(items : list<a>, codec : action_codec<a>) : string
  match items
    Nil -> ""
    Cons(item, rest) -> {
      // Prefix every action so an action whose codec payload is empty remains
      // distinct from an empty replay session.
      val encoded = "a" ++ snapshot_escape(codec.encode.(item))
      match rest
        Nil -> encoded
        Cons(_, _) -> encoded ++ "\n" ++ encode_replay_actions(rest, codec)
    }

fun decode_replay_actions<a>(lines : list<string>, version : int, codec : action_codec<a>) : maybe<list<a>>
  match lines
    Nil -> Just(Nil)
    Cons(line, rest) -> {
      match list(line)
        Nil -> Nothing
        Cons(tag, _payload_chars) -> {
          val encoded_payload = line.tail
          if tag != 'a' || not(snapshot_unescape_valid(encoded_payload)) then Nothing
          else match codec.decode.(version, snapshot_unescape(encoded_payload))
            Nothing -> Nothing
            Just(action) ->
              match decode_replay_actions(rest, version, codec)
                Nothing -> Nothing
                Just(actions) -> Just(Cons(action, actions))
        }
    }

fun replay_action_state_codec<a>(codec : action_codec<a>) : state_codec<list<a>>
  val codec_schema = codec.schema
  val codec_version = codec.version
  State_codec(
    schema = "respo/replay:" ++ codec_schema,
    version = codec_version,
    decode = fn(version, payload) {
      if version != codec_version then Nothing
      else if payload == "" then Just(Nil)
      else decode_replay_actions(split(payload, "\n"), version, codec)
    },
    encode = fn(actions) encode_replay_actions(actions, codec))

fun reduce_replay_actions<s,a>(initial : s, actions : list<a>, reduce : (s, a) -> s) : s
  match actions
    Nil -> initial
    Cons(action, rest) -> reduce_replay_actions(reduce(initial, action), rest, reduce)

fun remove_replay_slot<a>(items : list<a>, slot : string, replay : (a) -> replay_action_mode) : list<a>
  match items
    Nil -> Nil
    Cons(item, rest) ->
      match replay(item)
        Replay_replace(found) ->
          if found == slot then remove_replay_slot(rest, slot, replay)
          else Cons(item, remove_replay_slot(rest, slot, replay))
        _ -> Cons(item, remove_replay_slot(rest, slot, replay))

fun compact_replay_actions<a>(items : list<a>, action : a, replay : (a) -> replay_action_mode) : list<a>
  match replay(action)
    Replay_start -> [action]
    Replay_replace(slot) -> remove_replay_slot(items, slot, replay) ++ [action]
    Replay_reset -> Nil

// Reducer-backed local state follows the familiar `(state, dispatch)` shape.
// Action observation stays inside dispatch, so component definitions keep the
// familiar reducer pair without exposing a framework-specific binding record.
pub fun use_store<s,a>(spec : store_spec<s,a>, initial : s) : <hook_scope,local_state_read,div> (s, store_dispatch<a>)
  val scope = current_hook_scope_name()
  val entry_slot = local_named_state_slot(spec.name)
  match spec.recovery
    Snapshot_recovery(codec) -> {
      val current = use_named_state(entry_slot, codec, initial)
      (current, fn(action) {
        emit_action(source = "component", target = scope, codec = spec.action_codec, action = action)
        update_named_state(entry_slot, codec, initial, fn(latest) spec.reduce.(latest, action))
      })
    }
    Replay_recovery(replay) -> {
      val codec = replay_action_state_codec(spec.action_codec)
      val actions = use_named_state(entry_slot, codec, Nil)
      val current = reduce_replay_actions(initial, actions, spec.reduce)
      (current, fn(action) {
        emit_action(source = "component", target = scope, codec = spec.action_codec, action = action)
        update_named_state(
          entry_slot,
          codec,
          Nil,
          fn(latest) compact_replay_actions(latest, action, replay))
      })
    }

pub fun encode_store_action<s,a>(target : string, spec : store_spec<s,a>, action : a) : action_envelope
  encode_action(source = "component", target = target, codec = spec.action_codec, action = action)

pub fun decode_store_action<s,a>(spec : store_spec<s,a>, message : action_envelope) : maybe<a>
  if message.source != "component" then Nothing
  else decode_action(spec.action_codec, message)

pub fun read_store_state<s,a>(tree : list<state_entry>, scope_name : string, spec : store_spec<s,a>, initial : s) : <div> s
  match spec.recovery
    Snapshot_recovery(codec) ->
      read_named_local_state(tree, scope_name, spec.name, initial, codec)
    Replay_recovery(_replay) -> {
      val actions = read_named_local_state(
        tree,
        scope_name,
        spec.name,
        Nil,
        replay_action_state_codec(spec.action_codec))
      reduce_replay_actions(initial, actions, spec.reduce)
    }

fun ref_codec<a>(base : state_codec<a>) : state_codec<a>
  State_codec("respo/ref:" ++ base.schema, base.version, base.decode, base.encode)

// Ephemeral component-scoped ref cell (analogous to React `useRef`):
// stored under its own `<scope>/ref/<name>` path, initialized once on first
// mount, and excluded from localStorage / HMR snapshots.
pub fun use_ref<a>(name : string, initial : a, ?state_codec : state_codec<a>) : <hook_scope,local_state_write,div> (a, (a) -> <local_state_write,div> ())
  val codec = ref_codec(state_codec)
  val entry_slot = named_slot(join_slot_path(current_hook_scope_name(), "ref"), name)
  val current = init_named_state(entry_slot, codec, initial)
  (current, fn(value) set_named_state(entry_slot, codec, value))

pub fun state_effect(
  name : string,
  deps : list<string>,
  action : () -> <dom_fx,io> ()
) : <hook_scope,hook_effects,div> ()
  use_named_effect(local_named_effect_slot(name), deps, fn() (), action)

// Managed resources make setup and release explicit instead of asking a Koka
// callback to return two unrelated result shapes as in JavaScript useEffect.
pub fun state_resource(
  name : string,
  deps : list<string>,
  cleanup : () -> <dom_fx,io> (),
  action : () -> <dom_fx,io> ()
) : <hook_scope,hook_effects,div> ()
  use_named_effect(local_named_effect_slot(name), deps, cleanup, action)

// Declarative enter/exit presence lifecycle built on `use_local`,
// `state_resource`, and cancellable `dom_fx` timers. Keeps the live DOM node
// mounted during exit so CSS keyframes animate smoothly via `set-attr` patches
// instead of imperative `cloneNode` snapshots.
pub type presence_phase
  Presence_closed
  Presence_open
  Presence_exiting

pub struct presence_state(mounted : bool, phase : presence_phase)

pub fun presence_class(phase : presence_phase) : string
  match phase
    Presence_open -> "anim-open"
    Presence_exiting -> "anim-exiting"
    Presence_closed -> "anim-closed"

pub fun presence_is_exiting(phase : presence_phase) : bool
  match phase
    Presence_exiting -> True
    _ -> False

pub fun use_presence<e::E>(
  open : bool,
  duration_ms : int = 200,
  on_exited : () -> react_event<e> () = fn() ()
) : react<e> presence_state
  val (stored, set_stored) = use_local("presence-phase", "")
  val timer_key = current_hook_scope_name() ++ "/presence-timer"
  val finish_listener = on_click("presence-finish-exit") {
    set_stored("closed")
    on_exited()
  }
  val finish_payload = listener/payload(finish_listener)
  val next_phase =
    if open then {
      if stored != "open" then set_stored("open") else ()
      Presence_open
    } else if stored == "open" then {
      set_stored("exiting")
      Presence_exiting
    } else if stored == "exiting" then
      Presence_exiting
    else
      Presence_closed
  val phase_tag = match next_phase
    Presence_open -> "open"
    Presence_exiting -> "exiting"
    Presence_closed -> "closed"
  state_resource(
    name = "presence-timer",
    deps = [phase_tag],
    cleanup = fn() fx_cancel_timer(timer_key),
    action = fn() {
      if phase_tag == "exiting" then
        fx_schedule_timer(timer_key, duration_ms, finish_payload)
      else ()
    })
  Presence_state(mounted = match next_phase { Presence_closed -> False; _ -> True }, phase = next_phase)

// Stable paths are exposed for runtime inspection and tests. Business reducers
// do not use them to reach into a child component's store.
pub fun named_local_state_path(scope_name : string, state_name : string) : string
  state_slot/path(hook_named_state_slot(scope_name, state_name))

pub fun named_local_effect_path(scope_name : string, effect_name : string) : string
  state_slot/path(hook_named_effect_slot(scope_name, effect_name))

pub fun named_local_listener_path(scope_name : string, kind : dom_event_kind, listener_name : string) : string
  state_slot/path(named_listener_slot(scope_name, kind, listener_name))

pub fun read_named_local_state<a>(tree : list<state_entry>, scope_name : string, state_name : string, fallback : a, ?state_codec : state_codec<a>) : <div> a
  state_value(tree, hook_named_state_slot(scope_name, state_name), fallback)

pub fun assoc_named_local_state<a>(tree : list<state_entry>, scope_name : string, state_name : string, value : a, ?state_codec : state_codec<a>) : <div> list<state_entry>
  assoc_slot_value(tree, hook_named_state_slot(scope_name, state_name), value)

pub fun component_listener_path(group_name : string, key_name : string, kind : dom_event_kind, name : string) : string
  state_slot/path(named_listener_slot(component_local_path(group_name, key_name), kind, name))

pub fun component_effect_path(group_name : string, key_name : string, name : string) : string
  state_slot/path(hook_named_effect_slot(component_local_path(group_name, key_name), name))

// Listener identity should be stable under conditional rendering, so unlike state hooks it is derived from
// a semantic name within the component scope instead of an index.

// Advanced integration hook: keeps a stable listener id while allowing callers
// that bridge an external protocol to give the action a separate semantic name.
// Normal component code should use `on_click` instead.
pub fun on_scoped_click<e::E>(scope_base : string, listener_name : string, semantic_name : string, action : () -> react_event<e> ()) : <listener_registry<e>,div> listener
  register_listener(named_listener_slot(scope_base, Click_event, listener_name), Click_registration(semantic_name, action))

// Unified owner-free event bindings. Domain updates, local state writes, and
// action observations all flow through algebraic effects.
pub fun on_click<e::E>(name : string, action : () -> react_event<e> ()) : <hook_scope,listener_registry<e>,div> listener
  register_listener(named_listener_slot(current_hook_scope_name(), Click_event, name), Click_registration(name, action))

pub fun on_input<e::E>(name : string, action : (string) -> react_event<e> ()) : <hook_scope,listener_registry<e>,div> listener
  register_listener(named_listener_slot(current_hook_scope_name(), Input_event, name), Input_registration(name, action))

pub fun on_enter<e::E>(name : string, action : () -> react_event<e> ()) : <hook_scope,listener_registry<e>,div> listener
  register_listener(named_listener_slot(current_hook_scope_name(), Enter_event, name), Enter_registration(name, action))

fun replace_registered_click<e::E>(items : list<registered_click<e>>, next_item : registered_click<e>) : <div> list<registered_click<e>>
  match items
    Nil -> [next_item]
    Cons(item, rest) -> if registered_click/id(item) == registered_click/id(next_item) then Cons(next_item, rest) else Cons(item, replace_registered_click(rest, next_item))

fun replace_registered_input<e::E>(items : list<registered_input<e>>, next_item : registered_input<e>) : <div> list<registered_input<e>>
  match items
    Nil -> [next_item]
    Cons(item, rest) -> if registered_input/id(item) == registered_input/id(next_item) then Cons(next_item, rest) else Cons(item, replace_registered_input(rest, next_item))

fun duplicate_listener_warning(handler_id : string, semantic_name : string) : string
  "Duplicate listener registration for `" ++ handler_id ++ "` (semantic `" ++ semantic_name ++ "`). The later registration replaced the earlier one."

fun semantic_drift_warning(handler_id : string, previous_semantic : string, next_semantic : string) : string
  "Listener semantic drift for `" ++ handler_id ++ "`: `" ++ previous_semantic ++ "` -> `" ++ next_semantic ++ "`. Consider using a new named listener or splitting the conditional branch."

pub fun run_event_registry<e::E,a>(action : () -> <listener_registry<e>,div> a) : <div> (a, event_registry<e>)
  var registered_clicks := Nil
  var registered_inputs := Nil
  var registry_warnings := Nil
  with return(result) (result, Event_registry(registered_clicks, registered_inputs, registry_warnings))
  with fun register_listener(entry_slot, registration) {
      val handler_id = state_slot/path(entry_slot)
      match registration
        Click_registration(semantic_name, callback) -> {
          match find_click_in_list(registered_clicks, handler_id)
            Just(found) -> {
              registry_warnings := Cons(if registered_click/semantic_name(found) == semantic_name then duplicate_listener_warning(handler_id, semantic_name) else semantic_drift_warning(handler_id, registered_click/semantic_name(found), semantic_name), registry_warnings)
              registered_clicks := replace_registered_click(registered_clicks, Registered_click(handler_id, semantic_name, callback))
              Listener(Click_event, handler_id)
            }
            Nothing -> {
              registered_clicks := append_registered_click(registered_clicks, Registered_click(handler_id, semantic_name, callback))
              Listener(Click_event, handler_id)
            }
        }
        Input_registration(semantic_name, callback) -> {
          match find_input_in_list(registered_inputs, handler_id)
            Just(found) -> {
              registry_warnings := Cons(if registered_input/semantic_name(found) == semantic_name then duplicate_listener_warning(handler_id, semantic_name) else semantic_drift_warning(handler_id, registered_input/semantic_name(found), semantic_name), registry_warnings)
              registered_inputs := replace_registered_input(registered_inputs, Registered_input(handler_id, semantic_name, callback))
              Listener(Input_event, handler_id)
            }
            Nothing -> {
              registered_inputs := append_registered_input(registered_inputs, Registered_input(handler_id, semantic_name, callback))
              Listener(Input_event, handler_id)
            }
        }
        Enter_registration(semantic_name, callback) -> {
          match find_click_in_list(registered_clicks, handler_id)
            Just(found) -> {
              registry_warnings := Cons(if registered_click/semantic_name(found) == semantic_name then duplicate_listener_warning(handler_id, semantic_name) else semantic_drift_warning(handler_id, registered_click/semantic_name(found), semantic_name), registry_warnings)
              registered_clicks := replace_registered_click(registered_clicks, Registered_click(handler_id, semantic_name, callback))
              Listener(Enter_event, handler_id)
            }
            Nothing -> {
              registered_clicks := append_registered_click(registered_clicks, Registered_click(handler_id, semantic_name, callback))
              Listener(Enter_event, handler_id)
            }
        }
  }
  action()

fun run_stateful_component_with_tree<e::E,a>(
  tree : list<state_entry>,
  render : () -> <local_state_read,local_state_write,hook_effects,hook_scope,hook_state,listener_registry<e>,div> a
) : <div> (list<state_entry>, a, list<scheduled_effect>, event_registry<e>)
  val ((result, next_tree, pending_effects), handlers) = run_event_registry(fn() run_local_state(tree, render))
  (next_tree, result, pending_effects, handlers)

pub fun run_stateful_component<e::E,a>(
  render : () -> <local_state_read,local_state_write,hook_effects,hook_scope,hook_state,listener_registry<e>,div> a
) : <component_runtime,div> (a, list<scheduled_effect>, event_registry<e>)
  val (next_tree, result, pending_effects, handlers) = run_stateful_component_with_tree(current_component_state_entries(), render)
  replace_component_state_entries(next_tree)
  (result, pending_effects, handlers)

// App integration normally needs one stable root scope around a stateful
// component. Callers label identity and render so the boundary stays
// self-describing instead of exposing nested runtime plumbing.
pub fun run_component<e::E,a>(
  group : string,
  key : string,
  render : () -> <local_state_read,local_state_write,hook_effects,hook_scope,hook_state,listener_registry<e>,div> a
) : <component_runtime,div> (a, list<scheduled_effect>, event_registry<e>)
  run_stateful_component() fn()
    feature_root(group, key) { render() }

pub fun read_local_state(tree : list<state_entry>, action : () -> <local_state_read,div|e> a) : <div|e> a
  with fun use_named_state(entry_slot, codec, fallback) state_value(tree, entry_slot, fallback, codec)
  action()

fun current_component_state_entries() : <component_runtime,div> list<state_entry>
  get_component_state_entries()

fun replace_component_state_entries(tree : list<state_entry>) : <component_runtime,div> ()
  set_component_state_entries(tree)

fun find_state(tree : list<state_entry>, path : string) : <div> maybe<state_entry>
  match tree
    Nil -> Nothing
    Cons(item, rest) -> if state_entry/path(item) == path then Just(item) else find_state(rest, path)

fun assoc_entry(tree : list<state_entry>, next_entry : state_entry) : <div> list<state_entry>
  match tree
    Nil -> [next_entry]
    Cons(item, rest) ->
      if state_entry/path(item) == state_entry/path(next_entry) then
        Cons(next_entry, rest)
      else
        Cons(item, assoc_entry(rest, next_entry))

// State is keyed by stable component paths so more local UI state can move out of the main domain model later.
pub fun state_text(tree : list<state_entry>, path : string, fallback : string) : <div> string
  state_value(tree, State_slot(path), fallback)

pub fun state_flag(tree : list<state_entry>, path : string, fallback : bool) : <div> bool
  state_value(tree, State_slot(path), fallback)

pub fun assoc_text(tree : list<state_entry>, path : string, text : string) : <div> list<state_entry>
  assoc_slot_value(tree, State_slot(path), text)

pub fun assoc_flag(tree : list<state_entry>, path : string, flag : bool) : <div> list<state_entry>
  assoc_slot_value(tree, State_slot(path), flag)

pub fun clear_state(tree : list<state_entry>, path : string) : <div> list<state_entry>
  match tree
    Nil -> Nil
    Cons(item, rest) -> if state_entry/path(item) == path then rest else Cons(item, clear_state(rest, path))

fun chars_have_prefix(text : list<char>, prefix_chars : list<char>) : bool
  match prefix_chars
    Nil -> True
    Cons(prefix_head, prefix_rest) ->
      match text
        Cons(text_head, text_rest) -> text_head == prefix_head && chars_have_prefix(text_rest, prefix_rest)
        Nil -> False

fun path_in_branch(path : string, branch_path : string) : bool
  path == branch_path || chars_have_prefix(list(path), list(branch_path ++ "/"))

fun clear_state_branch(tree : list<state_entry>, branch_path : string) : <div> list<state_entry>
  match tree
    Nil -> Nil
    Cons(item, rest) ->
      if path_in_branch(state_entry/path(item), branch_path) then
        clear_state_branch(rest, branch_path)
      else
        Cons(item, clear_state_branch(rest, branch_path))

// Lifecycle markers are persisted alongside component state so a restored
// feature can distinguish ordinary children that disappeared while it was
// unmounted. The registry path is framework-reserved and collision-free with
// normalized business component groups.
val component_scope_schema = "respo/component-scope"

fun component_scope_registry(root_scope : string) : string
  join_slot_path(root_scope, "$children")

fun component_scope_marker_path(root_scope : string, scope_name : string) : string
  join_slot_path(component_scope_registry(root_scope), snapshot_escape(scope_name))

fun component_scope_entry(root_scope : string, scope_name : string) : state_entry
  State_entry(
    component_scope_marker_path(root_scope, scope_name),
    component_scope_schema,
    1,
    scope_name)

fun scope_was_visited(scopes : list<string>, scope_name : string) : <div> bool
  any(scopes, fn(found) found == scope_name)

fun valid_component_scope_entry(entry : state_entry, root_scope : string) : bool
  entry.schema == component_scope_schema &&
  entry.version == 1 &&
  entry.payload != root_scope &&
  path_in_branch(entry.payload, root_scope) &&
  entry.path == component_scope_marker_path(root_scope, entry.payload)

fun stale_component_scopes(tree : list<state_entry>, root_scope : string, visited_scopes : list<string>) : <div> list<string>
  match tree
    Nil -> Nil
    Cons(entry, rest) -> {
      val stale_rest = stale_component_scopes(rest, root_scope, visited_scopes)
      if valid_component_scope_entry(entry, root_scope) && not(scope_was_visited(visited_scopes, entry.payload)) then
        Cons(entry.payload, stale_rest)
      else stale_rest
    }

fun clear_component_scopes(tree : list<state_entry>, root_scope : string, scopes : list<string>) : <div> list<state_entry>
  match scopes
    Nil -> tree
    Cons(scope_name, rest) ->
      clear_component_scopes(
        clear_state(clear_state_branch(tree, scope_name), component_scope_marker_path(root_scope, scope_name)),
        root_scope,
        rest)

fun sweep_feature_components(tree : list<state_entry>, root_scope : string, visited_scopes : list<string>) : <div> list<state_entry>
  clear_component_scopes(tree, root_scope, stale_component_scopes(tree, root_scope, visited_scopes))

// Reset a persistent feature instance without exposing runtime tree paths to
// business lifecycle code.
pub fun reset_feature(group : string, key : string) : <component_runtime,div> ()
  replace_component_state_entries(clear_state_branch(current_component_state_entries(), component_local_path(group, key)))

fun append_scheduled_effect(items : list<scheduled_effect>, item : scheduled_effect) : <div> list<scheduled_effect>
  match items
    Nil -> [item]
    Cons(head, rest) -> Cons(head, append_scheduled_effect(rest, item))

fun append_scheduled_effects(items : list<scheduled_effect>, rest : list<scheduled_effect>) : <div> list<scheduled_effect>
  match items
    Nil -> rest
    Cons(head, tail) -> Cons(head, append_scheduled_effects(tail, rest))

fun effect_signature(deps : list<string>) : <div> string
  match deps
    Nil -> ""
    Cons(head, rest) ->
      if rest == Nil then head else head ++ "\u001f" ++ effect_signature(rest)

fun effect_entry(slot_item : state_slot, deps : list<string>) : <div> state_entry
  State_entry(state_slot/path(slot_item), "respo/effect", 1, effect_signature(deps))

fun removed_effects(previous_tree : list<state_entry>, next_tree : list<state_entry>) : <div> list<scheduled_effect>
  match previous_tree
    Nil -> Nil
    Cons(entry, rest) -> {
      val removed_rest = removed_effects(rest, next_tree)
      if entry.schema == "respo/effect" && find_state(next_tree, entry.path).is-nothing then
        Cons(Scheduled_effect(entry.path, Effect_cleanup, fn() (), fn() ()), removed_rest)
      else removed_rest
    }

fun has_scheduled_effect(items : list<scheduled_effect>, path : string) : <div> bool
  any(items, fn(item) scheduled_effect/path(item) == path)

fun append_missing_effects(items : list<scheduled_effect>, candidates : list<scheduled_effect>) : <div> list<scheduled_effect>
  match candidates
    Nil -> items
    Cons(item, rest) -> {
      val next_items = if has_scheduled_effect(items, scheduled_effect/path(item)) then items else append_scheduled_effect(items, item)
      append_missing_effects(next_items, rest)
    }

// Integration render uses the original and final runtime trees so an explicit
// reset that happens before component evaluation still releases live effects.
pub fun reconcile_effect_transitions(
  previous_tree : list<state_entry>,
  next_tree : list<state_entry>,
  pending : list<scheduled_effect>
) : <div> list<scheduled_effect>
  append_missing_effects(pending, removed_effects(previous_tree, next_tree))

fun require_hook_scope(scope_name : string, kind : string) : string
  scope_name

// Event callbacks only need to read and update the already-created runtime
// tree. Handling this at the runtime boundary keeps tree plumbing out of
// component callbacks and out of the business model.
pub fun run_local_action(tree : list<state_entry>, action : () -> <local_state_read,local_state_write,div|e> a) : <div|e> (a, list<state_entry>)
  var next_tree := tree
  with return(result) (result, next_tree)
  with fun use_named_state(entry_slot, codec, fallback) state_value(next_tree, entry_slot, fallback, codec)
  with handler
    fun set_named_state(entry_slot, codec, value) next_tree := assoc_slot_value(next_tree, entry_slot, value, codec)
    fun init_named_state(entry_slot, codec, initial) {
      match find_state(next_tree, state_slot/path(entry_slot))
        Just(entry) ->
          if entry.schema == codec.schema then
            match state_codec_read(codec, entry)
              Just(found) -> found
              Nothing -> {
                next_tree := assoc_slot_value(next_tree, entry_slot, initial, codec)
                initial
              }
          else {
            next_tree := assoc_slot_value(next_tree, entry_slot, initial, codec)
            initial
          }
        Nothing -> {
          next_tree := assoc_slot_value(next_tree, entry_slot, initial, codec)
          initial
        }
    }
    fun update_named_state(entry_slot, codec, fallback, update) {
      val current = state_value(next_tree, entry_slot, fallback, codec)
      next_tree := assoc_slot_value(next_tree, entry_slot, update(current), codec)
    }
    fun clear_local_state(path) next_tree := clear_state(next_tree, path)
  action()

pub fun run_local_state(tree : list<state_entry>, action : () -> <local_state_read,local_state_write,hook_effects,hook_scope,hook_state,div|e> a) : <div|e> (a, list<state_entry>, list<scheduled_effect>)
  var next_tree := tree
  var pending_effects := Nil
  var hook_stack : list<hook_frame> := Nil
  var feature_visit_stack : list<feature_visit_frame> := Nil
  var current_hook_scope := ""
  var current_feature_group := ""
  var current_feature_key := ""
  var current_feature_scope := ""
  var visited_component_scopes : list<string> := Nil
  var current_feature_aborted := False
  var next_state_hook_index := 0
  var next_effect_hook_index := 0
  with return(result) (result, next_tree, append_scheduled_effects(pending_effects, removed_effects(tree, next_tree)))
  with fun use_named_state(entry_slot, codec, fallback) state_value(next_tree, entry_slot, fallback, codec)
  with handler
    fun set_named_state(entry_slot, codec, value) next_tree := assoc_slot_value(next_tree, entry_slot, value, codec)
    fun init_named_state(entry_slot, codec, initial) {
      match find_state(next_tree, state_slot/path(entry_slot))
        Just(entry) ->
          if entry.schema == codec.schema then
            match state_codec_read(codec, entry)
              Just(found) -> found
              Nothing -> {
                next_tree := assoc_slot_value(next_tree, entry_slot, initial, codec)
                initial
              }
          else {
            next_tree := assoc_slot_value(next_tree, entry_slot, initial, codec)
            initial
          }
        Nothing -> {
          next_tree := assoc_slot_value(next_tree, entry_slot, initial, codec)
          initial
        }
    }
    fun update_named_state(entry_slot, codec, fallback, update) {
      val current = state_value(next_tree, entry_slot, fallback, codec)
      next_tree := assoc_slot_value(next_tree, entry_slot, update(current), codec)
    }
    fun clear_local_state(path) next_tree := clear_state(next_tree, path)
  with handler
    fun use_named_effect(effect_slot, deps, cleanup, callback) {
      val next_entry = effect_entry(effect_slot, deps)
      val changed = match find_state(next_tree, state_slot/path(effect_slot))
        Just(found) -> found.schema != next_entry.schema || found.version != next_entry.version || found.payload != next_entry.payload
        Nothing -> True
      next_tree := assoc_entry(next_tree, next_entry)
      if changed then pending_effects := append_scheduled_effect(pending_effects, Scheduled_effect(state_slot/path(effect_slot), Effect_install, callback, cleanup)) else ()
    }
    fun use_effect(deps, cleanup, callback) {
      val scope_name = require_hook_scope(current_hook_scope, "use_effect")
      val effect_slot = hook_effect_slot(scope_name, next_effect_hook_index)
      next_effect_hook_index := next_effect_hook_index + 1
      val next_entry = effect_entry(effect_slot, deps)
      val changed = match find_state(next_tree, state_slot/path(effect_slot))
        Just(found) -> found.schema != next_entry.schema || found.version != next_entry.version || found.payload != next_entry.payload
        Nothing -> True
      next_tree := assoc_entry(next_tree, next_entry)
      if changed then pending_effects := append_scheduled_effect(pending_effects, Scheduled_effect(state_slot/path(effect_slot), Effect_install, callback, cleanup)) else ()
    }
  with handler
    fun current_hook_scope_name() current_hook_scope
    fun resolve_feature_key(default_key) feature_node_key(current_feature_group, current_feature_key, default_key)
    fun resolve_feature_marker(name, default_key) feature_dom_marker(current_feature_group, current_feature_key, name, default_key)
    fun push_hook_scope(scope_name) {
      hook_stack := Cons(Hook_frame(
        current_hook_scope,
        next_state_hook_index,
        next_effect_hook_index,
        current_feature_group,
        current_feature_key), hook_stack)
      current_hook_scope := scope_name
      next_state_hook_index := 0
      next_effect_hook_index := 0
    }
    fun push_feature_scope(group_name, key_name) {
      hook_stack := Cons(Hook_frame(
        current_hook_scope,
        next_state_hook_index,
        next_effect_hook_index,
        current_feature_group,
        current_feature_key), hook_stack)
      feature_visit_stack := Cons(Feature_visit_frame(current_feature_scope, visited_component_scopes, current_feature_aborted), feature_visit_stack)
      current_hook_scope := component_local_path(group_name, key_name)
      current_feature_group := group_name
      current_feature_key := key_name
      current_feature_scope := current_hook_scope
      visited_component_scopes := Nil
      current_feature_aborted := False
      next_state_hook_index := 0
      next_effect_hook_index := 0
    }
    fun visit_component_scope(scope_name) {
      if current_feature_scope == "" then ()
      else {
        if scope_was_visited(visited_component_scopes, scope_name) then ()
        else visited_component_scopes := Cons(scope_name, visited_component_scopes)
        next_tree := assoc_entry(next_tree, component_scope_entry(current_feature_scope, scope_name))
      }
    }
    fun mark_feature_aborted() {
      if current_feature_scope != "" then current_feature_aborted := True else ()
    }
    fun finish_feature_scope() {
      if current_feature_scope == "" || current_feature_aborted then ()
      else next_tree := sweep_feature_components(next_tree, current_feature_scope, visited_component_scopes)
      match feature_visit_stack
        Nil -> {
          current_feature_scope := ""
          visited_component_scopes := Nil
          current_feature_aborted := False
        }
        Cons(frame, rest) -> {
          feature_visit_stack := rest
          match frame
            Feature_visit_frame(root_scope, visited_scopes, was_aborted) -> {
              current_feature_scope := root_scope
              visited_component_scopes := visited_scopes
              current_feature_aborted := was_aborted
            }
        }
    }
    fun abort_feature_scope() {
      match feature_visit_stack
        Nil -> {
          current_feature_scope := ""
          visited_component_scopes := Nil
          current_feature_aborted := False
        }
        Cons(frame, rest) -> {
          feature_visit_stack := rest
          match frame
            Feature_visit_frame(root_scope, visited_scopes, was_aborted : bool) -> {
              current_feature_scope := root_scope
              visited_component_scopes := visited_scopes
              val prev_aborted : bool = current_feature_aborted
              current_feature_aborted := (if was_aborted then True else prev_aborted)
            }
        }
    }
    fun pop_hook_scope() {
      match hook_stack
        Nil -> ()
        Cons(frame, rest) -> {
          hook_stack := rest
          match frame
            Hook_frame(scope_name, state_index, effect_index, feature_group_name, feature_key_name) -> {
              current_hook_scope := scope_name
              current_feature_group := feature_group_name
              current_feature_key := feature_key_name
              next_state_hook_index := state_index
              next_effect_hook_index := effect_index
            }
        }
    }
  with handler
    fun use_state(fallback, ?state_codec) {
      val scope_name = require_hook_scope(current_hook_scope, "use_state")
      val entry_slot = hook_state_slot(scope_name, next_state_hook_index)
      next_state_hook_index := next_state_hook_index + 1
      state_value(next_tree, entry_slot, fallback, state_codec)
    }
    fun use_state_pair(fallback, ?state_codec) {
      val scope_name = require_hook_scope(current_hook_scope, "use_state_pair")
      val entry_slot = hook_state_slot(scope_name, next_state_hook_index)
      next_state_hook_index := next_state_hook_index + 1
      (state_value(next_tree, entry_slot, fallback, state_codec), fn(value) set_named_state(entry_slot, state_codec, value))
    }
  action()
