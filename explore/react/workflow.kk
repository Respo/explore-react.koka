module explore/react/workflow

import explore/react/boundary

// Resumable one-shot `ctl` workflows for interactive UI coroutines and
// structured async pipelines with deterministic `with finally` cancellation.
//
// Unlike `suspense` and `render_error` in `boundary.kk` (which abort a render
// subtree without resuming), `user_dialog` and `async_task` suspend into
// explicit trampoline steps (`dialog_step` / `async_step`) and resume directly
// at the suspension point when the user responds or an async timer/fetch lands.

// ============================================================================
// 1. Interactive Dialog Coroutine (`user_dialog`)
// ============================================================================

pub struct confirm_request
  title : string
  message : string
  confirm_label : string = "Confirm"
  cancel_label : string = "Cancel"

pub struct prompt_request
  title : string
  message : string
  default_value : string = ""
  placeholder : string = ""
  confirm_label : string = "Submit"
  cancel_label : string = "Cancel"

pub effect user_dialog
  ctl ask_confirm(request : confirm_request) : bool
  ctl ask_prompt(request : prompt_request) : maybe<string>

pub type dialog_step<a,e::E>
  Dialog_done(value : a)
  Dialog_await_confirm(request : confirm_request, resume_with : (bool) -> e dialog_step<a,e>)
  Dialog_await_prompt(request : prompt_request, resume_with : (maybe<string>) -> e dialog_step<a,e>)

pub fun start_dialog_flow<a,e::E>(action : () -> <user_dialog|e> a) : e dialog_step<a,e>
  with handler
    return(x) Dialog_done(x)
    ctl ask_confirm(req) Dialog_await_confirm(req, fn(answer) resume(answer))
    ctl ask_prompt(req) Dialog_await_prompt(req, fn(answer) resume(answer))
  action()

pub fun dialog_step_is_active<a,e::E>(step : dialog_step<a,e>) : bool
  match step
    Dialog_done(_) -> False
    _ -> True

pub fun resume_dialog_confirm<a,e::E>(step : dialog_step<a,e>, accepted : bool) : e dialog_step<a,e>
  match step
    Dialog_await_confirm(_, k) -> k(accepted)
    other -> other

pub fun resume_dialog_prompt<a,e::E>(step : dialog_step<a,e>, answer : maybe<string>) : e dialog_step<a,e>
  match step
    Dialog_await_prompt(_, k) -> k(answer)
    other -> other

pub fun dismiss_dialog_step<a,e::E>(step : dialog_step<a,e>) : e dialog_step<a,e>
  match step
    Dialog_await_confirm(_, k) -> k(False)
    Dialog_await_prompt(_, k) -> k(Nothing)
    other -> other

// Synchronous scripted handler for testing multi-step interactive flows
// without mounting any UI or modal state machine.
pub fun with_scripted_dialog<a,e::E>(
  confirms : list<bool>,
  prompts : list<maybe<string>>,
  action : () -> <user_dialog|e> a
) : e a
  var c_queue := confirms
  var p_queue := prompts
  with handler
    ctl ask_confirm(_req) {
      val answer = match c_queue
        Cons(head, rest) -> { c_queue := rest; head }
        Nil -> False
      resume(answer)
    }
    ctl ask_prompt(_req) {
      val answer = match p_queue
        Cons(head, rest) -> { p_queue := rest; head }
        Nil -> Nothing
      resume(answer)
    }
  action()

// ============================================================================
// 2. Structured Async Coroutine with Cancellation (`async_task`)
// ============================================================================

pub struct async_request
  kind : string
  key : string
  delay_ms : int

pub type async_signal
  Signal_ok(payload : string)
  Signal_cancel(reason : string)

pub effect async_task
  ctl await_signal(request : async_request) : async_signal
  ctl cancel_task(reason : string) : a

// Await an async resource. When cancelled while suspended, `cancel_task` runs
// inside the suspended stack so every `with finally` block unwinds deterministically.
pub fun await_fetch(kind : string, key : string, delay_ms : int) : <async_task> string
  match await_signal(Async_request(kind, key, delay_ms))
    Signal_ok(payload) -> payload
    Signal_cancel(reason) -> cancel_task(reason)

pub fun await_delay(delay_ms : int, label : string = "delay") : <async_task> ()
  match await_signal(Async_request("delay", label, delay_ms))
    Signal_ok(_) -> ()
    Signal_cancel(reason) -> cancel_task(reason)

// Runs `cleanup` if and only if the task is cancelled (not when suspending at
// `await_fetch` / `await_delay`), then re-raises `cancel_task` so outer
// cancellation handlers compose cleanly.
pub fun on_async_cancel<a,e::E>(
  cleanup : (string) -> e (),
  action : () -> <async_task|e> a
) : <async_task|e> a
  with override
    ctl await_signal(req) resume(await_signal(req))
    ctl cancel_task(reason) {
      mask<async_task> { cleanup(reason) }
      cancel_task(reason)
    }
  action()

pub type async_step<a,e::E>
  Async_done(value : a)
  Async_cancelled(reason : string)
  Async_waiting(request : async_request, resume_with : (async_signal) -> e async_step<a,e>)

pub fun start_async_task<a,e::E>(action : () -> <async_task|e> a) : e async_step<a,e>
  with handler
    return(x) Async_done(x)
    ctl await_signal(req) Async_waiting(req, fn(sig) resume(sig))
    ctl cancel_task(reason) Async_cancelled(reason)
  action()

pub fun async_step_is_waiting<a,e::E>(step : async_step<a,e>) : bool
  match step
    Async_waiting(_, _) -> True
    _ -> False

pub fun resolve_async_step<a,e::E>(step : async_step<a,e>, payload : string) : e async_step<a,e>
  match step
    Async_waiting(_, k) -> k(Signal_ok(payload))
    other -> other

pub fun cancel_async_step<a,e::E>(step : async_step<a,e>, reason : string = "cancelled") : e async_step<a,e>
  match step
    Async_waiting(_, k) -> k(Signal_cancel(reason))
    other -> other

// Switch-latest structured concurrency helper: cancels any in-flight task
// (unwinding its `with finally` blocks) before starting the replacement task.
pub fun switch_latest_task<a,e::E>(
  previous : maybe<async_step<a,e>>,
  action : () -> <async_task|e> a,
  reason : string = "superseded"
) : e async_step<a,e>
  match previous
    Just(prev) -> {
      val _ = cancel_async_step(prev, reason)
      start_async_task(action)
    }
    Nothing -> start_async_task(action)

// Synchronous virtual-clock / mock-fetcher handler for testing async pipelines
// without timers or manual request-id state machines.
pub fun with_mock_async<a,e::E>(
  fetcher : (async_request) -> e string,
  action : () -> <async_task|e> a
) : e maybe<a>
  with handler
    return(x) Just(x)
    ctl await_signal(req) resume(Signal_ok(fetcher(req)))
    ctl cancel_task(_reason) Nothing
  action()

// ============================================================================
// 3. Cooperative Time-Sliced Rendering (`render_scheduler`)
// ============================================================================

pub effect render_scheduler
  ctl yield_slice(label : string) : ()

pub type render_step<a,e::E>
  Render_done(value : a)
  Render_cancelled
  Render_paused(
    label : string,
    resume_with : () -> e render_step<a,e>,
    cancel_with : () -> e render_step<a,e>
  )

// Uses `raw ctl` so pausing retains the continuation without prematurely
// triggering inner `with finally` blocks. Call `cancel_render_step` to unwind
// and finalize an abandoned render cleanly.
pub fun start_cooperative_render<a,e::E>(action : () -> <render_scheduler|e> a) : e render_step<a,e>
  with handler
    return(x) Render_done(x)
    raw ctl yield_slice(label)
      Render_paused(
        label,
        fn() rcontext.resume(()),
        fn() rcontext.finalize(Render_cancelled))
  action()

pub fun resume_render_step<a,e::E>(step : render_step<a,e>) : e render_step<a,e>
  match step
    Render_paused(_, k, _) -> k()
    other -> other

pub fun cancel_render_step<a,e::E>(step : render_step<a,e>) : e render_step<a,e>
  match step
    Render_paused(_, _, cancel_k) -> cancel_k()
    other -> other

// Advance a cooperative render by at most `budget` yielded slices, returning
// either the completed value or the next paused continuation.
pub fun run_render_budget<a,e::E>(budget : int, step : render_step<a,e>) : e render_step<a,e>
  if budget <= 0 then step
  else list(1, budget).foldl(step, fn(acc, _) resume_render_step(acc))

pub fun with_sync_render<a,e::E>(action : () -> <render_scheduler|e> a) : e a
  with ctl yield_slice(_label) resume(())
  action()

// ============================================================================
// 4. Transactional State Updates (`transaction` + `ctl rollback`)
// ============================================================================

pub effect transaction
  ctl rollback(reason : string) : a

pub type tx_result<a>
  Tx_committed(value : a)
  Tx_rolled_back(reason : string)

pub fun guard_tx<e::E>(condition : bool, reason : string) : <transaction|e> ()
  if condition then () else rollback(reason)

// Snapshot state before running `action`. Any `rollback(reason)` aborts the
// remaining steps and restores the exact pre-transaction snapshot atomically.
pub fun with_transaction<s,a,e::E>(
  snapshot : () -> e s,
  restore : (s) -> e (),
  action : () -> <transaction|e> a
) : e tx_result<a>
  val before = snapshot()
  with handler
    return(x) Tx_committed(x)
    ctl rollback(reason) {
      restore(before)
      Tx_rolled_back(reason)
    }
  action()

// ============================================================================
// 5. Suspense + Async Resource Cache Loop (`resource_cache`)
// ============================================================================

pub struct resource_entry
  kind : string
  key : string
  payload : string

pub effect resource_cache
  fun lookup_resource(kind : string, key : string) : maybe<string>

fun find_resource_entry(entries : list<resource_entry>, target_kind : string, target_key : string) : maybe<string>
  match entries
    Nil -> Nothing
    Cons(entry, rest) ->
      if resource_entry/kind(entry) == target_kind && resource_entry/key(entry) == target_key then
        Just(resource_entry/payload(entry))
      else
        find_resource_entry(rest, target_kind, target_key)

pub fun put_resource_entry(entries : list<resource_entry>, target_kind : string, target_key : string, payload : string) : list<resource_entry>
  val filtered = entries.filter(fn(entry) not(resource_entry/kind(entry) == target_kind && resource_entry/key(entry) == target_key))
  Cons(Resource_entry(target_kind, target_key, payload), filtered)

pub fun with_resource_cache<a,e::E>(entries : list<resource_entry>, action : () -> <resource_cache|e> a) : e a
  with fun lookup_resource(kind, key) find_resource_entry(entries, kind, key)
  action()

// React 19 `use()`-style declarative resource read: returns the cached payload
// synchronously when present, or suspends via `ctl suspend` when missing.
pub fun use_resource<e::E>(kind : string, key : string, label : string = "") : <resource_cache,suspense|e> string
  match lookup_resource(kind, key)
    Just(payload) -> payload
    Nothing -> suspend(Suspend_request(kind, key, if label == "" then kind ++ ":" ++ key else label))

// Bridges `collect_suspensions` (render phase) with `async_task` (async phase):
// fetches every missing `suspend_request` in order and returns cache entries
// ready to feed back into `with_resource_cache`.
pub fun fetch_suspended_resources<e::E>(
  requests : list<suspend_request>,
  delay_ms : int = 200
) : <async_task,div|e> list<resource_entry>
  match requests
    Nil -> Nil
    Cons(req, rest) -> {
      val payload = await_fetch(req.resource_kind, req.resource_key, delay_ms)
      Cons(Resource_entry(req.resource_kind, req.resource_key, payload), fetch_suspended_resources(rest, delay_ms))
    }

// ============================================================================
// 6. Read-Tracking Auto-Memoization (`read_tracker`)
// ============================================================================

pub effect read_tracker
  fun track_read(key : string, version : int) : ()

pub struct memo_record<a>
  deps : list<(string, int)>
  value : a

pub fun track_and_capture<a,e::E>(action : () -> <read_tracker|e> a) : e memo_record<a>
  var recorded := Nil
  with return(x) Memo_record(reverse(recorded), x)
  with fun track_read(key, version) recorded := Cons((key, version), recorded)
  action()

fun deps_unchanged<e::E>(deps : list<(string, int)>, current_version : (string) -> e int) : e bool
  deps.all fn(item)
    val (key, ver) = item
    current_version(key) == ver

// Automatic dependency-free memoization: checks every `(key, version)` read
// during the previous execution and reuses `cached.value` when all match.
pub fun memo_reuse<a,e::E>(
  cached : maybe<memo_record<a>>,
  current_version : (string) -> e int,
  compute : () -> <read_tracker|e> a
) : e (memo_record<a>, bool)
  match cached
    Just(rec) ->
      if deps_unchanged(rec.deps, current_version) then (rec, True)
      else (track_and_capture(compute), False)
    Nothing -> (track_and_capture(compute), False)

// ============================================================================
// 7. Scoped Form Validation (`form_scope` + `with_form`)
// ============================================================================

pub struct field_error(field : string, message : string)

pub struct form_summary(valid : bool, errors : list<field_error>)

pub effect form_scope
  fun report_field_error(field : string, message : string) : ()

// Validate a field value inside `with_form`. Returns the error message ("" when
// valid) and automatically registers non-empty errors into the enclosing form.
pub fun validate_field<e::E>(field : string, message : string) : <form_scope|e> string
  if message != "" then report_field_error(field, message) else ()
  message

pub fun with_form<a,e::E>(render : () -> <form_scope|e> a) : e (a, form_summary)
  var errs := Nil
  with return(result) {
    val ordered = reverse(errs)
    (result, Form_summary(ordered.is-empty, ordered))
  }
  with fun report_field_error(field, message) {
    if message != "" then errs := Cons(Field_error(field, message), errs) else ()
  }
  render()

// ============================================================================
// 8. Multi-Shot `ctl` Variant Matrix (`variant_choice` + `collect_variants`)
// ============================================================================
// Unlike React Hooks (which cannot fork a single render pass), Koka's
// multi-shot `ctl` invokes `resume` once per option and collects the full
// Cartesian product of rendered variants from a single component expression.

pub effect variant_choice
  ctl choose<a>(options : list<a>) : a

pub fun collect_variants<a,e::E>(render : () -> <variant_choice|e> a) : e list<a>
  with handler
    return(x) [x]
    ctl choose(options) options.flatmap(fn(opt) resume(opt))
  render()
