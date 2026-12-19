# Koka Algebraic Effects in a React-like UI

> This repository is an AI-generated and AI-assisted research prototype. It is
> intended for experimentation, not as a production-ready framework or starter.

This repo explores a React-like component runtime in Koka, with Algebraic
Effects used for real non-local control flow (`ctl` Suspense & Error Boundary),
dynamic Context (`effect val`), owner-free component composition (`react<e>`),
testable `dom_fx` side effects, and fine-grained host capabilities.

## Start with component authoring

Ordinary components need one framework import:

```koka
import explore/react
```

This entry re-exports four modules: `core`, `action`, `state`, and `boundary`
(advanced `runtime`, `inspection`, and `renderer` remain explicit host/test
imports).

Run the two standalone examples before opening the browser showcase:

```bash
yarn example:first-component
koka --target=jsnode --builddir=.koka-example --execute examples/algebraic_effects/main.kk
yarn dev
```

Learn the normal path as five concepts:

1. **Elements:** positional content + flat labelled attributes/events (`div`, `button`, `input_text`, `empty`, table/code/layout helpers).
2. **Boundaries & Lifecycle:** `component(group, key) { ... }`, `components(...)`, and `feature_root(group, key) { ... }` protected by `with finally` against `ctl` aborts.
3. **State & Events:** `use_local("name", initial)` for zero-boilerplate UI state (`bool`/`int`/`string` HMR codecs included), `use_store(spec, initial = ...)` for observable/replayable state, and unified owner-free `on_click` / `on_input` / `on_enter`.
4. **Algebraic Control Flow:** `suspense` / `suspense_with` / `transition_suspense` (`ctl suspend`), `error_boundary` / `guard_render` (`ctl fail_render`), and native `effect val` Context (`current_theme`, `current_density`, `current_filter`).
5. **Side Effects:** `state_effect` / `state_resource` with testable `dom_fx` (`fx_focus`, `fx_flash`, `fx_log`) and orthogonal host effects (`audit_log`, `confirm_prompt`, `clock`, `timer`, `current_operator`, `lab_api`).

Start with the bilingual [component quick start](docs/quick-start.md), then use
the [one-page component author API](docs/component-authoring.md) as the normal
reference. When an error interrupts that path, use the bilingual
[component error and diagnosis cookbook](docs/component-error-cookbook.md).
Persistent feature identity, recovery, and cross-domain/local transitions are
introduced only when needed:

- [component lifecycle](docs/component-lifecycle.md)
- [effect lifecycle](docs/effect-lifecycle.md)
- [store recovery](docs/store-recovery.md)
- [action/store transitions](docs/action-store-transitions.md)

The current design deliberately separates two kinds of state:

- domain state lives in the application `model` and changes through typed
  feature actions;
- component state lives in a framework-owned runtime tree and changes through
  typed, serializable store actions.

That split keeps business data serializable and inspectable while allowing
component drafts, expanded rows, and other transient UI state to survive a
JavaScript hot replacement or be restored from `localStorage`.

## Current component model

| React idea | This repo in Koka |
| --- | --- |
| view function | a function returning a `react<e> vnode` (generic) or `app_view vnode` (app-level) expression |
| keyed component instance | `component(...)` / `components(...)` |
| reusable persistent feature | an exported component owns `feature_root(...)` and may expose labelled `key`; app singletons keep a fixed identity |
| app runtime | one `run_component(group = ..., key = ..., render = ...)` call at the integration boundary, wrapped in `portal_host { ... }` |
| simple local UI state | `(value, set_value) = use_local("name", initial)` (`bool`/`int`/`string` HMR codecs included) |
| local reducer | `(state, dispatch) = use_store(spec, initial=...)` |
| unified event binding | `on_click("name") { ... }` / `on_input("name") fn(v) { ... }` / `on_enter("name") { ... }` |
| suspense & error boundary | `suspense_with` / `transition_suspense` (`ctl suspend`) & `error_boundary` (`ctl fail_render`) |
| portals & presence motion | `create_portal` / `portal_host` / `isolate_portals` & `use_presence` (cancellable `dom_fx` timers) |
| post-render effect | `state_effect("name", deps) { ... }` |
| managed effect resource | `state_resource(name=..., deps=..., cleanup=..., action=...)` |
| testable DOM side effects | `dom_fx` (`fx_focus`, `fx_flash`, `fx_log`, `fx_schedule_timer`, `fx_cancel_timer`) |
| Context-like value | a Koka `effect val` + `with val` (e.g., `current_theme`, `current_density`, `current_filter`) |
| browser/service capability | fine-grained Koka effects (`audit_log`, `confirm_prompt`, `clock`, `timer`, `current_operator`, `lab_api`) |
| test double | an alternate effect handler |

The goal is not API compatibility with React. The useful parts of its mental
model are retained—plain functions, immutable state, stable keyed identity,
and actions—while serialization and capability boundaries are made explicit.

## What component code looks like

Element content is positional. Common attributes and events are flat labelled
arguments, so call sites do not need an `attrs` or `children` wrapper:

```koka
val (Incident_local_state(expanded, draft), dispatch) =
  use_store(incident_local_store, initial = Incident_local_state(False, ""))

article([
  strong(item.title, class = "incident-title"),
  button(
    if expanded then "Collapse" else "Expand",
    class = "button",
    click = on_click("toggle-expanded") {
      dispatch(Toggle_incident)
    }),
  input_text(
    draft,
    class = "input incident-input",
    input = on_input("draft-input") fn(value) {
      dispatch(Change_incident_draft(value))
    },
    placeholder = "Local reply draft..."),
], key = "incident-" ++ iid.show, class = "incident-card")
```

Public view components follow the same props rule as elements: one primary
domain value stays positional, while callbacks and configuration are labelled.
For example, Search exposes `on_input = ...`, `on_submit = ...`, and
`on_select = ...`; it does not ask callers to manufacture raw DOM payloads or
know which listener registry path the framework assigns.

Generic reusable components stay polymorphic over their event effect `e`
(`react<e> vnode`) so they run standalone in Node and embed directly in any app
with zero adapters. App-specific views use one alias, `app_view`, instead of
listing `hook_scope`, state-tree access, scheduled effects, the listener
registry, and `portal` in every view file.

A function call alone does not create component identity. A stateful reusable
child is evaluated inside `component(...)` or `components(...)`; a persistent
top-level feature establishes `feature_root(...)`. Pure view helpers can remain
ordinary function calls because they do not need their own lifecycle.

Component boundaries use Koka's trailing-lambda syntax—
`feature_root("todo", key) { ... }` and `component("tasks", key) { ... }`—so
lifecycle-bearing code is visually distinct from an ordinary view helper.
Component props and element attributes remain flat labelled arguments.

For repeated children, `components(...)` owns the keyed component boundary:

```koka
fun incident_grid(lab : workflow_lab) : app_view vnode
  div(
    components(
      lab.incidents,
      group = "incidents",
      key = fn(item) incident/id(item).show,
      render = incident_card),
    class = "incident-grid")
```

This is more than a shorter `map`: the `group + key` pair determines the stable
scope used by the child component's state, effects, and named listeners.

An exported feature component owns its stable absolute root and still composes
as a `vnode` expression:

```koka
pub fun todo_panel(
  panel_state : todo_panel_state,
  key : string = "panel"
) : app_view vnode
  feature_root("todo", key) {
    panel(
      [...],
      key = feature_key())
  }
```

Layouts therefore compose components as ordinary values, without receiving or
merging runtime tuples:

```koka
section([
  route_bar(item),
  todo_panel(todo_panel_state_of(item)),
  lab_panel(item),
])
```

The default key preserves the normal singleton path `todo/panel`. Rendering a
second instance gives it an independent component runtime scope:

```koka
todo_panel(todo_panel_state_of(item), key = "compact")
```

That key isolates local stores, effects, listeners, and DOM effect markers.
Domain data is still shared when both instances receive values derived from the
same application model, just as two controlled React components can receive the
same props. `feature_root(...)` installs opaque ambient identity, so descendants
derive a sibling VDOM key with `feature_key()` and a DOM effect marker with
`feature_marker(name)` without receiving `panel_key` props. The default instance
keeps its established browser names; additional instances receive a
group-prefixed name automatically.

Key segments use collision-free URI encoding. Existing non-empty slugs and
numeric IDs keep their established runtime paths. Snapshots created with the
older ambiguous encoding for empty, underscore-leading, or reserved-character
keys fall back to the component's initial value once; current application keys
are unaffected.

## Component lifecycle

Persistent features and ordinary keyed children deliberately have different
unmount behavior:

| Boundary | When it is not rendered | State policy |
| --- | --- | --- |
| `component(...)` / `components(...)` | its current feature still renders | release the child state branch |
| `feature_root(...)` | the whole feature is absent | retain the feature snapshot |
| `reset_feature(...)` | integration explicitly resets a feature | release the complete feature branch |

Each rendered feature records which ordinary child scopes it visited. At the
end of that feature render, old child markers that were not visited are swept
together with their state and effect metadata. If the feature itself is not
rendered—for example after changing routes—no sweep runs for it, so its state
can still return after route navigation, HMR, or a reload.

This means filtering an item out of a still-mounted feature has normal unmount
semantics and clears that item's local state. Domain reducers only remove
domain entities; they do not reconstruct component paths for cleanup.

The complete lifecycle contract, marker format, migration behavior, and usage
guidance are documented in
[`docs/component-lifecycle.md`](docs/component-lifecycle.md).

Only the app integration boundary installs the runtime and portal host:

```koka
run_component(
  group = "app",
  key = "root",
  render = fn() {
    portal_host {
      val shell_node = render_layout(item, results)
      val _dialog_portal = dialog_overlay(item)
      shell_node
    }
  })
```

The explicit `group + key` remains intentional. Unlike React, an ordinary Koka
function call does not create a fiber identity that the runtime can recover
implicitly across list reordering or hot replacement. Keeping feature roots
absolute also preserves existing snapshot paths when a panel moves in the
layout.

The single runtime collects listeners and scheduled effects in component
evaluation order (shell, active feature tree, then overlay). Components should
not use cross-component effect ordering as a data dependency.

## Typed component stores

Component-local state uses one reducer-backed store rather than several direct
setters. A store combines:

- a state type;
- a serializable action type;
- one pure update function;
- one explicit recovery choice at the store definition.

```koka
pub struct task_editor_state(editing : bool, draft : string)

pub type task_editor_action
  Begin_edit(title : string)
  Change_draft(value : string)
  Finish_edit
  Cancel_edit(title : string)

fun reduce_task_editor(current : task_editor_state, action : task_editor_action)
  match action
    Begin_edit(title) -> Task_editor_state(True, title)
    Change_draft(value) -> Task_editor_state(True, value)
    Finish_edit -> current(editing = False)
    Cancel_edit(title) -> Task_editor_state(False, title)

pub val task_editor_store : store_spec<task_editor_state,task_editor_action> = replay_store(
  name = "editor",
  action_codec = Action_codec(
    schema = "todo/task-editor-action",
    version = 1,
    decode = decode_task_editor_action,
    encode = encode_task_editor_action),
  replay = fn(action) {
    match action
      Begin_edit(_) -> Replay_start
      Change_draft(_) -> Replay_replace("draft")
      Finish_edit -> Replay_reset
      Cancel_edit(_) -> Replay_reset
  },
  reduce = reduce_task_editor)
```

Store definitions use labelled fields deliberately. `name` owns runtime
identity, `action_codec` owns the observable wire action, and `reduce` is the
pure transition. `replay` declares a bounded editor session: begin replaces an
old session, repeated draft changes replace the same stable slot, and
finish/cancel return to the call site's latest `initial` value.

Use `snapshot_store(...)` when state cannot be safely represented by
`Replay_start` / `Replay_replace(slot)` / `Replay_reset`. Counters, arbitrary
toggle history, and accumulative collections normally keep an explicit state
codec. The runtime never truncates arbitrary actions because doing so can
change reducer semantics.

The component-facing call mirrors React's reducer pair:

```koka
val (Task_editor_state(editing, draft), dispatch) = use_store(
  task_editor_store,
  initial = Task_editor_state(False, item.title))
```

Controls emit typed store actions directly inside unified owner-free event
callbacks without reading or writing the runtime tree:

```koka
input_text(
  draft,
  input = on_input("draft-input") fn(value) {
    dispatch(Change_draft(value))
  })

button(
  "Expand",
  click = on_click("toggle-expanded") {
    dispatch(Toggle_incident)
  })
```

The required codecs are defined once beside the store. They are not passed
through every component call. Explicit scope/path/tree access is reserved for
framework and testing code. See
[`docs/store-recovery.md`](docs/store-recovery.md) for the recovery decision,
replay modes, migration behavior, and complete examples.

Feature render and panel APIs return only `vnode`. The app boundary owns the
runtime tree through `runtime_frame`, and one `run_component(...)` pass collects
state, scheduled effects, portals, and listeners for the full tree. Parent views
also avoid inspecting child stores; state needed by a parent should be promoted
to domain state instead of read back from a child's local cell.

For zero-boilerplate UI state (`bool`, `int`, `string`) that does not need a
custom action codec, use `val (open, set_open) = use_local("open", False)` — it
persists automatically across Vite HMR snapshots. When state changes represent
observable/replayable business or editor actions, define a typed store with
`snapshot_store(...)` or `replay_store(...)`.

When a domain action needs a current component value, the component puts that
value into the serializable action and performs both updates in order inside
the same event block. The domain workflow never looks the child store up by
scope:

```koka
val save_edit = fn() {
  dispatch_task(Save_task(draft))
  if draft != "" then dispatch_editor(Finish_edit) else ()
}

input_text(draft, enter = on_enter("save-edit", save_edit))
button("Save", click = on_click("save-edit", save_edit))
```

Sharing a single `save_edit` closure keeps click and Enter aligned without a
family of wrapper helpers. It always sends the complete domain action first; the
`if` branch only guards the follow-up local store transition. See
[`docs/action-store-transitions.md`](docs/action-store-transitions.md) for the
decision guide and ordering contract.

## Listener identity and event dispatch

State and listener identity use stable component scopes. Listeners add an event
kind and a semantic name through one unified owner-free surface:

```koka
on_click("set-done") { dispatch_filter(Set_filter("done")) }
on_input("change-query") fn(q) { dispatch_search(Change_search_query(q)) }
on_enter("add-task") { dispatch_task(Add_task(draft)) }
```

Because callbacks express domain writes through effects (such as `app_store` /
`emit_*`) and local updates through `set_*` / store `dispatch`, components no
longer thread `owner -> owner` forwarding closures through every element.

At render time `run_event_registry(...)` collects typed Koka callbacks and
returns small listener tokens to the VDOM. `render_node(...)` serializes those
tokens into `data-k-click`, `data-k-input`, or `data-k-enter`. The JavaScript
host only delegates DOM events back to the current Koka registry.

The registry reports duplicate listener ids and semantic drift. This makes
conditional rendering safer without relying on listener call order.

## Portals, Presence animations, and keyed patching

Overlays and notifications use an algebraic `portal` effect handled once at the
app root by `portal_host`:

- `create_portal(id, layer, node)` lifts Modals, Drawers, and Toasts out of
  `overflow: hidden` ancestors into permanent `__portal_overlays` /
  `__portal_toasts` containers.
- `isolate_portals { ... }` buffers portals inside `suspense` /
  `error_boundary` and discards them on `ctl` abort so no ghost overlay leaks.
- `ui_modal` and `ui_drawer` accept a lazy `body : () -> react<e> list<vnode>`
  and emit their own portal before forwarding `collect_portals(body)`, ensuring
  nested overlays always stack above their parent with LIFO `Escape` dismissal.
- `use_presence(open, duration_ms = ...)` combines `use_local`,
  `state_resource`, and cancellable `dom_fx` timers (`fx_schedule_timer` /
  `fx_cancel_timer`) so exiting overlays keep their live DOM node and content
  mounted during CSS exit animations (no imperative `cloneNode` snapshots).
- Keyed `sync-children` patches in `explore/react/renderer.kk` and
  `runtime/inline/dom.js` insert, remove, and reorder keyed siblings without
  recreating stationary DOM nodes or interrupting active CSS animations.

## Serializable action observation

Domain actions and component-store actions now cross the same observation
boundary. Each dispatch emits an `action_envelope` containing only serializable
data:

```koka
Action_envelope(
  source = "domain",       // or "component"
  target = "todo/tasks/2",
  schema = "todo/task-action",
  version = 2,
  payload = "e")
```

`source` describes ownership, `target` identifies the domain or component
scope, and `schema + version + payload` are owned by the typed action codec. A
single user event may emit more than one envelope. For example, starting a Todo
edit emits the domain intent first and then the component editor-store action.

The observation point is an Algebraic Effect. `capture_actions(...)` gives
tests and other hosts the ordered envelopes without coupling reducers to a
logger. The browser runtime uses `run_runtime_action_observed(...)` to log the
same stream, while `run_runtime_action(...)` deliberately handles and discards
it for callers that do not need observation.

This observation stream is an intent log, not a general replay engine. Dispatch
is observed before the reducer/workflow runs, so an action remains visible even
when confirmation rejects it. A component may explicitly choose
`replay_store(...)`; that store persists only its own scoped pure actions and
does not consume the observation stream. Replaying actions that invoke browser
or service effects still needs a separate policy for permissions,
deduplication, and recorded responses.

## State snapshots, HMR, and reloads

The component runtime tree is encoded with a `respo/runtime-snapshot|1`
top-level header followed by versioned `state_entry` values. The envelope
version owns the transport format; every entry still owns its stable path,
schema, version, and payload. Restore behavior is defensive:

- the decoder still accepts the legacy headerless four-field format;
- unknown or malformed envelope versions safely restore an empty runtime tree;
- a malformed entry is skipped without discarding other valid entries;
- unknown schemas and unsupported versions fall back to the store's initial
  value;
- component state is restored only when its keyed scope and store schema still
  match;
- replay stores use `respo/replay:<action-schema>` entries and rebuild state
  from the current `initial` plus decoded component actions;
- `respo/component-scope` metadata preserves ordinary-child ownership across
  HMR/reload so stale child branches can be swept on the next feature render.

`src/main.js` keeps using the existing
`koka-respo:component-state:v1` localStorage key so legacy values remain
discoverable; future wire-format evolution belongs to the snapshot envelope.
Writes are coalesced with
`requestAnimationFrame`, then flushed synchronously at the important
boundaries:

- before accepting a replacement Koka runtime;
- during Vite HMR disposal;
- on `pagehide`.

The replacement runtime boots from that snapshot, so transient component state
usually survives generated JavaScript replacement. A normal page load restores
the last snapshot from `localStorage`.

This is a best-effort development and recovery mechanism, not a persistence
contract for domain data. Domain data should still have its own application
storage and migration strategy.

## Where Algebraic Effects help

Algebraic Effects are most useful here as capability boundaries, not as a way
to hide the component state tree.

Browser or service operations can be declared directly:

```koka
pub effect fun confirm_action(message : string) : bool
pub effect fun wait_ms(delay : int) : ()
pub effect val current_operator : string
```

Reducers and workflows expose those requirements in their effect rows. The
browser installs production handlers; tests install deterministic handlers for
confirmation, time, network-like responses, audit, and context values. The
business flow itself does not need a mock-specific rewrite.

For local state, effects provide the runtime read/write capability, while the
public component API remains `use_store` plus typed actions. Using effects
alone would not solve identity, serialization, versioning, or HMR restoration;
the typed store and snapshot layers handle those concerns.

## JavaScript boundary

JavaScript remains intentionally thin:

- delegated DOM events;
- DOM mounting and patch application;
- hash reads and writes;
- snapshot persistence and HMR hand-off;
- browser-only capabilities such as confirmation and wall-clock access.

View description, store reducers, registry dispatch, state-tree operations,
diffing, and patch planning remain in Koka.

## Repository map

- `app.kk`: small exported browser bridge.
- `explore/react.kk`: single author import re-exporting `core`, `action`,
  `state`, and `boundary`.
- `explore/react/core.kk`: VDOM types and flattened element constructors.
- `explore/react/action.kk`: serializable action codecs, envelopes, and the
  observation effect.
- `explore/react/state.kk`: component scopes, `use_local`, typed stores,
  unified listeners, `dom_fx`, `use_presence`, effects, and lifecycle authoring.
- `explore/react/boundary.kk`: `ctl`-based `suspense`, `error_boundary`, and
  algebraic `portal` boundaries (`portal_host`, `isolate_portals`).
- `explore/react/runtime.kk`: host-only registered callback execution,
  scheduled effects, and snapshot transport.
- `explore/react/inspection.kk`: read-only VDOM/event-registry/runtime queries
  for tests and devtools.
- `explore/react/renderer.kk`: rendering, diffing, keyed `sync-children`, and
  patch planning.
- `ui/*`: Ant Design-inspired reusable component library (`theme`, `components`,
  `form`, `display`, `overlay`).
- `examples/first_component/*` and `examples/algebraic_effects/main.kk`:
  runnable authoring and algebraic control-flow examples.
- `docs/quick-start.md` and `docs/component-authoring.md`: progressive
  component tutorial and the compact preferred API.
- `demo/showcase.kk` and `demo/templates/*`: multi-page showcase site, Admin
  CRUD Console, and Release Deployment Wizard.
- `demo/*`: application shell, features, actions, stores, and workflows.
- `demo/runtimeframe.kk`: pairs the domain model with the framework runtime tree
  and runs render/action transitions at the app boundary.
- `runtime/*`: DOM and system FFI only (including keyed `_sync_children` and
  cancellable timer registry).
- `src/main.js`: Vite host, event bridges, HMR, and snapshot persistence.

Recommended reading order:

1. `examples/first_component/component.kk`
2. `explore/react/boundary.kk`
3. `explore/react/state.kk`
4. `ui/overlay.kk`
5. `demo/templates/crud.kk`
6. `demo/todo/state.kk` and `demo/todo/view.kk`
7. `demo/runtimeframe.kk`
8. `boilerplate/browserapp.kk`, `app.kk`, and `src/main.js`

## Run locally

The project uses Yarn Berry and expects Koka to be available on `PATH`.

```bash
yarn example:first-component
yarn dev
yarn test:koka
yarn check
yarn build
```

- `yarn example:first-component` runs the standalone owner-free component example.
- `yarn dev` compiles Koka, then starts Vite.
- `yarn test:koka` runs the Koka-side regression suite without a browser.
- `yarn check` checks the author import boundary, runs `example:first-component`,
  compiles Koka, and runs the production Vite build.
- `yarn build` compiles Koka and performs the production Vite build.

## Takeaway

The current experiment combines three ideas:

1. React-like plain function components and keyed identity.
2. Reducer-backed, serializable local stores for component interaction.
3. A shared serializable observation stream for domain and component actions.
4. Algebraic Effects for explicit runtime and environment capabilities.

The useful question is not whether this can reproduce React API-for-API. It is
whether typed effects and serializable actions can make component boundaries,
testing, hot replacement, and agent-driven state changes easier to reason
about without making feature code noisy.
