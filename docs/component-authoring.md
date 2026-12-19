# Component author API

# 中文

普通业务组件只导入一个稳定入口：

```koka
import explore/react
```

该入口统一 re-export `core`、`action`、`state` 和 `boundary` 四个模块，覆盖下面 5 个核心概念。业务 view 不需要导入 `explore/react/runtime`、`explore/react/inspection` 或 `explore/react/renderer`。

所有通用组件对事件效应 `e` 保持多态（`: react<e> vnode`），无需绑定全局 `model` 类型，因此可以原样嵌入任意应用。

## 1. Elements

| 任务 | 推荐 API |
| --- | --- |
| container | `div/section/article/aside/header/nav/main_el/footer/ul/li/table_el/thead/tbody/tr/td(children, class = ..., key = ...)` |
| text element | `span/strong/p/h1/h2/h3/pre/code_el/th/td_text(text, class = ..., key = ...)` |
| empty placeholder | `empty()` |
| interaction | `button(text, click = ...)`, `input_text(value, input = ..., enter = ...)`, `textarea(value, input = ...)`, `a_link(text, href = ..., click = ...)` |
| uncommon DOM capability | `extra_attrs` / `extra_events` |

主要内容保持第一个位置参数；常用属性与事件压平为 labelled arguments。

## 2. Boundaries & Lifecycle

| 任务 | 推荐 API |
| --- | --- |
| ordinary keyed child | `component(group, key) { ... }` |
| keyed collection | `components(items, group = ..., key = ..., render = ...)` |
| persistent page feature | `feature_root(group, key) { ... }` |
| feature-owned VDOM/effect identity | `feature_key()` / `feature_marker(name)` |

`with_hook_scope` 与 `with_feature_scope` 使用 `with finally` 保护，当子树被 `ctl suspend` 或 `ctl fail_render` 中断时不会泄漏 scope 或误清理未访问的子组件。

## 3. State & Events（渐进式分层）

| 任务 | 推荐 API |
| --- | --- |
| 简单局部 UI 状态（零样板） | `val (open, set_open) = use_local("open", False)`（内置 `bool` / `int` / `string` codec，自动支持 HMR snapshot） |
| 可观测 / 可回放状态 | `snapshot_store(...)` / `replay_store(...)` + `val (state, dispatch) = use_store(spec, initial = ...)` |
| 统一无 `owner` 事件绑定 | `on_click("name") { ... }`、`on_enter("name") { ... }`、`on_input("name") fn(value) { ... }` |

事件回调统一通过代数效应更新局部状态（`set_*` / `dispatch`）或领域状态（应用侧 `app_store` / `emit_*`），不再手动透传 `owner -> owner` 闭包，也不再需要分裂的 event helper 家族。

## 4. Algebraic Control Flow（真正的 `ctl` 与动态作用域）

| 任务 | 推荐 API |
| --- | --- |
| Suspense 边界 | `suspense(fallback) { ... }` / `suspense_with(fn(req) ...) { ... }` |
| 资源挂起 | `await_resource(kind, key, label, ready, value)` / `await_maybe(kind, key, label, value)` |
| Stale-while-revalidate | `transition_suspense(stale, fn(req) ...) { ... }` |
| Error Boundary | `error_boundary(fn(err) ...) { ... }` |
| 渲染校验/中断 | `guard_render(cond, code, message, source)` / `unwrap_render(maybe_val, code, message, source)` |
| Context（动态作用域） | Koka 原生 `effect val` + `with val`（如 `ui/theme` 中的 `current_theme` / `current_density`） |

> 注意：在 Koka v3.2.3 中，带尾随 `{ ... }` block 的边界调用请将前置参数按位置传递（例如 `error_boundary(fn(err) ...) { ... }`），不要与 named arguments 混用。

## 5. Portals & Presence Motion

| 任务 | 推荐 API |
| --- | --- |
| 提升弹层到根节点 | `create_portal(id, layer, node)`（`Portal_popover` / `Portal_modal` / `Portal_drawer` / `Portal_toast`） |
| 根部统一挂载容器 | `portal_host { ... }`（永久挂载 `__portal_overlays` 与 `__portal_toasts`） |
| 收集 / 隔离嵌套弹层 | `collect_portals(body)` / `discard_portals { ... }` / `isolate_portals { ... }` |
| 声明式进退场状态机 | `use_presence(open, duration_ms = ..., on_exited = ...)` |
| 动效 class 与状态查询 | `presence_class(phase)` / `presence_is_exiting(phase)` |

> 嵌套弹层规则：`ui_modal` 与 `ui_drawer` 接收惰性 `body : () -> react<e> list<vnode>`，先 `emit_portal` 自身再转发 `collect_portals(body)`，保证父弹层在 DOM 中严格先于子弹层输出、`Escape` 按 LIFO 逐层关闭。

## 6. Side Effects & Host Capabilities

| 任务 | 推荐 API |
| --- | --- |
| render 后副作用 | `state_effect("name", deps) { ... }` |
| setup + cleanup 资源 | `state_resource(name = ..., deps = ..., cleanup = ..., action = ...)` |
| 可测试 DOM 副作用 | `dom_fx`：`fx_focus(marker)`、`fx_flash(marker, class)`、`fx_log(message)`、`fx_schedule_timer(key, delay_ms, payload)`、`fx_cancel_timer(key)` |
| 细粒度 host 效应 | 正交拆分的 `audit_log`、`confirm_prompt`、`clock`、`timer`、`current_operator`、`lab_api` |

## Showcase 与示例

- `yarn example:first-component`：可独立运行的 owner-free `disclosure_panel`（同一函数直接嵌入浏览器 showcase）。
- `koka --target=jsnode --builddir=.koka-example --execute examples/algebraic_effects/main.kk`：`suspense`、`error_boundary` 与 `effect val` Context 组合示例。
- `yarn dev`：Ant Design 风格的多页面展示站（Home / Components / Effects / Templates / Checks）。

# English

Ordinary business components import one stable entry:

```koka
import explore/react
```

It re-exports `core`, `action`, `state`, and `boundary`, covering five core concepts. Business views do not import `explore/react/runtime`, `explore/react/inspection`, or `explore/react/renderer`.

Generic components stay polymorphic over their event effect `e` (`: react<e> vnode`) with no global `model` coupling, so they drop into any app without adapters.

## 1. Elements

- Containers: `div/section/article/aside/header/nav/main_el/footer/ul/li/table_el/thead/tbody/tr/td(children, class = ..., key = ...)`
- Text elements: `span/strong/p/h1/h2/h3/pre/code_el/th/td_text(text, class = ..., key = ...)`
- Empty placeholder: `empty()`
- Controls: `button(text, click = ...)`, `input_text(value, input = ..., enter = ...)`, `textarea(value, input = ...)`, `a_link(text, href = ..., click = ...)`

## 2. Boundaries & Lifecycle

- `component(group, key) { ... }` for ordinary keyed children
- `components(items, group = ..., key = ..., render = ...)` for keyed collections
- `feature_root(group, key) { ... }` for persistent features (`feature_key()` / `feature_marker(name)` derive scoped identities)
- `with finally` unwinds scope stacks cleanly when a subtree aborts through `ctl suspend` or `ctl fail_render`.

## 3. State & Events

- `use_local(name, initial)` for zero-boilerplate UI state (`bool` / `int` / `string` codecs included, persisted across HMR snapshots)
- `use_store(spec, initial)` with `snapshot_store(...)` or `replay_store(...)` for observable/replayable state
- Unified owner-free event bindings: `on_click("name") { ... }`, `on_enter("name") { ... }`, `on_input("name") fn(value) { ... }`

## 4. Algebraic Control Flow

- Suspense: `suspense`, `suspense_with`, `transition_suspense`, `await_resource`, `await_maybe`, `collect_suspensions`
- Error Boundary: `error_boundary`, `guard_render`, `unwrap_render`
- Context: native Koka `effect val` + `with val` (e.g., `current_theme` and `current_density` in `ui/theme.kk`)

## 5. Portals & Presence Motion

- Portals: `create_portal(id, layer, node)`, `portal_host { ... }`, `collect_portals(body)`, `discard_portals { ... }`, `isolate_portals { ... }`
- Presence motion: `use_presence(open, duration_ms = ..., on_exited = ...)`, `presence_class(phase)`, `presence_is_exiting(phase)`
- Nested overlay rule: `ui_modal` and `ui_drawer` take a lazy `body : () -> react<e> list<vnode>` and emit their own portal before forwarding `collect_portals(body)` so stacked overlays paint in exact parent-then-child order with LIFO `Escape` dismissal.

## 6. Side Effects & Host Capabilities

- `state_effect(name, deps) { ... }` and `state_resource(name = ..., deps = ..., cleanup = ..., action = ...)`
- Testable `dom_fx` effect: `fx_focus`, `fx_flash`, `fx_log`, `fx_schedule_timer`, `fx_cancel_timer` (intercepted in-memory in `yarn test:koka`)
- Fine-grained orthogonal host effects (`audit_log`, `confirm_prompt`, `clock`, `timer`, `current_operator`, `lab_api`)
