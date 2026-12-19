module boilerplate/browserapp

import std/core/unsafe
import runtime/dom
import explore/react/core
import explore/react/renderer
import demo/model
import demo/runtimeframe
import demo/seed
import demo/corodemo
import demo/controller
import demo/view
import demo/tests
import library/bridge
import library/route
import explore/react/action
import explore/react/state
import explore/react/workflow
import explore/react/runtime
import explore/react/inspection

struct active_async_entry
  channel : string
  token : int
  step : async_step<(),coro_effect>

noinline val root_id_ref : ref<global,string> = unsafe-total { ref("app") }
noinline val frame_ref : ref<global,runtime_frame> = unsafe-total { ref(current_runtime_frame(initial_model(), Nil)) }
noinline val tree_ref : ref<global,vnode> = unsafe-total { ref(el("div", "root", Nil, Nil, "", Nil)) }
noinline val handlers_ref : ref<global,event_registry<app_event_effect>> = unsafe-total { ref(empty_event_registry()) }
noinline val effect_registry_ref : ref<global,list<registered_effect>> = unsafe-total { ref(empty_effect_registry()) }
noinline val dialog_step_ref : ref<global,maybe<dialog_step<(),coro_effect>>> = unsafe-total { ref(Nothing) }
noinline val async_tasks_ref : ref<global,list<active_async_entry>> = unsafe-total { ref(Nil) }
noinline val async_token_ref : ref<global,int> = unsafe-total { ref(0) }

fun with_browser_host(action : () -> <browser_host,div|e> a) : <div|e> a
  with fun audit(message) browser_log(message)
  with fun confirm_action(message) browser_confirm(message)
  with val current_operator = "browser-operator"
  with fun now_label() browser_now_label()
  with fun wait_ms(delay) browser_log("Simulated wait " ++ delay.show ++ "ms")
  with handler
    fun fetch_lab_snapshot() mock_lab_snapshot()
    fun post_lab_reply(incident_id, message) mock_lab_reply(incident_id, message)
  action()

fun async_timer_key(channel : string) : string
  "coro-async:" ++ channel

fun find_async_entry(items : list<active_async_entry>, target_channel : string) : maybe<active_async_entry>
  match items
    Nil -> Nothing
    Cons(item, rest) -> if active_async_entry/channel(item) == target_channel then Just(item) else find_async_entry(rest, target_channel)

fun remove_async_entry(items : list<active_async_entry>, target_channel : string) : list<active_async_entry>
  match items
    Nil -> Nil
    Cons(item, rest) -> if active_async_entry/channel(item) == target_channel then remove_async_entry(rest, target_channel) else Cons(item, remove_async_entry(rest, target_channel))

fun store_dialog_step(step : dialog_step<(),coro_effect>) : <app_store,read<global>,write<global>,div> ()
  if dialog_step_is_active(step) then dialog_step_ref := Just(step)
  else dialog_step_ref := Nothing
  update_model(fn(m) m(coro_dialog = coro_dialog_view_of(step)))

fun schedule_async_step(channel : string, token : int, step : async_step<(),coro_effect>) : <read<global>,write<global>,div> ()
  val cleaned = remove_async_entry(!async_tasks_ref, channel)
  match step
    Async_waiting(req, _) -> {
      async_tasks_ref := Cons(Active_async_entry(channel, token, step), cleaned)
      val payload = "coro-async-resolve|" ++ channel ++ "|" ++ token.show ++ "|" ++ req.kind ++ ":" ++ req.key
      browser_schedule_timer(async_timer_key(channel), req.delay_ms, payload)
    }
    _ -> {
      async_tasks_ref := cleaned
      browser_cancel_timer(async_timer_key(channel))
    }

fun run_dialog_resume(action : () -> coro_effect dialog_step<(),coro_effect>) : <app_store,browser_host,read<global>,write<global>,div> ()
  val next = mask<read<global>> { mask<write<global>> { action() } }
  store_dialog_step(next)

fun run_launch_async_task(channel : string, flow : () -> <async_task|coro_effect> ()) : <app_store,browser_host,read<global>,write<global>,div> ()
  val prev = find_async_entry(!async_tasks_ref, channel)
  match prev
    Just(entry) -> {
      browser_cancel_timer(async_timer_key(channel))
      async_tasks_ref := remove_async_entry(!async_tasks_ref, channel)
      val _ = mask<read<global>> { mask<write<global>> { cancel_async_step(entry.step, "superseded") } }
      ()
    }
    Nothing -> ()
  val next_token = !async_token_ref + 1
  async_token_ref := next_token
  val next_step = mask<read<global>> { mask<write<global>> { start_async_task(flow) } }
  schedule_async_step(channel, next_token, next_step)

fun with_coroutine_host(action : () -> <coroutine_host,app_store,browser_host,div|e> a) : <app_store,browser_host,read<global>,write<global>,div|e> a
  with handler
    fun launch_dialog_flow(flow) {
      run_dialog_resume(fn() start_dialog_flow(flow))
    }
    fun respond_dialog_confirm(accepted) {
      match !dialog_step_ref
        Just(step) -> run_dialog_resume(fn() resume_dialog_confirm(step, accepted))
        Nothing -> ()
    }
    fun respond_dialog_prompt(answer) {
      match !dialog_step_ref
        Just(step) -> run_dialog_resume(fn() resume_dialog_prompt(step, answer))
        Nothing -> ()
    }
    fun dismiss_dialog_flow() {
      match !dialog_step_ref
        Just(step) -> run_dialog_resume(fn() dismiss_dialog_step(step))
        Nothing -> ()
    }
    fun launch_async_task(channel, flow) {
      run_launch_async_task(channel, flow)
    }
  mask<read<global>> { mask<write<global>> { action() } }

fun handle_coro_async_payload(payload : string) : <app_store,browser_host,read<global>,write<global>,div> bool
  match split(payload, "|")
    ["coro-async-resolve", channel, token_text, result_payload] -> {
      match parse-int(token_text)
        Just(token) -> match find_async_entry(!async_tasks_ref, channel)
          Just(entry) ->
            if active_async_entry/token(entry) == token then {
              async_tasks_ref := remove_async_entry(!async_tasks_ref, channel)
              val next_step = mask<read<global>> { mask<write<global>> { resolve_async_step(entry.step, result_payload) } }
              schedule_async_step(channel, token, next_step)
              True
            } else True
          Nothing -> True
        Nothing -> False
    }
    _ -> False

fun with_browser(action : () -> <browser_host,request_bridge_resource,coroutine_host,app_store,div|e> a) : <app_store,read<global>,write<global>,div|e> a
  with fun request_bridge_resource(payload, delay) browser_schedule_click(payload, delay)
  with_browser_host {
    with_coroutine_host(action)
  }

fun with_browser_dom_fx(action : () -> <dom_fx,read<global>,io|e> a) : <read<global>,io|e> a
  with handler
    fun fx_focus(marker) browser_focus(!root_id_ref, marker)
    fun fx_flash(marker, class_name) browser_flash_marker(!root_id_ref, marker, class_name)
    fun fx_log(message) browser_log(message)
    fun fx_schedule_timer(timer_key, delay_ms, payload) browser_schedule_timer(timer_key, delay_ms, payload)
    fun fx_cancel_timer(timer_key) browser_cancel_timer(timer_key)
  action()

fun log_effect_error(message : string) : <dom_fx,io> ()
  fx_log("[explore-react effect] " ++ message)

fun run_pending_effects_loop(items : list<scheduled_effect>, registry : list<registered_effect>) : <dom_fx,io> list<registered_effect>
  match items
    Nil -> registry
    Cons(item, rest) -> {
      val next_registry = run_scheduled_effect(registry, item, log_effect_error)
      run_pending_effects_loop(rest, next_registry)
    }

fun run_pending_effects(items : list<scheduled_effect>, registry : list<registered_effect>) : _e list<registered_effect>
  try(
    fn() with_browser_dom_fx(fn() run_pending_effects_loop(items, registry)),
    fn(problem) {
      browser_log("[explore-react effect] " ++ problem.message)
      registry
    })

fun log_registry_warnings(messages : list<string>) : _e ()
  match messages
    Nil -> ()
    Cons(message, rest) -> {
      browser_log("[explore-react listener] " ++ message)
      log_registry_warnings(rest)
    }

fun format_action(action : action_envelope) : string
  action.source ++ ":" ++ action.target ++ " " ++ action.schema ++ "@" ++ action.version.show ++ " " ++ action.payload

fun take_items<a>(items : list<a>, limit : int) : list<a>
  if limit <= 0 then Nil
  else match items
    Nil -> Nil
    Cons(head, rest) -> Cons(head, take_items(rest, limit - 1))

fun record_recent_actions(frame : runtime_frame, actions : list<action_envelope>) : <div> runtime_frame
  if is-empty(actions) then frame
  else {
    val lines = map(actions, format_action)
    val owner = runtime_frame/owner(frame)
    val next_log = take_items(lines ++ owner.recent_actions, 24)
    current_runtime_frame(owner(recent_actions = next_log), runtime_frame/runtime_tree(frame))
  }

fun log_observed_actions(actions : list<action_envelope>) : _e ()
  match actions
    Nil -> ()
    Cons(action, rest) -> {
      browser_log("[explore-react action] " ++ format_action(action))
      log_observed_actions(rest)
    }

fun commit(frame : runtime_frame) : _e ()
  val previous_frame = !frame_ref
  val previous_handlers = !handlers_ref
  val (next_frame, next_tree, pending_effects, next_handlers) =
    run_runtime_render(frame, fn(owner) render_app_with_runtime(Just(runtime_frame/owner(previous_frame)), owner, demo_test_results()))
  val next_model = runtime_frame/owner(next_frame)
  val patches = diff_node("0", !tree_ref, next_tree)
  apply_patches(!root_id_ref, patches)
  browser_set_hash(next_model.route_name)
  frame_ref := next_frame
  tree_ref := next_tree
  handlers_ref := next_handlers
  log_registry_warnings(event_registry/warnings(next_handlers))
  log_registry_warnings(event_registry_semantic_warnings(previous_handlers, next_handlers))
  effect_registry_ref := run_pending_effects(pending_effects, !effect_registry_ref)

fun next_click_frame(payload : string, frame : runtime_frame, handlers : event_registry<app_event_effect>) : <read<global>,write<global>,div> (runtime_frame, list<action_envelope>)
  match find_registered_click(handlers, payload)
    Just(found_click) -> run_runtime_action_observed(frame, fn() with_browser(fn() run_registered_click(found_click)))
    Nothing -> run_runtime_action_observed(frame, fn() {
      if complete_unmounted_presence_exit(payload) then ()
      else with_browser_host {
        if handle_coro_async_payload(payload) then ()
        else with_browser(fn() write_model(controller/dispatch_click(payload, read_model())))
      }
    })

fun next_input_frame(channel : string, value : string, frame : runtime_frame, handlers : event_registry<app_event_effect>) : <read<global>,write<global>,div> (runtime_frame, list<action_envelope>)
  match find_registered_input(handlers, channel)
    Just(found_input) -> run_runtime_action_observed(frame, fn() with_browser(fn() run_registered_input(found_input, value)))
    Nothing -> run_runtime_action_observed(frame, fn() with_browser(fn() write_model(controller/dispatch_input(channel, value, read_model()))))

fun dispatch_click(payload : string) : _e ()
  val frame = !frame_ref
  val handlers = !handlers_ref
  val (next_frame, actions) = next_click_frame(payload, frame, handlers)
  log_observed_actions(actions)
  commit(record_recent_actions(next_frame, actions))

fun dispatch_input(channel : string, value : string) : _e ()
  val frame = !frame_ref
  val handlers = !handlers_ref
  val (next_frame, actions) = next_input_frame(channel, value, frame, handlers)
  log_observed_actions(actions)
  commit(record_recent_actions(next_frame, actions))

pub fun dispatch_click_bridge(payload : string) : _e ()
  dispatch_click(payload)

pub fun dispatch_input_bridge(channel : string, value : string) : _e ()
  dispatch_input(channel, value)

pub fun dispatch_route_bridge(route_name : string) : _e ()
  val frame = !frame_ref
  commit(current_runtime_frame(runtime_frame/owner(frame)(route_name = normalize_route(route_name)), runtime_frame/runtime_tree(frame)))

pub fun export_state_snapshot_bridge() : _e string
  encode_state_snapshot(runtime_frame/runtime_tree(!frame_ref))

pub fun dispose_runtime_bridge() : _e ()
  dialog_step_ref := Nothing
  (!async_tasks_ref).foreach fn(entry) browser_cancel_timer(async_timer_key(entry.channel))
  async_tasks_ref := Nil
  val next_registry = try(
    fn() with_browser_dom_fx(fn() dispose_effect_registry(!effect_registry_ref, log_effect_error)),
    fn(problem) {
      browser_log("[explore-react effect] " ++ problem.message)
      Nil
    })
  effect_registry_ref := next_registry

pub fun boot_with_snapshot(root_id : string, snapshot : string) : _e ()
  dispose_runtime_bridge()
  root_id_ref := root_id
  set_root_id(root_id)
  attach_events(root_id)
  val start_model = initial_model()(route_name = normalize_route(browser_hash()))
  val restored_runtime_tree = decode_state_snapshot(snapshot)
  val (next_frame, tree, pending_effects, handlers) =
    run_runtime_render(
      current_runtime_frame(start_model, restored_runtime_tree),
      fn(owner) render_app_with_runtime(Nothing, owner, demo_test_results()))
  val next_model = runtime_frame/owner(next_frame)
  frame_ref := next_frame
  tree_ref := tree
  handlers_ref := handlers
  mount_html(root_id, render_node("0", tree))
  browser_set_hash(next_model.route_name)
  log_registry_warnings(event_registry/warnings(handlers))
  effect_registry_ref := run_pending_effects(pending_effects, !effect_registry_ref)

pub fun boot(root_id : string) : _e ()
  boot_with_snapshot(root_id, "")
