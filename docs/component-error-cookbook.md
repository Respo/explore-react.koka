# Component 错误与诊断 cookbook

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
