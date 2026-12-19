# Domain 与 component-store transitions

# 中文

在当前的 owner-free `react<e>` 模型下，所有 DOM 事件统一使用 `on_click`、`on_input`、`on_enter`。事件回调通过代数效应直接更新局部状态（`set_*` / `dispatch`）或领域状态（`app_store` / `emit_*`），不再需要分裂的 wrapper helper 家族或手动转发 `owner -> owner` 闭包。

## 推荐写法

当一次用户操作需要同时提交完整的业务 intent 并按条件结束当前组件 session 时，抽一个与 DOM 事件无关的普通 closure 供 `on_click` 与 `on_enter` 复用：

```koka
val save_edit = fn() {
  dispatch_task(Save_task(draft))
  if draft != "" then dispatch_editor(Finish_edit) else ()
}

input_text(draft, enter = on_enter("save-edit", save_edit))
button("Save", click = on_click("save-edit", save_edit))
```

domain action 仍然携带当前组件值，因此 reducer、日志、恢复工具或未来 agent 不需要读取 child store。

## 顺序契约

1. 领域 dispatch（如 `dispatch_task` / `emit_*`）总是先运行，并发出 `source = "domain"` 的 `action_envelope` observation。
2. 当条件满足时，组件 store 的 `dispatch(...)` 随后运行，并发出 `source = "component"` 的 observation。
3. 条件不满足时，只跳过组件本地更新；domain intent 仍然发送。
4. domain reducer 不读取或修改 component store。

observation 表示 intent 已发送，并不承诺 reducer 或外部 effect 成功。

## 选择规则

| 事件形态 | 推荐写法 |
| --- | --- |
| 只更新简单 UI 状态（`bool` / `int` / `string`） | `on_click("name") { set_open(not(open)) }` |
| 只发送 component-store action | `on_click("name") { dispatch(Toggle_item) }` |
| 只发送 domain action | `on_click("name") { dispatch_task(Set_filter("done")) }` |
| 一个 domain action，随后按条件发送 component-store action | 复用同一个 `val save_edit = fn() { ... }` 交给 `on_click` / `on_enter` |
| 依赖 confirm / request / timer / 复杂业务流程 | 在 domain workflow 中显式使用细粒度 host effect |

不要把 confirm、request、timer 或 service response 隐藏进视图回调的条件分支里。需要这些能力时，让 domain workflow 显式拥有 effect，并根据明确的业务结果设计后续状态。

# English

Under the owner-free `react<e>` model, all DOM events use the unified `on_click`, `on_input`, and `on_enter` helpers. Callbacks trigger local updates (`set_*` / store `dispatch`) or domain updates (`app_store` / `emit_*`) through algebraic effects—without separate wrapper families or `owner -> owner` forwarding closures.

## Preferred form

When one user operation must submit a complete business intent and then conditionally finish or advance the current component session, share one plain closure across `on_click` and `on_enter`:

```koka
val save_edit = fn() {
  dispatch_task(Save_task(draft))
  if draft != "" then dispatch_editor(Finish_edit) else ()
}

input_text(draft, enter = on_enter("save-edit", save_edit))
button("Save", click = on_click("save-edit", save_edit))
```

The domain action carries the current component value, so reducers, logs, recovery tools, and future agents never need to read the child store.

## Ordering contract

1. Domain dispatch (e.g., `dispatch_task` / `emit_*`) always runs first and emits an `action_envelope` with `source = "domain"`.
2. When the guard holds, the component store `dispatch(...)` runs next and emits an envelope with `source = "component"`.
3. When the guard is `False`, only the component-store update is skipped; the domain intent is still sent.
4. Domain reducers never read or mutate component stores.

An observation means that an intent was sent; it does not promise that a reducer or external effect succeeded.

## Decision guide

| Event shape | Preferred pattern |
| --- | --- |
| Simple UI state (`bool` / `int` / `string`) | `on_click("name") { set_open(not(open)) }` |
| Component-store action only | `on_click("name") { dispatch(Toggle_item) }` |
| Domain action only | `on_click("name") { dispatch_task(Set_filter("done")) }` |
| One domain action followed by a conditional store action | Share `val save_edit = fn() { ... }` between `on_click` and `on_enter` |
| Confirm / request / timer / multi-step workflow | Keep explicit fine-grained host effects in the domain workflow |

Do not hide confirm, request, timer, or service responses inside view callback branches. Keep those capabilities explicit in the domain workflow and design later state changes around an explicit business result.
