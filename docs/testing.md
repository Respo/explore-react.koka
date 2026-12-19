# 可测试性与测试示例指南

本仓库的全部 94 项测试都在 Koka 进程内直接运行（`yarn test:koka`），**不需要 jsdom、不需要定时器 sleep、不需要第三方 mock 框架**。因为浏览器能力、DOM 副作用、非局部控制流和 action 观测都建模成了代数效应，测试只需在调用点安装确定性的 effect handler，就能把 UI、副作用、动画定时器、控制流和复杂多步交互完整跑通。

```bash
yarn test:koka                 # 运行全部 Koka 单元与集成测试（无需浏览器）
yarn example:first-component   # 运行独立可嵌入组件示例并验证输出
yarn check                     # 检查作者边界 + 示例 + Koka 编译 + Vite 构建
```

## 1. 用 Effect Handler 替换宿主能力

业务流程在 effect row 中显式声明所需能力（如 `confirm_action`、`wait_ms`、`now_label`、`audit`、`current_operator`、`lab_api`）。测试直接在 [demo/tests/support.kk](../demo/tests/support.kk) 中安装内存替身，让异步等待和弹窗变成完全确定性的同步调用：

```koka
pub fun with_test_browser_host<a,e>(
  confirm_result : bool,
  stamp : string,
  action : () -> <browser_host|e> a
) : e a
  with fun confirm_action(_message) confirm_result
  with fun audit(_message) ()
  with val current_operator = "test-operator"
  with fun now_label() stamp
  with fun wait_ms(_delay) ()
  with handler
    fun fetch_lab_snapshot() mock_lab_snapshot()
    fun post_lab_reply(_incident_id, message) message
  action()
```

需要断言“等待了多久”或“记录了哪些审计日志”时，用可变局部变量收集即可，无需修改任何业务代码：

```koka
pub fun capture_waits(action : () -> <timer|e> string) : e (string, list<int>)
  var waits := Nil
  with return(result) (result, waits)
  with fun wait_ms(delay) waits := Cons(delay, waits)
  action()
```

真实用例见 `demo/tests/labcases.kk` 中的 `workflow_sync_test()` 与 `demo/tests/support.kk` 中的 `capture_workflow` / `capture_bridge`。

## 2. 内存中拦截 DOM 副作用与动画定时器 (`dom_fx`)

视图与 `state_resource` 不直接调用 `runtime/dom`，而是发出 `dom_fx` 效应（`fx_focus`、`fx_flash`、`fx_log`、`fx_schedule_timer`、`fx_cancel_timer`）。测试可以纯内存记录焦点、闪烁动画和定时器调度。

### 拦截 `fx_focus` 与 `fx_flash`

摘自 [demo/tests/boundarycases.kk](../demo/tests/boundarycases.kk)：

```koka
pub fun dom_fx_pure_interception_test() : io test_result
  var focused : list<string> := Nil
  var flashed : list<string> := Nil
  with handler
    fun fx_focus(marker) focused := Cons(marker, focused)
    fun fx_flash(marker, class_name) flashed := Cons(marker ++ ":" ++ class_name, flashed)
    fun fx_log(_msg) ()
    fun fx_schedule_timer(_key, _delay, _payload) ()
    fun fx_cancel_timer(_key) ()
  val seeded = initial_model()(draft = "Test dom_fx")
  val h0 = todo_harness(seeded)
  val h1 = with_test_browser(False, "T+0", fn() harness_fire_named_click(h0, "add-task", todo_harness_render))
  val _reg = foldl(h1.effects, empty_effect_registry(), fn(reg, item) run_scheduled_effect(reg, item, fn(_e) ()))
  val focus_ok = any(focused, fn(m) m == "draft")
  val flash_ok = any(flashed, fn(m) m == "todo-note:effect-pulse")
  Test_result(
    "dom_fx intercepts focus and flash in memory",
    "focused=" ++ focused.show ++ ", flashed=" ++ flashed.show,
    focus_ok && flash_ok)
```

### 拦截 `use_presence` 的可取消定时器

摘自 [demo/tests/uicases.kk](../demo/tests/uicases.kk)：使用 `capture_dom_timers` 直接捕获退出动画调度的 `delay_ms`、`payload` 以及中途重开时是否取消旧定时器：

```koka
fun capture_dom_timers<a,e::E>(
  action : () -> <dom_fx|e> a
) : e (a, list<(string, int, string)>, list<string>)
  var scheduled : list<(string, int, string)> := Nil
  var cancelled : list<string> := Nil
  with return(res) (res, reverse(scheduled), reverse(cancelled))
  with handler
    fun fx_focus(_m) ()
    fun fx_flash(_m, _c) ()
    fun fx_log(_m) ()
    fun fx_schedule_timer(k, ms, payload) scheduled := Cons((k, ms, payload), scheduled)
    fun fx_cancel_timer(k) cancelled := Cons(k, cancelled)
  action()
```

- `presence_exit_and_set_attr_patch_test()`：验证关闭 Modal 时只生成 `set-attr` 补丁（`replace == 0`）、保留 `anim-exiting` / `data-k-dialog-shell="exiting"`、调度 `220ms` 定时器，且手动触发 `"presence-finish-exit"` 后干净卸载。
- `presence_reopen_cancels_exit_timer_test()`：验证退出途中重新 `open = True` 时，`state_resource` 的 cleanup 会立即发出同 key 的 `fx_cancel_timer`。

## 3. VDOM 渲染、Diff 补丁与 Portal 顺序断言

因为 `render_node` 与 `diff_node` 都是纯函数，测试可以直接断言补丁类型（`replace` / `set-attr` / `sync-children`）和 DOM 顺序，防止回归成整页重渲染或弹层遮挡。

摘自 [demo/tests/uicases.kk](../demo/tests/uicases.kk)：

```koka
pub fun portal_keyed_sync_no_root_replace_test() : <div> test_result
  val closed = render_keyed_portal_test(False, False)
  val open1 = render_keyed_portal_test(True, False)
  val open2 = render_keyed_portal_test(True, True)
  val p1 = diff_node("0", closed, open1)
  val p2 = diff_node("0", open1, open2)
  val r1 = length(filter(p1, fn(item) patch/kind(item) == "replace"))
  val r2 = length(filter(p2, fn(item) patch/kind(item) == "replace"))
  val s1 = any(p1, fn(item) patch/kind(item) == "sync-children" && patch/value(item) == "new")
  val s2 = any(p2, fn(item) patch/kind(item) == "sync-children" && patch/value(item) == "0,new")
  Test_result(
    "Keyed portal sync avoids full-root replace patches",
    "r1=" ++ r1.show ++ ", r2=" ++ r2.show ++ ", s1=" ++ s1.show ++ ", s2=" ++ s2.show,
    r1 == 0 && r2 == 0 && s1 && s2)
```

同文件中的 `nested_modal_drawer_dom_order_test()` 直接断言父 Modal 的 `ui-modal-shell` 索引严格小于嵌套 Drawer 的 `ui-drawer-shell` 索引，验证惰性 `body()` + `collect_portals` 顺序契约。

## 4. 测试 `ctl` 控制流边界与动态 Context

[demo/tests/boundarycases.kk](../demo/tests/boundarycases.kk) 覆盖了全部非局部控制流与动态作用域语义：

- **嵌套 Suspense 隔离**（`suspense_nested_isolation_test`）：外层 `shell` 已就绪、内层 `detail` 挂起时，只有内层边界回退到 fallback。
- **Stale-while-revalidate**（`transition_suspense_stale_test`）：刷新挂起时保留旧内容，同时输出冷启动状态标记。
- **`ctl` 中断安全回退**（`ctl_abort_unwinds_hook_scope_test`）：子树通过 `await_resource` 触发 `ctl suspend` 后，验证 `with finally` 正确恢复了 scope 栈，兄弟组件 key 与未访问子组件状态均未被误删。
- **Error Boundary 隔离**（`error_boundary_isolation_test`）：`guard_render(False, ...)` 只中断最近的边界，健康兄弟节点正常渲染。
- **Portal 异常隔离**（`demo/tests/uicases.kk` 中的 `isolate_portals_discards_on_ctl_abort_test`）：子树中断时，已缓冲的 `create_portal` 被丢弃，防止 ghost modal 泄漏。
- **动态 Context 局部覆盖**（`context_override_test`）：验证 `with_theme` / `with_density` 内层覆盖后，外层作用域自动恢复。

## 5. 测试 Action Observation、Snapshot 恢复与 Resource Cleanup

### Action Observation 与 Replay 压缩

`capture_actions(...)` 与 `run_runtime_action_observed(...)` 可以直接断言一次交互发出的有序 `action_envelope`（例如先 `source = "domain"`、再 `source = "component"`）：

```koka
val (editing_run, observed) = capture_actions(fn() {
  run_local_state(Nil, fn() feature_root("tests", "editor-session") {
    val (_current, dispatch) = use_store(task_editor_store, initial = initial)
    dispatch(Begin_edit(initial.draft))
    dispatch(Change_draft("first draft"))
    dispatch(Change_draft("second draft"))
    dispatch(Change_draft("final draft"))
  })
})
```

摘自 [demo/tests/todocases.kk](../demo/tests/todocases.kk) 的 `todo_editor_replay_session_test()`，它同时验证了 `encode_state_snapshot` / `decode_state_snapshot` 往返恢复、多次 `Change_draft` 压缩为单条最新 slot，以及 `Finish_edit` 后回到最新 `initial`。

### `use_local` 快照往返与异常容错

`demo/tests/boundarycases.kk` 的 `use_local_snapshot_test()` 验证 `bool` / `int` / `string` 内置 codec 在 snapshot 编解码后不丢失；`demo/tests/todocases.kk` 的 `todo_editor_store_protocol_test()` 同时验证未知 schema 版本与损坏 payload（`"bad%|schema|1|payload"`）安全回退。

### Resource Cleanup 顺序与失败隔离

摘自 [demo/tests/statecases.kk](../demo/tests/statecases.kk) 的 `effect_runtime_execution_test()`：

```koka
val expected = "setup-a|cleanup-a|setup-b|cleanup-b|setup-fail|cleanup-fail|error|setup-after|cleanup-after"
```

它验证了：deps 变化时严格“先 cleanup 再 setup”、cleanup 抛错时通过错误回调报告但不会阻塞后续 setup 与 runtime dispose。

## 6. 用 `app_harness` 编写无浏览器多步交互测试

[demo/tests/appharness.kk](../demo/tests/appharness.kk) 封装了整棵应用的渲染与事件派发，让测试像真实用户一样“打开页面 → 查找按钮/输入框 → 连续点击/输入 → 断言领域 model、runtime tree 和 registry warning”：

```koka
pub fun crud_template_flow_test() : <div> test_result
  with with_test_browser(False, "T+0")
  val h0 = app_harness(initial_model()(route_name = "template-crud"))
  val start_count = length(h0.owner.members)
  // 打开 Lin Chen 的 Inspect 抽屉
  val h1 = app_harness_click_payload(h0, keyed_button_payload(h0.tree, "member-tr-1", "Inspect"))
  val drawer_open = vnode_find_key(h1.tree, "portal-drawer-crud-inspect-1").is-just
  // 打开抽屉内的嵌套转账/提权 Modal
  val h2 = app_harness_click_payload(h1, button_payload_by_text(h1.tree, "Transfer / Escalate Role (Nested Modal)"))
  val both_open =
    vnode_find_key(h2.tree, "portal-drawer-crud-inspect-1").is-just &&
    vnode_find_key(h2.tree, "portal-modal-crud-transfer-1").is-just
  // 确认转账 -> 更新全局成员并发出 Toast
  val h3 = app_harness_click_payload(h2, button_payload_by_text(h2.tree, "Confirm Transfer"))
  val toast_added = length(h3.owner.toasts) >= 1 && render_node("0", h3.tree).contains("portal-layer-toasts")
  // 通过 Popconfirm 删除第 2 行
  val h4 = app_harness_click_payload(h3, keyed_button_payload(h3.tree, "member-tr-2", "Delete"))
  val confirm_payload = match vnode_find_key(h4.tree, "pc-ok-del-member-2")
    Just(node) -> vnode_click_payload(node)
    Nothing -> ""
  val h5 = app_harness_click_payload(h4, confirm_payload)
  val after_delete = length(h5.owner.members)
  val clean = is-empty(h0.registry.warnings) && is-empty(h2.registry.warnings) && is-empty(h5.registry.warnings)
  Test_result(
    "CRUD template handles Drawer, nested Modal, Popconfirm, and Toasts",
    "drawer=" ++ drawer_open.show ++ ", nested=" ++ both_open.show ++ ", toast=" ++ toast_added.show ++ ", count=" ++ start_count.show ++ "->" ++ after_delete.show,
    drawer_open && both_open && toast_added && after_delete == start_count - 1 && clean)
```

同类完整交互测试还包括：

- `demo/tests/uicases.kk`：`dialog_overlay_presence_preserves_content_test()`（关闭 Alert 后验证内容仍保留、`root_replace=False`、`shell_replace=0`，定时结束后卸载）与 `wizard_template_flow_test()`。
- `demo/tests/dialogcases.kk`：Alert/Prompt/Dialog/Drawer 打开、校验、提交、聚焦 effect 与关闭清理。
- `demo/tests/labcases.kk`：`lab_feature_key_action_isolation_test()`（双实例 `key = "left"` / `"right"` 隔离验证）。
- `demo/tests/boundarycases.kk`：`cross_app_composability_test()`（直接验证独立示例 `disclosure_panel` 嵌入展示站后的交互）。

## 7. Koka 测试与浏览器验证的分工

- **优先放进 `yarn test:koka`**：纯 reducer/workflow 逻辑、VDOM/HTML 输出、diff patch 类型、`ctl` 边界、Portal 顺序与隔离、`dom_fx` / 定时器拦截、snapshot 编解码、多步状态流转与 registry warning 检查。
- **留给浏览器验证**：真实的事件委托桥接（`data-k-click` / `data-k-input` / `data-k-enter`）、`sync_input`、CSS `@keyframes` 视觉动画与遮挡/裁剪布局、以及 `localStorage` + Vite HMR 交接。

## 8. 测试模块速查表

| 文件 | 覆盖范围 |
| --- | --- |
| [demo/tests/support.kk](../demo/tests/support.kk) | 确定性 host effect handler（`with_test_browser`、`capture_waits`、`capture_workflow`、`capture_bridge`、`capture_audits`）与状态检查辅助 |
| [demo/tests/appharness.kk](../demo/tests/appharness.kk) | 整应用无浏览器测试驱动（`app_harness`、`app_harness_click_payload`、`app_harness_input_channel`、`button_payload_by_text`） |
| [demo/tests/basics.kk](../demo/tests/basics.kk) | 基础 VDOM、route 与核心工具测试 |
| [demo/tests/statecases.kk](../demo/tests/statecases.kk) | 状态树路径、key canonicalization、生命周期 sweep、`respo/runtime-snapshot\|1` 与 `effect_runtime_execution_test` |
| [demo/tests/todocases.kk](../demo/tests/todocases.kk) | Todo replay store、snapshot 恢复、统一 `action_envelope` 顺序与 diff patch 测试 |
| [demo/tests/labcases.kk](../demo/tests/labcases.kk) | Lab 多实例 `key` 隔离、回调 props 类型化注册与 workflow 审计/等待测试 |
| [demo/tests/searchcases.kk](../demo/tests/searchcases.kk) | Search 防抖自动定时器、过期结果忽略、超时恢复与 stale-while-revalidate 测试 |
| [demo/tests/dialogcases.kk](../demo/tests/dialogcases.kk) | Alert / Prompt / Dialog / Drawer 校验、聚焦 effect 与 `reset_feature` 清理测试 |
| [demo/tests/boundarycases.kk](../demo/tests/boundarycases.kk) | `use_local` 快照、跨应用嵌入、嵌套 Suspense、`transition_suspense`、`ctl` scope unwind、Error Boundary、Context 覆盖与 `dom_fx` 内存拦截 |
| [demo/tests/uicases.kk](../demo/tests/uicases.kk) | Portal 提升/顺序/异常隔离、惰性嵌套顺序、keyed `sync-children`、`use_presence` 退出与重开取消定时器、Dialog 内容保留及 CRUD / Wizard 样板流 |
| [demo/tests/workflowcases.kk](../demo/tests/workflowcases.kk) | 可恢复 `ctl` 弹层协程（`user_dialog`）、结构化异步协程（`async_task` / `switch_latest_task` / `on_async_cancel`）、跨路由 Presence 退场收尾、`textarea` 补丁、ARIA 与退场 `inert` 测试 |
