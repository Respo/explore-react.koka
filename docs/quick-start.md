# Component quick start

第一条成功路径是运行可独立执行、同时也能直接嵌入浏览器 showcase 的组件示例：

```bash
yarn example:first-component
```

该命令编译并执行 [examples/first_component/component.kk](../examples/first_component/component.kk)，展示 owner-free `react<e>` 组件、typed action 和状态更新输出。

再运行聚焦 `ctl` 代数效应的示例（Suspense、Error Boundary 与 `effect val` Context 局部覆盖）：

```bash
koka --target=jsnode --builddir=.koka-example --execute examples/algebraic_effects/main.kk
```

启动 Ant Design 风格的交互展示站（Home / Components / Effects / Templates：`Admin CRUD Console`、`Release Deployment Wizard` / Checks）：

```bash
yarn dev
```

普通组件只需要一个导入：

```koka
import explore/react
```

推荐使用顺序：

1. **简单局部 UI 状态**：`val (open, set_open) = use_local("open", False)`
2. **可观测 / 可回放状态**：`snapshot_store` / `replay_store` + `val (state, dispatch) = use_store(spec, initial = ...)`
3. **统一事件绑定**：`on_click("name") { ... }`、`on_input("name") fn(v) { ... }`、`on_enter("name") { ... }`
4. **控制流与弹层边界**：`suspense_with` / `transition_suspense` / `error_boundary`、`effect val` Context、`create_portal` / `portal_host` / `isolate_portals`
5. **副作用与进退场动效**：`state_effect` / `state_resource` + `use_presence` + 可测试的 `dom_fx`（`fx_focus` / `fx_flash` / `fx_log` / `fx_schedule_timer` / `fx_cancel_timer`）

组件库实现见 `ui/*`（`theme`、`components`、`form`、`display`、`overlay`），更多细节见 [Component author API](component-authoring.md)，无浏览器测试写法与示例见 [可测试性与测试示例指南](testing.md)。
