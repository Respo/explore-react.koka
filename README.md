# 用 Koka 代数效应探索 React 式 UI

> 本仓库是一个 AI 辅助开发的实验性研究原型，主要用于探索代数效应与纯函数式 UI 运行时，不面向生产环境。

这个项目尝试在 Koka 语言中实现一个 React 风格的组件框架，核心关注点是用代数效应（Algebraic Effects）承担真正的非局部控制流（`ctl` Suspense 与 Error Boundary）、动态作用域 Context（`effect val`）、无 `owner` 透传的组件组合（`react<e>`）、可测试的 `dom_fx` 副作用，以及细粒度宿主能力边界。

## 快速开始

普通业务组件只需要一个框架导入入口：

```koka
import explore/react
```

该入口统一 re-export `core`、`action`、`state` 和 `boundary` 四个模块（宿主/测试使用的 `runtime`、`inspection` 与 `renderer` 仍保持显式导入）。

启动浏览器展示站前，可以先运行两个独立的命令行示例：

```bash
yarn example:first-component
koka --target=jsnode --builddir=.koka-example --execute examples/algebraic_effects/main.kk
yarn dev
```

日常开发推荐按 6 个概念渐进学习：

1. **Elements**：内容放第一个位置参数，常用属性与事件压平为 labelled arguments（`div`、`button`、`input_text`、`textarea`、`empty` 以及表格/代码/布局元素）。
2. **Boundaries & Lifecycle**：`component(group, key) { ... }`、`components(...)` 与 `feature_root(group, key) { ... }`，并通过 `with finally` 在 `ctl` 中断时安全回退 scope。
3. **State & Events**：零样板的 `use_local("name", initial)`（内置 `bool` / `int` / `string` HMR codec）、可观测/可回放的 `use_store(spec, initial = ...)`，以及统一的 owner-free `on_click` / `on_input` / `on_enter`。
4. **Algebraic Control Flow**：`suspense` / `suspense_with` / `transition_suspense`（`ctl suspend`）、`error_boundary` / `guard_render`（`ctl fail_render`），以及原生 `effect val` Context（`current_theme`、`current_density`、`current_filter`）。
5. **Portals & Presence 动效**：`create_portal` / `portal_host` / `isolate_portals`，以及基于 `state_resource` + 可取消 `dom_fx` 定时器的 `use_presence` 进退场动画。
6. **Side Effects & Host Capabilities**：`state_effect` / `state_resource` + 可测试的 `dom_fx`（`fx_focus`、`fx_flash`、`fx_log`、`fx_schedule_timer`、`fx_cancel_timer`），以及正交拆分的 host 效应（`audit_log`、`confirm_prompt`、`clock`、`timer`、`current_operator`、`lab_api`）。

推荐阅读顺序：先看 [快速上手指南](docs/quick-start.md)，再把 [组件作者 API 速查](docs/component-authoring.md) 当作日常参考；遇到编译或恢复问题时查阅 [组件错误与诊断 cookbook](docs/component-error-cookbook.md)。进阶主题见：

- [组件生命周期与快照保留](docs/component-lifecycle.md)
- [Effect 与 Presence 生命周期](docs/effect-lifecycle.md)
- [Typed store 恢复策略](docs/store-recovery.md)
- [Domain 与 component-store transitions](docs/action-store-transitions.md)
- [可测试性与测试示例指南](docs/testing.md)

当前设计刻意区分两类状态：

- **领域状态（domain state）**：存放在应用 `model` 中，通过 typed feature action 修改；
- **组件状态（component state）**：由框架持有的 runtime tree 管理，通过可序列化的 action 或 `use_local` 修改。

这样既能让业务数据保持清晰、可序列化、可检查，也能让输入草稿、展开状态等临时 UI 状态在 Vite HMR 热替换或页面刷新后自动恢复。

## 当前组件模型

| React 概念 | 本仓库中的 Koka 实现 |
| --- | --- |
| 视图函数 | 通用组件返回 `react<e> vnode`，应用侧视图返回 `app_view vnode` |
| 带 key 的组件实例 | `component(...)` / `components(...)` |
| 可复用持久特性 | 导出组件内部持有 `feature_root(...)`，可按需暴露 labelled `key`；全局单例保持固定 identity |
| 应用根节点 runtime | 集成边界调用一次 `run_component(group = ..., key = ..., render = ...)`，内包 `portal_host { ... }` |
| 轻量局部 UI 状态 | `(value, set_value) = use_local("name", initial)`（内置 `bool` / `int` / `string` HMR codec） |
| 局部 reducer | `(state, dispatch) = use_store(spec, initial = ...)` |
| 统一事件绑定 | `on_click("name") { ... }` / `on_input("name") fn(v) { ... }` / `on_enter("name") { ... }` |
| Suspense 与错误边界 | `suspense_with` / `transition_suspense`（`ctl suspend`）与 `error_boundary`（`ctl fail_render`） |
| Portal 与 Presence 动效 | `create_portal` / `portal_host` / `isolate_portals` 与 `use_presence`（可取消 `dom_fx` 定时器） |
| render 后副作用 | `state_effect("name", deps) { ... }` |
| 可释放资源副作用 | `state_resource(name = ..., deps = ..., cleanup = ..., action = ...)` |
| 可测试 DOM 副作用 | `dom_fx`（`fx_focus`、`fx_flash`、`fx_log`、`fx_schedule_timer`、`fx_cancel_timer`） |
| Context 动态作用域 | 原生 `effect val` + `with val`（如 `current_theme`、`current_density`、`current_filter`） |
| 浏览器/服务能力 | 细粒度效应（`audit_log`、`confirm_prompt`、`clock`、`timer`、`current_operator`、`lab_api`） |
| 测试替身 | 安装替代 effect handler |

这里的目标不是 1:1 复刻 React API，而是保留它最有价值的心智模型（纯函数、不可变数据、稳定的 keyed identity 和 action），同时让序列化和能力边界显式化。

## 组件代码形态

元素的主要内容保持第一个位置参数，常用属性和事件压平为 labelled arguments，无需嵌套 `attrs` 或 `children` 记录：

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

高层公开组件遵循同一 props 规则：一个主要领域值保持位置参数，回调与配置项使用 labelled arguments（如 `on_input = ...`、`on_submit = ...`、`on_select = ...`）。

可跨应用复用的通用组件对事件效应 `e` 保持多态（`react<e> vnode`），可以直接在 Node 命令行运行，也可以零适配器地嵌入任意浏览器应用。应用专属视图统一使用 `app_view` 别名，不必在每个文件展开 `hook_scope`、state tree、scheduled effects、listener registry 和 `portal`。

单纯的函数调用不会创建组件身份；带状态的子组件需要包在 `component(...)` / `components(...)` 内，页面级持久特性则建立 `feature_root(...)`。这些边界使用 Koka 的 trailing-lambda 语法（`feature_root("todo", key) { ... }`、`component("tasks", key) { ... }`），在视觉上就能与普通纯视图 helper 区分开。

对于列表子项，统一由 `components(...)` 托管 keyed 边界：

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

导出的特性组件自己持有绝对根路径，对外只返回 `vnode`，布局层无需接收或合并 runtime 四元组：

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

默认 `key = "panel"` 保持 `todo/panel` 路径；再渲染第二个实例时，只需传入不同的 `key` 即可隔离局部 store、effect、listener 与 DOM effect marker：

```koka
todo_panel(todo_panel_state_of(item), key = "compact")
```

`feature_root(...)` 会安装不透明的 ambient identity，内部 helper 可通过 `feature_key()` 与 `feature_marker(name)` 派生局部 key 和 DOM marker，不必层层透传 `panel_key`。key 片段使用无碰撞 URI 编码。

## 组件生命周期

持久特性与普通 keyed 子组件刻意采用不同的卸载策略：

| 边界 | 未渲染时的条件 | 状态策略 |
| --- | --- | --- |
| `component(...)` / `components(...)` | 所属 feature 仍在渲染 | 清理该子分支的状态、effect metadata 与 marker |
| `feature_root(...)` | 整个 feature 未渲染 | 保留 snapshot，供 route 返回、HMR 与 reload 恢复 |
| `reset_feature(...)` | 集成层显式重置 | 立即清理整棵 feature 分支 |

完整契约、marker 格式与 `ctl` 中断回退行为见 [组件生命周期与快照保留](docs/component-lifecycle.md)。

整个应用只在集成边界安装一次 runtime 与 `portal_host`：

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

## Typed component stores

组件交互状态默认使用带 reducer 的 typed store，将状态类型、可序列化 action 类型、纯 reducer 与显式恢复策略放在一起定义：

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

无法安全用 `Replay_start` / `Replay_replace(slot)` / `Replay_reset` 压缩的状态（如计数器、累积列表、任意 toggle 历史）应使用 `snapshot_store(...)`。组件调用点只需要 `use_store`：

```koka
val (Task_editor_state(editing, draft), dispatch) = use_store(
  task_editor_store,
  initial = Task_editor_state(False, item.title))
```

在统一的 owner-free 事件回调中直接调用 `dispatch` 或 `set_*`：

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

简单 UI 开关、tab、筛选词等不需要自定义 action codec 的场景，直接使用 `val (open, set_open) = use_local("open", False)` 即可自动接入 HMR snapshot。更多恢复策略细节见 [Typed store 恢复策略](docs/store-recovery.md)。

当领域操作需要当前组件输入值时，将值放入可序列化的 domain action，并在同一闭包里先发送 domain action、再按条件推进本地 store（click 与 Enter 复用同一个 closure）：

```koka
val save_edit = fn() {
  dispatch_task(Save_task(draft))
  if draft != "" then dispatch_editor(Finish_edit) else ()
}

input_text(draft, enter = on_enter("save-edit", save_edit))
button("Save", click = on_click("save-edit", save_edit))
```

选择规则与 observation 顺序契约见 [Domain 与 component-store transitions](docs/action-store-transitions.md)。

## Listener 标识与事件派发

所有事件统一通过 `on_click` / `on_input` / `on_enter` 注册到当前组件作用域：

```koka
on_click("set-done") { dispatch_filter(Set_filter("done")) }
on_input("change-query") fn(q) { dispatch_search(Change_search_query(q)) }
on_enter("add-task") { dispatch_task(Add_task(draft)) }
```

render 期间由 `run_event_registry(...)` 收集带类型的 Koka 回调，只向 VDOM 输出短 token，经 `render_node(...)` 序列化为 `data-k-click`、`data-k-input` 或 `data-k-enter`。JS 宿主只负责把 DOM 事件委托回当前 Koka registry；registry 会自动检测重复 id 与语义漂移。

## Portal、Presence 动效与 keyed 增量补丁

弹层与通知通过代数 `portal` 效应在应用根部的 `portal_host` 统一渲染：

- `create_portal(id, layer, node)` 将 Modal、Drawer、Toast 提升出 `overflow: hidden` 祖先，放入常驻的 `__portal_overlays` 与 `__portal_toasts` 容器。
- `isolate_portals { ... }` 在 `suspense` / `error_boundary` 内缓冲弹层，并在 `ctl` 中断时自动丢弃，避免出现残留 ghost modal。
- `ui_modal` 与 `ui_drawer` 接收惰性 `body : () -> react<e> list<vnode>`，先发射自身 portal 再转发 `collect_portals(body)`，保证嵌套弹层严格叠在父弹层上方且 `Escape` 按 LIFO 逐层关闭。
- `use_presence(open, duration_ms = ...)` 组合 `use_local`、`state_resource` 与可取消 `dom_fx` 定时器（`fx_schedule_timer` / `fx_cancel_timer`），在退出动画期间保持真实 DOM 节点和内容挂载，避免命令式 `cloneNode` 闪烁。
- `explore/react/renderer.kk` 与 `runtime/inline/dom.js` 提供 keyed `sync-children` 补丁，增删或重排兄弟节点时不触碰静止节点，不打断正在播放的 CSS 动画。

## 可序列化 Action observation

domain action 与 component-store action 共用同一条 `action_envelope` observation 流：

```koka
Action_envelope(
  source = "domain",       // 或 "component"
  target = "todo/tasks/2",
  schema = "todo/task-action",
  version = 2,
  payload = "e")
```

observation 通过代数效应收集：测试使用 `capture_actions(...)`，浏览器宿主通过 `run_runtime_action_observed(...)` 记录同一条有序日志，不需观察的调用点使用 `run_runtime_action(...)`。它表示“已发送 intent”，不是通用 replay 引擎；需要重放的纯局部状态请显式选择 `replay_store(...)`。

## Snapshot、HMR 与页面刷新恢复

runtime snapshot 顶层使用 `respo/runtime-snapshot|1` header，每条 entry 保留稳定 path、schema、version 和 payload：

- 兼容旧版无 header 四字段格式；
- 未知或损坏的顶层版本安全回退为空树；
- 单个损坏 entry 只跳过自身，不影响其他合法 entry；
- `respo/effect` 仅作为 render metadata，不写入持久化快照；
- `respo/component-scope` 跨 HMR 保留普通子组件归属关系，便于下一次 render 正确清理陈旧分支。

`src/main.js` 仍使用 `koka-respo:component-state:v1` localStorage key，在 `requestAnimationFrame` 中合并写入，并在以下时机同步 flush：新 runtime 接管前、Vite HMR dispose、以及 `pagehide`。这只是临时 UI 状态的尽力恢复机制，不替代业务数据持久化。

## 代数效应的价值边界

本仓库把代数效应主要用作**显式的能力与控制流边界**，而不是强行隐藏一切：

```koka
pub effect fun confirm_action(message : string) : bool
pub effect fun wait_ms(delay : int) : ()
pub effect val current_operator : string
```

reducer 与 workflow 在 effect row 中显式声明所需能力。浏览器宿主安装生产 handler，测试在内存中安装确定性 handler（模拟确认、时间、接口响应、审计与 Context）。业务逻辑本身无需为 mock 重写。

## JavaScript 边界

JS 层保持刻意克制，只负责：

- DOM 事件委托；
- DOM 挂载、属性补丁与 keyed `_sync_children`；
- URL hash 读写；
- snapshot 持久化与 Vite HMR 交接；
- 浏览器独占能力（确认弹窗、时间戳、可取消定时器表）。

视图描述、store reducer、registry 派发、状态树管理、diff 与 patch 规划全部留在 Koka 内部。

## 仓库目录

- `app.kk`：精简的浏览器导出桥接入口。
- `explore/react.kk`：唯一的作者导入入口，re-export `core`、`action`、`state` 和 `boundary`。
- `explore/react/core.kk`：VDOM 类型与扁平元素构造器。
- `explore/react/action.kk`：可序列化 action codec、envelope 与 observation 效应。
- `explore/react/state.kk`：组件作用域、`use_local`、typed store、统一 listener、`dom_fx`、`use_presence`、effect 与生命周期。
- `explore/react/boundary.kk`：基于 `ctl` 的 `suspense`、`error_boundary` 与代数 `portal` 边界（`portal_host`、`isolate_portals`）。
- `explore/react/runtime.kk`：宿主使用的回调执行、effect 调度与 snapshot 传输。
- `explore/react/inspection.kk`：测试与 devtools 使用的只读查询。
- `explore/react/renderer.kk`：render、diff、keyed `sync-children` 与 patch 规划。
- `ui/*`：Ant Design 风格可复用组件库（`theme`、`components`、`form`、`display`、`overlay`）。
- `examples/first_component/*` 与 `examples/algebraic_effects/main.kk`：可独立运行的组件与代数效应示例。
- `docs/*`：快速上手、API 速查、错误 cookbook、生命周期与恢复策略文档。
- `demo/showcase.kk` 与 `demo/templates/*`：多页面展示站、Admin CRUD Console 与 Release Deployment Wizard。
- `demo/*`：应用外壳、特性模块、action、store 与 workflow。
- `demo/runtimeframe.kk`：在应用边界组合领域 model 与框架 runtime tree。
- `demo/tests/*`：无浏览器 Koka 单元/集成测试与确定性 effect handler（见 [可测试性与测试示例指南](docs/testing.md)）。
- `runtime/*`：仅包含 DOM 与系统 FFI（含 `_sync_children` 与可取消定时器表）。
- `src/main.js`：Vite 宿主入口、事件桥、HMR 与 snapshot 持久化。

推荐阅读顺序：

1. `examples/first_component/component.kk`
2. `explore/react/boundary.kk`
3. `explore/react/state.kk`
4. `ui/overlay.kk`
5. `demo/templates/crud.kk`
6. `demo/todo/state.kk` 与 `demo/todo/view.kk`
7. `demo/runtimeframe.kk`
8. `boilerplate/browserapp.kk`、`app.kk` 与 `src/main.js`

## 本地运行命令

仓库使用 Yarn Berry，并假设 `PATH` 中已安装 Koka：

```bash
yarn example:first-component
yarn dev
yarn test:koka
yarn check
yarn build
```

- `yarn example:first-component`：运行独立且可直接嵌入展示站的组件示例。
- `yarn dev`：编译 Koka 并启动 Vite 开发服务器。
- `yarn test:koka`：无浏览器运行全部 Koka 单元测试。
- `yarn check`：执行作者导入边界检查、`example:first-component`、Koka 编译与 Vite 生产构建。
- `yarn build`：编译 Koka 并执行 Vite 生产构建。

## 小结

这个实验把四个思路组合在一起：

1. React 式的纯函数组件与稳定的 keyed identity；
2. 基于 reducer、可序列化、支持显式恢复策略的局部 store；
3. 统一的 domain / component action observation 流；
4. 用代数效应表达 `ctl` 控制流、Context、Portal 与可测试的宿主能力。

比起逐项复刻 React API，更有价值的问题是：带类型的效应和可序列化 action，能否在不让业务代码变得繁琐的前提下，让组件边界、测试、热更新和状态演化更易于推理。
