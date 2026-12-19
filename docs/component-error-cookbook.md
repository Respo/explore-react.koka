# Component 错误与诊断 cookbook / Component error and diagnosis cookbook

# 中文

这个页面面向已经写出第一个组件、但在 Koka 报错或热更新恢复时卡住的作者。先运行：

```bash
yarn example:first-component
```

它是当前 public API 的持续编译参考。遇到问题时，先读编译器给出的**第一处**错误，再用下面的类别判断它属于 Koka 类型检查、Respo 的 authoring 边界，还是 snapshot recovery 的预期回退。不同 Koka 版本的错误措辞会略有不同；本页使用的是稳定的症状，而不是脆弱的完整错误文本。

| 看到的现象 | 类别 | 先做什么 |
| --- | --- | --- |
| 业务组件导入了 `runtime`、`inspection` 或 `renderer` | 框架边界 | 改回 `import explore/react`，运行 `yarn check:author-surface` |
| 跨模块的 type、constructor 或 value 找不到 | Koka 编译错误 | 检查声明是否为 `pub`，并检查 constructor 大小写 |
| `attrs`、`children` 或属性名不被接受 | Koka 编译错误 / 旧 API | 保留内容位置参数，改用 flat labelled arguments |
| `use_store`、listener 或 effect 让函数签名不匹配 | Koka effect-row 错误 | 复用 feature/app 的 view alias，不要猜测 effect row |
| 列表重排后 draft 跟着错误项目走 | 生命周期诊断 | 为 stateful child 使用 `components(..., key = ...)` |
| HMR/reload 后 local state 回到 initial | 恢复诊断 | 检查 codec 的 schema、version 与 `decode` 兼容性 |

本页不会要求组件作者读取 runtime tree、手拼 scope/path，或直接 import advanced 模块。

## 1. 业务组件导入了 advanced runtime 模块

**症状：** `yarn check:author-surface` 报业务 view 导入了 `explore/react/runtime`、`explore/react/inspection` 或 `explore/react/renderer`。这不是普通的 Koka 类型错误，而是 Respo 为了保持组件 API 简单而设立的 authoring contract。

错误写法：

```koka
import explore/react/runtime
import explore/react/core
```

修复：

```koka
import explore/react
```

`runtime` 负责浏览器/app host 的 callback、effect 和 snapshot transport；`inspection` 与 `renderer` 面向 tests/devtools 和 host。普通组件只描述 `vnode`、typed action/store 与生命周期边界。需要 host 能力时，把它留在类似 [first component 的 executable host](../examples/first_component/main.kk) 的 integration module，而不是把 runtime capability 穿进业务 view。

## 2. 跨模块声明“找不到”或“未导出”

**症状：** 导入另一个模块后，Koka 仍报告 type、value 或 constructor 不可见。最常见原因是被使用的跨模块声明没有 `pub`。

错误写法：

```koka
module my/disclosure

type disclosure_action
  Toggle_disclosure

val disclosure_store = snapshot_store(...)
```

如果另一个模块需要 action type、constructor 或 store，请公开实际要跨模块使用的声明：

```koka
module my/disclosure

pub type disclosure_action
  Toggle_disclosure

pub val disclosure_store = snapshot_store(...)
```

不要为字段或已有声明再加一层单行 accessor wrapper；调用方应直接使用公开的类型、constructor、store 或 struct field。只给真正跨模块的 API 标记 `pub`，内部 helper 继续保持私有。

## 3. Action constructor 名称不匹配

**症状：** `Toggle_disclosure` 类似的 action constructor 被报告为未定义，即使同一个模块里已经声明了 action type。

Koka 的 type constructor 是大写开头。下面声明的是 `Toggle_disclosure`，不是 `toggle_disclosure`：

```koka
pub type disclosure_action
  Toggle_disclosure
```

因此 event 与 codec 中都使用同一个大写 constructor：

```koka
button(
  if open then "Hide answer" else "Show answer",
  class = "ui-btn ui-btn-primary",
  click = on_click("toggle-disclosure") { dispatch(Toggle_disclosure) })
```

如果名称在另一个模块定义，也同时检查上一节的 `pub`。可直接对照持续编译的 [示例 action 和 listener](../examples/first_component/component.kk)。

## 4. `attrs` / `children` 或元素 labelled argument 不匹配

**症状：** 调用 `div`、`button` 或 `input_text` 时出现未知 label、参数类型不匹配，或把旧的嵌套 record 形状迁移进来。

Respo 的 element 内容是第一个位置参数，常用属性和事件是压平的 labelled arguments。不要写 `attrs = ...`、`children = ...`：

```koka
div(
  [strong(item.title)],
  key = item.id,
  class = "task-item")

button(
  "Save",
  class = "button",
  click = save_listener)
```

`input_text` 同样把 value 放在第一个位置参数，事件放在 `input = ...`、`enter = ...`：

```koka
input_text(draft, class = "input", input = change_listener)
```

低频 DOM 能力才使用 `extra_attrs` 或 `extra_events`。完整 element 表见 [Component author API](component-authoring.md#1-elements)。

## 5. `use_store` 后函数的 effect row 不再匹配

**症状：** 为组件显式写了一个过窄的返回 effect（例如只写 `<div>`），加入 `use_store`、`on_click`、`state_effect` 后 Koka 报 effect 不匹配或缺少 capability。

这不是要把 runtime tree 暴露给业务 view。store、listener、portal 和 scheduled effect 都是组件生命周期的一部分。可跨应用复用的通用组件使用多态别名 `react<e>`：

```koka
pub fun disclosure_panel<e::E>(key : string = "panel") : react<e> vnode
  feature_root("first-component", key) {
    val (open, dispatch) = use_store(disclosure_store, initial = False)
    // ...
  }
```

在 app 内，需要读写领域 `app_store` 的视图直接复用 `app_view`；不要在每个 helper 手写一条近似 effect row，也不要为了消除错误而移除 typed store 或 lifecycle boundary。先让私有 helper 的 effect 由其调用位置推导，只有跨模块公开的 component API 才标注 `react<e>` 或 `app_view`。

## 6. reload/HMR 后状态回到 `initial`

**症状：** 没有编译错误，但刷新或 JavaScript 热替换后某个 local store 以 `initial` 重新开始。

这是 snapshot recovery 的安全回退，不等于 domain model 丢失。`snapshot_store(...)` 与 `replay_store(...)` 只会恢复能够由当前 codec 识别的 state/action。检查以下三项：

1. `schema` 是稳定的语义名称，而不是随实现重命名的字符串；
2. `version` 与 `decode` 支持的版本一致；
3. 旧 payload 改了形状时，decoder 显式迁移，或有意返回 `Nothing` 让该 store 重置。

例如，升级到 v2 后保留 v1 migration path；未知版本会让恢复安全回退：

```koka
decode = fn(version, payload) {
  if version == 2 then decode_v2(payload)
  else if version == 1 then migrate_v1(payload)
  else Nothing
}
```

不要让业务 view 读取 snapshot、action log 或 runtime tree 来“修复”恢复。选择 snapshot/replay 以及 version migration 的完整规则见 [Store recovery](store-recovery.md)。

## 7. list 重排或条件隐藏后 local state 对不上

**症状：** 某个输入 draft、展开状态或 resource 在列表重排后附着到另一项；或条件分支消失后你期望保留、实际却被清理。

这是 lifecycle diagnosis，不是 type error。只要 child 有 local state、effect 或 listener，就给它语义稳定的 keyed boundary。列表使用 `components(...)`：

```koka
div(components(
  items,
  group = "tasks",
  key = fn(item) item.id,
  render = task_row))
```

单个 ordinary child 使用 `component(group, key) { ... }`；整个页面 feature 暂时离开 route 仍要保留 snapshot 时使用 `feature_root(group, key) { ... }`。不要手工拼 path，也不要用数组位置当 key。选择与清理语义见 [Component lifecycle](component-lifecycle.md)。

## 8. 尾随 `{ ... }` block 与 named arguments 混用报错

**症状：** 调用 `error_boundary`、`suspense_with`、`transition_suspense` 等带尾随 block 的函数时，将前置参数写成 named argument 会触发 Koka v3.2.3 语法错误。

修复：将前置参数按位置传递，例如：

```koka
error_boundary(fn(err) p("caught:" ++ err.code)) {
  guard_render(False, code = "E_BOOM", message = "boom")
  p("unreachable")
}
```

## 9. 嵌套 Portal 弹层被父弹层遮挡或 `Escape` 顺序相反

**症状：** 在 Modal 中打开嵌套 Drawer（或在 Drawer 中打开嵌套 Modal），子弹层却渲染在父弹层下方，按 `Escape` 先关闭了父弹层。

原因：Koka 对函数参数采用严格求值；若直接传 `body = [nested_drawer]`，子弹层会在父弹层发射 portal 之前就被求值。

修复：将 `body` 设为惰性 thunk `() -> react<e> list<vnode>`，在组件内调用 `collect_portals(body)`，**先** `emit_portal` 父弹层，**再**转发 `nested_portals`。参考 [ui/overlay.kk](../ui/overlay.kk)。

## 何时报告框架问题

先用 `yarn example:first-component` 确认本地 public surface 可编译；再缩小到一个只导入 `explore/react` 的最小组件。若问题仍存在，请报告：Koka 版本、完整的第一条错误、最小源码、期望/实际结果，以及它属于编译、事件、生命周期还是 recovery。不要附带 localStorage snapshot 中的用户数据。

# English

This page is for authors who have written a first component but get stuck on a Koka error or HMR recovery. Start by running:

```bash
yarn example:first-component
```

It is the continuously compiled reference for the current public API. Read the **first** compiler error, then use the categories below to decide whether it is Koka type checking, a Respo authoring boundary, or an expected snapshot-recovery fallback. Koka wording varies slightly by version, so this page names stable symptoms instead of brittle full error text.

| What you see | Category | First action |
| --- | --- | --- |
| A business component imports `runtime`, `inspection`, or `renderer` | Framework boundary | Return to `import explore/react`; run `yarn check:author-surface` |
| A cross-module type, constructor, or value is not found | Koka compile error | Check `pub` and constructor capitalization |
| `attrs`, `children`, or an element property is rejected | Koka compile error / legacy API | Keep positional content and use flat labelled arguments |
| `use_store`, a listener, or an effect breaks a function signature | Koka effect-row error | Reuse a feature/app view alias; do not guess an effect row |
| A draft follows the wrong item after a list reorder | Lifecycle diagnosis | Use `components(..., key = ...)` for stateful children |
| Local state returns to `initial` after HMR/reload | Recovery diagnosis | Check codec schema, version, and `decode` compatibility |

This page never asks component authors to inspect the runtime tree, assemble a scope/path, or directly import advanced modules.

## 1. A business component imports an advanced runtime module

**Symptom:** `yarn check:author-surface` reports that a business view imports `explore/react/runtime`, `explore/react/inspection`, or `explore/react/renderer`. This is not an ordinary Koka type error; it is the Respo authoring contract that keeps the component API small.

Incorrect:

```koka
import explore/react/runtime
import explore/react/core
```

Fix:

```koka
import explore/react
```

`runtime` owns registered callbacks, effects, and snapshot transport for the browser/app host. `inspection` and `renderer` serve tests/devtools and hosts. An ordinary component describes only `vnode`, typed actions/stores, and lifecycle boundaries. Keep host capability in an integration module such as the [first component executable host](../examples/first_component/main.kk), rather than threading runtime capability through a business view.

## 2. A cross-module declaration is “not found” or “not exported”

**Symptom:** After importing another module, Koka still says that a type, value, or constructor is unavailable. The usual cause is that the declaration used across modules is missing `pub`.

Incorrect:

```koka
module my/disclosure

type disclosure_action
  Toggle_disclosure

val disclosure_store = snapshot_store(...)
```

If another module needs the action type, constructor, or store, expose the actual declaration:

```koka
module my/disclosure

pub type disclosure_action
  Toggle_disclosure

pub val disclosure_store = snapshot_store(...)
```

Do not add single-line accessor wrappers around fields or existing declarations. Consumers should use the public type, constructor, store, or struct field directly. Mark only genuine cross-module API as `pub`; keep implementation helpers private.

## 3. An action constructor name does not match

**Symptom:** An action constructor such as `Toggle_disclosure` is reported as undefined even though its action type is declared in the same module.

Koka type constructors start with an uppercase letter. This declaration creates `Toggle_disclosure`, not `toggle_disclosure`:

```koka
pub type disclosure_action
  Toggle_disclosure
```

Use the same uppercase constructor in both event and codec code:

```koka
button(
  if open then "Hide answer" else "Show answer",
  class = "ui-btn ui-btn-primary",
  click = on_click("toggle-disclosure") { dispatch(Toggle_disclosure) })
```

When the name comes from another module, also check `pub` from the previous section. Compare the continuously compiled [example action and listener](../examples/first_component/component.kk).

## 4. `attrs` / `children` or an element labelled argument does not match

**Symptom:** Calling `div`, `button`, or `input_text` gives an unknown-label or argument-type error, often after bringing back an old nested record shape.

Respo element content is the first positional argument; common attributes and events are flat labelled arguments. Do not write `attrs = ...` or `children = ...`:

```koka
div(
  [strong(item.title)],
  key = item.id,
  class = "task-item")

button(
  "Save",
  class = "button",
  click = save_listener)
```

`input_text` likewise takes its value first and events as `input = ...` and `enter = ...`:

```koka
input_text(draft, class = "input", input = change_listener)
```

Use `extra_attrs` or `extra_events` only for uncommon DOM capability. The full element table is in [Component author API](component-authoring.md#1-elements).

## 5. An effect row no longer matches after `use_store`

**Symptom:** A component has an explicitly too-narrow return effect (for example only `<div>`), then adding `use_store`, `on_click`, or `state_effect` yields an effect mismatch or missing capability.

This does not mean that a business view should expose the runtime tree. Stores, listeners, portals, and scheduled effects are part of component lifecycle. Reusable cross-app components use the owner-free polymorphic alias `react<e>`:

```koka
pub fun disclosure_panel<e::E>(key : string = "panel") : react<e> vnode
  feature_root("first-component", key) {
    val (open, dispatch) = use_store(disclosure_store, initial = False)
    // ...
  }
```

Inside an app, views that access domain `app_store` reuse `app_view`. Do not hand-write a nearly-correct effect row on every helper, and do not remove a typed store or lifecycle boundary just to silence the error. Let private helpers infer effects from their caller; annotate only exported component APIs with `react<e>` or `app_view`.

## 6. Local state returns to `initial` after reload or HMR

**Symptom:** There is no compile error, but a local store starts from `initial` after refresh or JavaScript hot replacement.

This is a safe snapshot-recovery fallback; it does not mean the domain model was lost. `snapshot_store(...)` and `replay_store(...)` restore only state/actions recognized by the current codec. Check all three:

1. `schema` is a stable semantic name, not a string renamed with an implementation detail;
2. `version` agrees with versions accepted by `decode`;
3. when an old payload changes shape, the decoder explicitly migrates it or deliberately returns `Nothing` to reset that store.

For example, after upgrading to v2, keep a v1 migration path; unknown versions safely fall back:

```koka
decode = fn(version, payload) {
  if version == 2 then decode_v2(payload)
  else if version == 1 then migrate_v1(payload)
  else Nothing
}
```

Do not read snapshots, action logs, or the runtime tree from a business view to “fix” recovery. See [Store recovery](store-recovery.md) for snapshot/replay selection and version-migration rules.

## 7. Local state does not follow a list item or disappears unexpectedly

**Symptom:** An input draft, expanded state, or resource follows another item after a list reorder; or a conditional branch disappears and state is cleaned up when you expected it to remain.

This is a lifecycle diagnosis, not a type error. Whenever a child owns local state, an effect, or a listener, give it a semantically stable keyed boundary. Use `components(...)` for a list:

```koka
div(components(
  items,
  group = "tasks",
  key = fn(item) item.id,
  render = task_row))
```

Use `component(group, key) { ... }` for one ordinary child. Use `feature_root(group, key) { ... }` when an entire page feature temporarily leaves a route but must retain its snapshot. Do not assemble paths by hand or use an array position as a key. See [Component lifecycle](component-lifecycle.md) for ownership and cleanup semantics.

## 8. Mixing named arguments with a trailing `{ ... }` block

**Symptom:** Passing named arguments before a trailing block on boundary helpers (`error_boundary`, `suspense_with`, `transition_suspense`) triggers a syntax error in Koka v3.2.3.

Fix: pass preceding arguments positionally:

```koka
error_boundary(fn(err) p("caught:" ++ err.code)) {
  guard_render(False, code = "E_BOOM", message = "boom")
  p("unreachable")
}
```

## 9. Nested Portal overlay renders behind its parent or closes out of order

**Symptom:** Opening a nested Drawer inside a Modal (or a nested Modal inside a Drawer) renders the child behind the parent, and `Escape` dismisses the parent first.

Cause: Koka evaluates function arguments eagerly; passing `body = [nested_drawer]` evaluates and emits the child portal before the parent emits its own portal.

Fix: take a lazy thunk `body : () -> react<e> list<vnode>`, call `collect_portals(body)`, emit the parent portal **first**, and then forward `nested_portals`. See [ui/overlay.kk](../ui/overlay.kk).

## When to report a framework problem

First use `yarn example:first-component` to confirm that the local public surface compiles, then reduce the problem to a component that imports only `explore/react`. If it still fails, report the Koka version, the complete first error, minimal source, expected/actual behavior, and whether it concerns compilation, events, lifecycle, or recovery. Do not include user data from a localStorage snapshot.
