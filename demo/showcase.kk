module demo/showcase

import demo/model
import demo/effectspanel
import demo/lab/view
import demo/tests/support
import examples/first_component/component
import ui/components
import ui/display
import ui/form
import ui/overlay
import ui/theme
import explore/react

// Ant Design-style documentation & interactive showcase pages.
// Every snippet inside `ui_demo_box` matches the real API in `explore/react`.

fun page_header(title : string, subtitle : string, tag_label : string = "") : vnode
  div([
    div([
      h1(title, class = "doc-title"),
      if tag_label == "" then empty() else ui_tag(tag_label, tone = "blue"),
    ], class = "doc-title-row"),
    p(subtitle, class = "doc-subtitle"),
  ], class = "doc-header")

// Reusable Error Boundary card proving local `ctl fail_render` isolation.
fun crashable_card<e::E>(id : string, title : string, metric : string, note : string) : react<e> vnode
  component("error-card", id) {
    val (crashed, set_crashed) = use_local("crashed", False)
    error_boundary(
      fn(err) ui_alert(
        "Boundary caught: " ++ err.code,
        err.message ++ " (Sibling cards stayed alive!)",
        tone = "error",
        action = ui_button("Retry Card", variant = "primary", size = "sm", click = on_click("retry") { set_crashed(False) }))) {
      guard_render(
        not(crashed),
        code = "E_RENDER_BOOM",
        message = "Card " ++ title ++ " threw via ctl fail_render.",
        source = id)
      ui_card(
        title,
        subtitle = note,
        extra = ui_tag("healthy", tone = "green"),
        children = [
          ui_stat("Live Metric", metric, tone = "primary"),
          div([
            ui_button("Trigger Render Error", variant = "danger", size = "sm", click = on_click("crash") { set_crashed(True) }),
          ], class = "button-row"),
        ])
    }
  }

// Home / Landing page inspired by Ant Design's homepage.
pub fun home_page(item : model, results : list<test_result>) : app_view vnode
  val passed = length(filter(results, fn(r) test_result/passed(r)))
  val total = length(results)
  val total_tasks = length(item.tasks)
  div([
    section([
      div([
        ui_tag("Koka v3.2 · Algebraic Effects", tone = "blue"),
        ui_tag("Owner-free react<e>", tone = "green"),
      ], class = "hero-tags"),
      h1("Algebraic Effects UI Framework in Koka", class = "hero-title"),
      p("A clean, pure functional React experiment powered by Koka's non-resuming ctl boundaries (Suspense & Error Boundary), dynamic effect val Context, and composable owner-free react<e> components.", class = "hero-subtitle"),
      div([
        ui_button("Browse Components", variant = "primary", size = "lg", click = on_click("hero-components") { emit_route("components-general") }),
        ui_button("Explore Effects", size = "lg", click = on_click("hero-effects") { emit_route("effects-suspense") }),
        ui_button("Open Templates", variant = "dashed", size = "lg", click = on_click("hero-templates") { emit_route("todo") }),
      ], class = "hero-actions"),
      div([
        ui_stat("In-Process Checks", passed.show ++ " / " ++ total.show, tone = "success", hint = "Koka pure tests"),
        ui_stat("Task Items", total_tasks.show, tone = "primary", hint = "live workspace"),
        ui_stat("Core Author Modules", "4", hint = "core · action · state · boundary"),
        ui_stat("Global Context", "theme + density", hint = "dynamic effect val"),
      ], class = "hero-stats"),
    ], class = "hero-card"),

    section([
      ui_card(
        "Suspense (ctl suspend)",
        subtitle = "True non-local unwinding replaces hand-written loading branches; transition_suspense keeps stale UI visible during refresh.",
        extra = ui_tag("ctl", tone = "blue"),
        children = [
          ui_button("Try Suspense Demo →", variant = "text", size = "sm", click = on_click("pillar-suspense") { emit_route("effects-suspense") }),
        ]),
      ui_card(
        "Error Boundary (ctl fail_render)",
        subtitle = "Any subtree can abort rendering to the nearest error_boundary while finally unwinds hook scopes cleanly.",
        extra = ui_tag("ctl", tone = "red"),
        children = [
          ui_button("Try Error Boundary →", variant = "text", size = "sm", click = on_click("pillar-error") { emit_route("effects-error") }),
        ]),
      ui_card(
        "Dynamic Context (effect val)",
        subtitle = "Zero prop-drilling: read current_theme, current_density, or current_filter anywhere and override any subtree with with val.",
        extra = ui_tag("effect val", tone = "amber"),
        children = [
          ui_button("Try Context Override →", variant = "text", size = "sm", click = on_click("pillar-context") { emit_route("effects-context") }),
        ]),
      ui_card(
        "Owner-Free Components (react<e>)",
        subtitle = "Generic components drop straight into any app without global model adapters. Simple state uses use_local; replayable state uses use_store.",
        extra = ui_tag("polymorphic", tone = "green"),
        children = [
          ui_button("See Live Component →", variant = "text", size = "sm", click = on_click("pillar-components") { emit_route("components-general") }),
        ]),
    ], class = "pillar-grid"),

    feature_root("home-showcase", "mini") {
      ui_card(
        "Live Interactive Composition Preview",
        subtitle = "These three widgets are completely polymorphic (react<e> vnode) — the first one is imported verbatim from examples/first_component/component.kk.",
        extra = ui_tag("zero adapters", tone = "green"),
        children = [
          div([
            div([disclosure_panel(key = "home-panel")], class = "mini-panel"),
            div([ui_counter_widget("home-counter", "Local int state (use_local)", initial = 1)], class = "mini-panel"),
            div([
              ui_accordion("home-acc", [
                Accordion_item("a1", "Why Koka?", "Built-in row-polymorphic algebraic effects turn React primitives into ordinary language handlers."),
                Accordion_item("a2", "Why ctl?", "Suspense and Error Boundaries are real control-flow aborts, not manual boolean flags."),
                Accordion_item("a3", "Why owner-free?", "So standalone examples and UI kit components compose directly into any app."),
              ]),
            ], class = "mini-panel"),
          ], class = "preview-grid-3"),
        ])
    },
  ], key = "home-page", class = "home-page")

// Components Section: General, Forms, Display, State, Portals & Overlays
fun forms_demo_page() : app_view vnode
  feature_root("showcase-forms", "page") {
    val (sw_on, set_sw) = use_local("sw", True)
    val (cb_on, set_cb) = use_local("cb", True)
    val (seg_val, set_seg) = use_local("seg", "week")
    val (radio_val, set_radio) = use_local("radio", "canary")
    val (sel_val, set_sel) = use_local("sel", "ap-sg")
    val (num_val, set_num) = use_local("num", 8)
    val (name_val, set_name) = use_local("name", "koka-respo")
    val (notes_val, set_notes) = use_local("notes", "Pure functional UI powered by algebraic effects.")
    div([
      page_header(
        "Data Entry Components",
        "Owner-free Ant Design-inspired form widgets. Each control wraps itself in component(...) so multiple instances coexist with zero listener collisions.",
        tag_label = "ui/form"),
      ui_demo_box(
        "demo-toggles",
        "Switch, Checkbox, Segmented & Radio",
        "Interactive toggles and selection controls backed by use_local.",
        "ui_switch(\"alerts\", sw_on, \"Alerts Enabled\", on_toggle = fn() set_sw(not(sw_on)))\nui_segmented(\"range\", [Select_option(\"day\", \"Day\"), Select_option(\"week\", \"Week\")], seg_val, on_change = fn(v) set_seg(v))",
        div([
          div([
            ui_switch("demo-sw", sw_on, if sw_on then "Alerts Enabled" else "Alerts Muted", on_toggle = fn() set_sw(not(sw_on))),
            ui_checkbox("demo-cb", cb_on, "Persist draft to HMR snapshot", on_toggle = fn() set_cb(not(cb_on))),
          ], class = "button-row"),
          ui_divider(),
          div([
            ui_segmented("demo-seg", [
              Select_option("day", "Day"),
              Select_option("week", "Week"),
              Select_option("month", "Month"),
            ], seg_val, on_change = fn(v) set_seg(v)),
            ui_tag("selected: " ++ seg_val, tone = "blue"),
          ], class = "button-row"),
          ui_radio_group("demo-radio", [
            Select_option("canary", "Canary 10%"),
            Select_option("rolling", "Rolling Update"),
            Select_option("blue-green", "Blue-Green"),
          ], radio_val, on_change = fn(v) set_radio(v)),
        ], class = "stack")),
      ui_demo_box(
        "demo-inputs",
        "Input, TextArea, Select & InputNumber",
        "Controlled inputs, validated hints, stateful Select dropdown, and numeric stepper.",
        "ui_input_field(\"svc\", \"Service Name\", name_val, on_change = fn(v) set_name(v))\nui_select(\"region\", region_opts, sel_val, on_change = fn(v) set_sel(v))\nui_input_number(\"replicas\", \"Replicas\", num_val, min_val = 1, max_val = 32, on_change = fn(v) set_num(v))",
        div([
          div([
            ui_input_field("demo-name", "Service Name", name_val, hint = "Used across rollout manifests.", error = if trim(name_val) == "" then "Service name cannot be empty." else "", on_change = fn(v) set_name(v)),
            div([
              span("Region", class = "ui-field-label"),
              ui_select("demo-sel", [
                Select_option("ap-sg", "ap-sg (Singapore)"),
                Select_option("us-east", "us-east (Virginia)"),
                Select_option("eu-west", "eu-west (Frankfurt)"),
              ], sel_val, on_change = fn(v) set_sel(v)),
            ], class = "ui-field"),
          ], class = "preview-grid"),
          ui_textarea_field("demo-notes", "Notes", notes_val, rows = 2, on_change = fn(v) set_notes(v)),
          div([
            ui_input_number("demo-num", "Replicas", num_val, min_val = 1, max_val = 32, step = 1, on_change = fn(v) set_num(v)),
            ui_progress(num_val * 3, label = "Cluster Capacity", tone = if num_val > 20 then "amber" else "green"),
          ], class = "preview-grid"),
        ], class = "stack")),
    ], class = "doc-stack")
  }

fun display_demo_page() : app_view vnode
  feature_root("showcase-display", "page") {
    val (step, set_step) = use_local("step", 1)
    val (page, set_page) = use_local("page", 1)
    div([
      page_header(
        "Navigation & Data Display",
        "Breadcrumb, Steps, Pagination, Descriptions, Badges, Progress, Timeline, and Result components built purely on explore/react.",
        tag_label = "ui/display"),
      ui_demo_box(
        "demo-nav-display",
        "Breadcrumb, Steps & Pagination",
        "Click Next/Prev to advance the Steps indicator and switch pages.",
        "ui_breadcrumb([\"Home\", \"Components\", \"Data Display\"])\nui_steps(step, [Step_item(\"Config\", \"Init\"), Step_item(\"Build\", \"Koka\"), Step_item(\"Verify\", \"Tests\")])\nui_pagination(\"demo-pag\", page, total_items = 24, page_size = 6, on_page = fn(p) set_page(p))",
        div([
          ui_breadcrumb(["Home", "Components", "Data Display"]),
          ui_divider(),
          ui_steps(step, [
            Step_item("Design", "Define effects"),
            Step_item("Implement", "Write pure UI"),
            Step_item("Verify", "Run Koka tests"),
            Step_item("Ship", "Bundle jsweb"),
          ]),
          div([
            ui_button("← Prev Step", size = "sm", click = on_click("prev-step") { set_step(if step > 0 then step - 1 else 0) }),
            ui_button("Next Step →", variant = "primary", size = "sm", click = on_click("next-step") { set_step(if step < 3 then step + 1 else 3) }),
          ], class = "button-row"),
          ui_divider(),
          ui_pagination("demo-pag", page, total_items = 24, page_size = 6, on_page = fn(pnum) set_page(pnum)),
        ], class = "stack")),
      ui_demo_box(
        "demo-data-display",
        "Descriptions, Timeline & Result",
        "Rich structured information cards used inside drawers and completion screens.",
        "ui_descriptions([Desc_item(\"Compiler\", \"Koka v3.2.3\"), Desc_item(\"Portals\", \"Algebraic effect\")])\nui_timeline([Timeline_item(\"09:00\", \"Portal Effect\", \"Escapes overflow: hidden.\")])",
        div([
          ui_descriptions([
            Desc_item("Framework", "koka-respo"),
            Desc_item("Boundary", "ctl suspend / ctl fail_render"),
            Desc_item("Portals", "emit_portal -> .portal-root"),
            Desc_item("Context", "effect val (theme, density)"),
          ], columns = 2),
          ui_divider("Activity Timeline"),
          ui_timeline([
            Timeline_item("T+0s", "Core Refactored", "Owner-free react<e> and unified on_click/on_input/on_enter.", tone = "green"),
            Timeline_item("T+1s", "Portals Added", "Nested Modal -> Drawer -> Toast with LIFO Escape.", tone = "blue"),
            Timeline_item("T+2s", "Templates Ready", "Admin CRUD Console and Deployment Wizard.", tone = "amber"),
          ]),
          ui_divider("Result State"),
          ui_result("success", "All Systems Operational", "Every Ant Design-style widget and Portal layer runs strictly inside Koka."),
        ], class = "stack")),
    ], class = "doc-stack")
  }

fun portal_playground() : app_view vnode
  component("portal-playground", "stack") {
    val (outer_modal, set_outer_modal) = use_local("outer-modal", False)
    val (nested_drawer, set_nested_drawer) = use_local("nested-drawer", False)
    val (clip_modal, set_clip_modal) = use_local("clip-modal", False)
    val (last_action, set_last_action) = use_local("last-action", "none")

    val outer_modal_node = ui_modal(
      "pg-outer-modal",
      open = outer_modal,
      title = "Layer 1 · Outer Portal Modal",
      subtitle = "Mounted at .portal-root via Koka's portal algebraic effect with native use_presence animations.",
      on_close = fn() { set_nested_drawer(False); set_outer_modal(False) },
      body = fn() [
        p("Click below to open a second-level Drawer stacked strictly ABOVE this Modal, then press Escape twice to observe LIFO exit animation.", class = "case-detail"),
        div([
          ui_button("Open Nested Drawer (Layer 2)", variant = "primary", click = on_click("open-nested-drawer") { set_nested_drawer(True) }),
          ui_button("Emit Info Toast", click = on_click("outer-toast") {
            push_toast("Portal Toast", "Emitted directly from Layer 1 Modal.", tone = "info")
            set_last_action("info-toast")
          }),
        ], class = "button-row"),
        ui_drawer(
          "pg-nested-drawer",
          open = nested_drawer,
          title = "Layer 2 · Nested Portal Drawer",
          subtitle = "Emitted from inside the Modal! Press Escape to close ONLY this Drawer first.",
          extra = ui_tag("nested", tone = "amber"),
          on_close = fn() set_nested_drawer(False),
          body = fn() [
            ui_alert("LIFO Escape Active", "This Drawer sits strictly above the outer Modal inside .portal-layer-overlays.", tone = "info"),
            div([
              ui_popconfirm(
                "pg-drawer-pc",
                "Confirm Action (Popconfirm)",
                "Fire a global Toast?",
                description = "Proves Popconfirm works cleanly inside a nested Portal Drawer.",
                confirm_label = "Send Toast",
                trigger_variant = "primary",
                on_confirm = fn() {
                  push_toast("Nested Popconfirm Confirmed", "Triggered inside Layer 2 Drawer inside Layer 1 Modal.", tone = "success")
                  set_last_action("popconfirm-toast")
                }),
              ui_button("Emit Warning Toast", click = on_click("emit-warn-toast") {
                push_toast("Toast Layer", "Toasts render separately inside .portal-layer-toasts above all overlays.", tone = "warning")
                set_last_action("warn-toast")
              }),
            ], class = "button-row"),
          ],
          footer = [
            ui_button("Close Drawer", variant = "primary", click = on_click("close-nested-drawer") { set_nested_drawer(False) }),
          ]),
      ],
      footer = [
        ui_button("Close Modal", click = on_click("close-outer-modal") { set_nested_drawer(False); set_outer_modal(False) }),
      ])

    val clipped_escape_modal = ui_modal(
      "pg-clip-modal",
      open = clip_modal,
      title = "Escaped overflow: hidden!",
      subtitle = "The trigger lived inside a clipped 120px overflow:hidden box, yet this Modal rendered cleanly at .portal-root.",
      on_close = fn() set_clip_modal(False),
      body = fn() [
        ui_result("success", "Portal Escape Verified", "Because create_portal emits into portal_host at the app root, ancestor overflow/z-index clipping cannot trap this dialog."),
      ],
      footer = [
        ui_button("Close", variant = "primary", click = on_click("close-clip-modal") { set_clip_modal(False) }),
      ])

    div([
      div([
        div([
          strong("Clipped Parent (overflow: hidden; max-height: 120px)"),
          p("Without algebraic portals, any modal rendered here would be clipped and unusable.", class = "case-detail"),
          ui_button("Open Portal Modal from Clipped Box", variant = "primary", size = "sm", click = on_click("open-clip-modal") { set_clip_modal(True) }),
        ], class = "overflow-clip-box"),
        div([
          strong("3-Layer Nested Portal Stack"),
          p("Last interaction: " ++ last_action, class = "mono case-detail"),
          div([
            ui_button("Open Outer Modal (Layer 1)", variant = "primary", size = "sm", click = on_click("open-outer-modal") { set_outer_modal(True) }),
            ui_button("Push Toast", size = "sm", click = on_click("direct-toast") {
              push_toast("Global Toast", "Rendered via Portal_toast at top-right.", tone = "success")
              set_last_action("direct-toast")
            }),
          ], class = "button-row"),
        ], class = "mini-panel"),
      ], class = "preview-grid"),
      ui_divider("Dropdown, Popover & Popconfirm"),
      div([
        ui_dropdown("demo-dd", "Actions Menu", [
          Menu_action("dup", "Duplicate Item"),
          Menu_action("exp", "Export Snapshot"),
          Menu_action("del", "Delete Item", danger = True),
        ], on_select = fn(aid) {
          push_toast("Dropdown Selected", "Action: " ++ aid, tone = if aid == "del" then "error" else "info")
          set_last_action("dropdown:" ++ aid)
        }),
        ui_popover("demo-pop", "Open Popover", "Algebraic Context Tip", [
          p("This popover uses local component state and inherits Theme/Density tokens automatically.", class = "case-detail"),
        ]),
        ui_popconfirm("demo-pc", "Delete Record", "Are you sure?", description = "This emits a confirmation toast.", confirm_label = "Yes, Delete", on_confirm = fn() {
          push_toast("Confirmed", "Popconfirm action executed.", tone = "warning")
          set_last_action("popconfirm")
        }),
      ], class = "button-row"),
      outer_modal_node,
      clipped_escape_modal,
    ], class = "stack")
  }

pub fun components_page(item : model, results : list<test_result>) : app_view vnode
  val r = item.route_name
  if r == "components-forms" then
    forms_demo_page()
  else if r == "components-display" then
    display_demo_page()
  else if r == "components-state" then
    feature_root("showcase-state", "page") {
      div([
        page_header(
          "Stateful Components",
          "Progressive local state: start with zero-boilerplate use_local(name, initial), then upgrade to typed use_store when you need replay recovery or agent action observation.",
          tag_label = "use_local / use_store"),
        ui_demo_box(
          "demo-counter",
          "Counter with use_local (int codec)",
          "Implicit ?state_codec resolves int/state_codec automatically and persists across Vite HMR.",
          "pub fun ui_counter_widget<e::E>(id : string, label : string, initial : int = 0) : react<e> vnode\n  component(\"ui-counter\", id) {\n    val (count, set_count) = use_local(\"count\", initial)\n    div([\n      ui_button(\"-\", click = on_click(\"dec\") { set_count(count - 1) }),\n      strong(count.show),\n      ui_button(\"+\", variant = \"primary\", click = on_click(\"inc\") { set_count(count + 1) }),\n    ])\n  }",
          ui_counter_widget("showcase-counter", "Interactive clicks", initial = 4)),
        ui_demo_box(
          "demo-tabs",
          "Stateful Tabs",
          "Tab selection lives inside the component's keyed scope without touching the global model.",
          "ui_tabs(\"demo\", [\n  Tab_item(\"overview\", \"Overview\", p(\"Pure expression tree\")),\n  Tab_item(\"effects\", \"Effects\", p(\"Row-polymorphic handlers\")),\n  Tab_item(\"hmr\", \"HMR\", p(\"Snapshot persisted automatically\")),\n])",
          ui_tabs("showcase-tabs", [
            Tab_item("overview", "Overview", p("Tabs render directly as expressions from pure Koka state.", class = "case-detail")),
            Tab_item("effects", "Algebraic Effects", p("No owner parameter threading — on_click registers straight into listener_registry<e>.", class = "case-detail")),
            Tab_item("hmr", "HMR Recovery", p("Switching routes or hot-reloading preserves the active tab automatically.", class = "case-detail")),
          ])),
        ui_demo_box(
          "demo-accordion",
          "Accordion / Collapse",
          "Controlled expansion state in 10 lines of Koka with trailing-lambda event handlers.",
          "val (open_id, set_open_id) = use_local(\"open-item\", \"first\")\nbutton(item.title, click = on_click(\"acc-\" ++ item.id) {\n  set_open_id(if is_open then \"\" else item.id)\n})",
          ui_accordion("showcase-acc", [
            Accordion_item("s1", "When to use use_local?", "For self-contained UI state like drawers, expanded rows, tabs, or local counters."),
            Accordion_item("s2", "When to use use_store?", "When you want typed action codecs, session replay recovery, or action stream observability."),
            Accordion_item("s3", "Does use_local survive HMR?", "Yes! Built-in bool, int, and string codecs serialize cleanly into the runtime snapshot."),
          ])),
      ], class = "doc-stack")
    }
  else if r == "components-overlays" || r == "effects-dialogs" then
    feature_root("showcase-overlays", "page") {
      div([
        page_header(
          "Portals & Overlays",
          "Algebraic create_portal lifts Modals, Drawers, and Toasts to .portal-root at the app root — escaping overflow: hidden ancestors with LIFO Escape dismissal.",
          tag_label = "portal effect"),
        ui_demo_box(
          "demo-portal-stack",
          "Portal Escape, Nested Layer Stack & Presence Animations",
          "Enter/exit animations run natively via use_presence + state_resource + cancellable dom_fx timers (no cloneNode). Nested Modal -> Drawer -> Toast always stacks in exact order with LIFO Escape.",
          "val presence = use_presence(open, duration_ms = 220)\n// Emit parent FIRST, then forward nested portals from lazy body()\nval (body_nodes, nested) = collect_portals(body)\nemit_portal(Portal_entry(\"modal-\" ++ id, Portal_modal, shell(body_nodes, presence)))\nforeach(nested, fn(entry) emit_portal(entry))",
          portal_playground()),
        effects_panel(item, results),
        div([
          ui_card("Alerts & Status Banners", children = [
            ui_alert("Info", "Component updates are batched through the Koka diff/patch pipeline.", tone = "info"),
            ui_alert("Success", "All Koka unit tests execute purely in-process without a browser.", tone = "success"),
            ui_alert("Warning", "Unreachable child components automatically sweep their local state.", tone = "warning"),
            ui_alert("Error", "Render failures unwind safely to the nearest error_boundary.", tone = "error"),
          ]),
          ui_card("Skeleton & Empty States", children = [
            ui_skeleton("Loading diagnostics...", "Rendered whenever ctl suspend unwinds to a suspense boundary."),
            ui_empty_state("No matching items", "Try adjusting your search query or filter criteria."),
          ]),
        ], class = "preview-grid"),
      ], class = "doc-stack")
    }
  else
    feature_root("showcase-general", "page") {
      div([
        page_header(
          "General Components",
          "Clean, Ant Design-inspired primitives built strictly with import explore/react. Every widget keeps its primary content positional and styling props flat.",
          tag_label = "ui/components"),
        ui_demo_box(
          "demo-buttons",
          "Button Variants & Sizes",
          "Primary, default, dashed, danger, and text styles across small, medium, and large sizes.",
          "div([\n  ui_button(\"Primary\", variant = \"primary\"),\n  ui_button(\"Default\"),\n  ui_button(\"Dashed\", variant = \"dashed\"),\n  ui_button(\"Danger\", variant = \"danger\"),\n  ui_button(\"Text\", variant = \"text\"),\n], class = \"button-row\")",
          div([
            div([
              ui_button("Primary", variant = "primary"),
              ui_button("Default"),
              ui_button("Dashed", variant = "dashed"),
              ui_button("Danger", variant = "danger"),
              ui_button("Text", variant = "text"),
            ], class = "button-row"),
            div([
              ui_button("Small", variant = "primary", size = "sm"),
              ui_button("Medium", variant = "primary", size = "md"),
              ui_button("Large", variant = "primary", size = "lg"),
            ], class = "button-row"),
          ], class = "stack")),
        ui_demo_box(
          "demo-tags-stats",
          "Tags, Badges, Progress & Statistic Cards",
          "Semantic status tags, numeric badges, progress bars, and crisp metric tiles used across templates.",
          "div([\n  ui_badge(\"Alerts\", 5, tone = \"red\"),\n  ui_progress(72, label = \"Rollout\", tone = \"green\"),\n  ui_tag(\"ctl suspend\", tone = \"blue\"),\n], class = \"stack\")",
          div([
            div([
              ui_tag("neutral"),
              ui_tag("ctl suspend", tone = "blue"),
              ui_tag("healthy", tone = "green"),
              ui_tag("refreshing", tone = "amber"),
              ui_tag("failed", tone = "red"),
              ui_badge("Incidents", 3, tone = "red"),
              ui_badge("Checks", 89, tone = "green"),
            ], class = "button-row"),
            ui_progress(76, label = "Component Kit Coverage", tone = "blue"),
            div([
              ui_stat("Active Effects", "7", tone = "primary", hint = "incl. portal effect"),
              ui_stat("Build Target", "jsweb + jsnode", tone = "success", hint = "Koka v3.2.3"),
              ui_stat("Author Import", "explore/react", hint = "single entry point"),
            ], class = "stats-row"),
          ], class = "stack")),
        ui_demo_box(
          "demo-first-component",
          "Cross-App Composability (examples/first_component)",
          "The exact disclosure_panel standalone example embedded live inside the showcase app — zero wrappers, zero adapters, typed observable actions included.",
          "import examples/first_component/component\n\n// Same function runs in Node CLI AND inside the browser showcase:\ndisclosure_panel(key = \"showcase-embed\")",
          disclosure_panel(key = "showcase-embed")),
      ], class = "doc-stack")
    }

// Effects Section: Suspense, Error Boundary, Context, Lifecycle
pub fun effects_showcase_page(item : model, results : list<test_result>) : <current_theme,current_density,hook_scope,hook_state,local_state_read,local_state_write,hook_effects,listener_registry<app_event_effect>,portal,div> vnode
  val r = item.route_name
  if r == "effects-error" then
    feature_root("showcase-error", "page") {
      div([
        page_header(
          "Error Boundary (ctl fail_render)",
          "Non-local error recovery without try/catch pyramids or class components. Crash any card below — its siblings stay fully interactive, and finally protects hook scopes.",
          tag_label = "ctl fail_render"),
        ui_demo_box(
          "demo-error-boundary",
          "Isolated Card Recovery Playground",
          "Click 'Trigger Render Error' on any card to invoke guard_render -> ctl fail_render. Click 'Retry Card' to recover.",
          "error_boundary(fallback = fn(err) ui_alert(err.code, err.message, tone = \"error\")) {\n  guard_render(not(crashed), code = \"E_RENDER_BOOM\", message = \"Card failed\")\n  ui_card(title, children = ...)\n}",
          div([
            crashable_card("err-auth", "Edge Auth Service", "99.98%", "Handles JWT validation and pop warmup."),
            crashable_card("err-queue", "Replay Queue", "42 msg/s", "Buffers typed action envelopes for audit."),
            crashable_card("err-cache", "Asset Cache", "94.1% hit", "Serves static bundles and thumbnails."),
          ], class = "preview-grid-3")),
      ], class = "doc-stack")
    }
  else if r == "effects-context" || r == "effects-core" then
    feature_root("showcase-context", "page") {
      div([
        page_header(
          "Dynamic Context (effect val)",
          "Koka's built-in effect val and with val give you React Context with zero provider boilerplate and full type checking.",
          tag_label = "effect val"),
        ui_demo_box(
          "demo-theme-override",
          "Nested Theme & Density Override",
          "Toggle the global Theme or Density in the top header bar. Notice how the right-hand card locally overrides BOTH via with_theme(Theme_slate) + with_density(Density_compact).",
          "val inherited = ui_card(\"Inherited Context\", ...)\nval overridden = with_theme(Theme_slate) {\n  with_density(Density_compact) {\n    ui_card(\"Local Override (slate + compact)\", ...)\n  }\n}",
          div([
            div([
              ui_card(
                "Inherited Global Context",
                subtitle = "Follows the header bar switches dynamically.",
                extra = ui_tag(theme_name(current_theme) ++ " · " ++ density_name(current_density), tone = "blue"),
                children = [
                  p("Read directly from current_theme and current_density without props.", class = "case-detail"),
                  div([
                    ui_button("Primary Action", variant = "primary", size = "sm", click = on_click("ctx-toggle-theme") {
                      set_theme_name(if item.theme_name == "slate" then "light" else "slate")
                    }),
                    ui_button("Toggle Density", size = "sm", click = on_click("ctx-toggle-density") {
                      set_density_name(if item.density_name == "compact" then "comfortable" else "compact")
                    }),
                  ], class = "button-row"),
                ]),
            ], class = surface_classes("context-zone")),
            with_theme(Theme_slate) {
              with_density(Density_compact) {
                div([
                  ui_card(
                    "Local Subtree Override",
                    subtitle = "Pinned via with_theme(Theme_slate) + with_density(Density_compact).",
                    extra = ui_tag(theme_name(current_theme) ++ " · " ++ density_name(current_density), tone = "amber"),
                    children = [
                      p("Everything nested inside this with val scope automatically sees slate + compact tokens.", class = "case-detail"),
                      ui_tag("isolated subtree", tone = "green"),
                    ]),
                ], class = surface_classes("context-zone context-zone-override"))
              }
            },
          ], class = "preview-grid")),
        ui_demo_box(
          "demo-filter-context",
          "Ambient Filter Projection (current_filter)",
          "The exact same visible_tasks reducer function projects active or done lists solely by swapping with val current_filter.",
          "pub fun tasks_for(filter_name : string, tasks : list<task>) : <div> list<task>\n  with val current_filter = filter_name\n  visible_tasks(tasks)",
          ambient_filter_case(item)),
      ], class = "doc-stack")
    }
  else if r == "effects-lifecycle" || r == "effects-workflow" || r == "effects-state" || r == "effects-timer" then
    div([
      page_header(
        "Lifecycle & Host Effects",
        "Explicit state_resource setup/cleanup using the dom_fx algebraic effect, paired with orthogonal host effects (audit_log, clock, timer, confirm_prompt, lab_api).",
        tag_label = "dom_fx"),
      effects_panel(item, results),
    ], class = "doc-stack")
  else
    div([
      page_header(
        "Suspense & Transition (ctl suspend)",
        "The bridge below uses real non-resuming ctl suspend: outer shell requests keep stale UI visible through transition_suspense, while nested diagnostics suspend into their own fallback.",
        tag_label = "ctl suspend"),
      ui_demo_box(
        "demo-suspense-bridge",
        "Two-Stage Algebraic Suspense Bridge",
        "Click any case to watch the outer shell resolve first and nested diagnostics resolve second via ctl suspend.",
        "transition_suspense(stale = stale_shell, fallback = fn(req) skeleton(req)) {\n  val shell = await_resource(\"shell\", key, note, shell_ready, case_item)\n  article([\n    h3(shell.title),\n    suspense_with(fallback = fn(req) nested_skeleton(req)) {\n      val detail = await_resource(\"detail\", key, note, detail_ready, shell.lines)\n      detail_list(detail)\n    }\n  ])\n}",
        lab_panel(item)),
    ], class = "doc-stack")
