module demo/templates/wizard

import demo/model
import ui/components
import ui/display
import ui/form
import ui/overlay
import ui/theme
import explore/react

// Multi-Step Release Deployment Wizard template.
// Stress-tests: Steps + multi-field forms + Context override (with_theme slate)
// + Portal approval gate Modal + global lab.activity_log integration + Result + Timeline.

pub fun wizard_template_page() : app_view vnode
  feature_root("template-wizard", "page") {
    val (step, set_step) = use_local("step", 0)
    val (service_name, set_service_name) = use_local("service", "edge-auth-gateway")
    val (region, set_region) = use_local("region", "ap-sg")
    val (notes, set_notes) = use_local("notes", "Warm new POP manifests and promote canary slice.")
    val (notify_oncall, set_notify) = use_local("notify", True)
    val (strategy, set_strategy) = use_local("strategy", "canary")
    val (replicas, set_replicas) = use_local("replicas", 6)
    val (auto_rollback, set_rollback) = use_local("rollback", True)
    val (err, set_err) = use_local("err", "")
    val (gate_open, set_gate_open) = use_local("gate-open", False)

    val readiness =
      (if trim(service_name) != "" then 40 else 0) +
      (if replicas >= 2 then 30 else 15) +
      (if auto_rollback then 20 else 0) +
      (if notify_oncall then 10 else 0)

    val step_body =
      if step == 0 then
        ui_card("Step 1 · Basic Release Config", subtitle = "Configure the target service, region, and notification settings.", children = [
          if err == "" then empty() else ui_alert("Missing Field", err, tone = "error"),
          ui_input_field("wiz-service", "Service Name", service_name, placeholder = "e.g. edge-auth-gateway", on_change = fn(v) { set_service_name(v); set_err("") }),
          div([
            span("Target Region", class = "ui-field-label"),
            ui_select(
              "wiz-region",
              [
                Select_option("ap-sg", "ap-sg (Singapore)"),
                Select_option("us-east", "us-east (Virginia)"),
                Select_option("eu-west", "eu-west (Frankfurt)"),
              ],
              region,
              on_change = fn(v) set_region(v)),
          ], class = "ui-field"),
          ui_textarea_field("wiz-notes", "Release Notes", notes, rows = 3, placeholder = "Describe changes and rollback criteria...", on_change = fn(v) set_notes(v)),
          ui_checkbox("wiz-notify", notify_oncall, "Notify on-call channel before rollout begins", on_toggle = fn() set_notify(not(notify_oncall))),
          div([
            ui_button("Next: Rollout Strategy →", variant = "primary", click = on_click("step0-next") {
              if trim(service_name) == "" then set_err("Service name is required before continuing.")
              else { set_err(""); set_step(1) }
            }),
          ], class = "button-row wizard-actions"),
        ])
      else if step == 1 then
        ui_card("Step 2 · Rollout Strategy", subtitle = "Choose deployment strategy, replica count, and safety guardrails.", children = [
          div([
            span("Deployment Strategy", class = "ui-field-label"),
            ui_radio_group(
              "wiz-strategy",
              [
                Select_option("canary", "Canary 10% (Gradual verification)"),
                Select_option("rolling", "Rolling Update (Zero-downtime batches)"),
                Select_option("blue-green", "Blue-Green (Instant traffic swap)"),
              ],
              strategy,
              on_change = fn(v) set_strategy(v)),
          ], class = "ui-field"),
          ui_input_number("wiz-replicas", "Target Replicas", replicas, min_val = 1, max_val = 32, step = 1, on_change = fn(v) set_replicas(v)),
          ui_switch("wiz-rollback", auto_rollback, if auto_rollback then "Auto-rollback on P1 alert (enabled)" else "Auto-rollback disabled", on_toggle = fn() set_rollback(not(auto_rollback))),
          ui_progress(readiness, label = "Release Readiness Score", tone = if readiness >= 80 then "green" else "amber"),
          div([
            ui_button("← Back", click = on_click("step1-back") { set_step(0) }),
            ui_button("Next: Review & Gate →", variant = "primary", click = on_click("step1-next") { set_step(2) }),
          ], class = "button-row wizard-actions"),
        ])
      else if step == 2 then
        div([
          div([
            ui_card("Step 3 · Review Configuration", subtitle = "Verify parameters before opening the Portal approval gate.", children = [
              ui_descriptions([
                Desc_item("Service", service_name),
                Desc_item("Region", region),
                Desc_item("Strategy", strategy),
                Desc_item("Replicas", replicas.show),
                Desc_item("Auto-Rollback", if auto_rollback then "Enabled" else "Off"),
                Desc_item("Notify On-Call", if notify_oncall then "Yes" else "No"),
              ], columns = 2),
              ui_divider("Release Notes"),
              p(if trim(notes) == "" then "No notes provided." else notes, class = "case-detail"),
              ui_progress(readiness, label = "Readiness Gate", tone = if readiness >= 80 then "green" else "amber"),
            ]),
            with_theme(Theme_slate) {
              with_density(Density_compact) {
                div([
                  ui_card(
                    "Live Manifest Preview",
                    subtitle = "Rendered inside with_theme(Theme_slate) + with_density(Density_compact).",
                    extra = ui_tag("slate · compact", tone = "amber"),
                    children = [
                      ui_code_block(
                        "service: " ++ service_name ++ "\n" ++
                        "region: " ++ region ++ "\n" ++
                        "strategy: " ++ strategy ++ "\n" ++
                        "replicas: " ++ replicas.show ++ "\n" ++
                        "auto_rollback: " ++ auto_rollback.show ++ "\n" ++
                        "notify_oncall: " ++ notify_oncall.show ++ "\n" ++
                        "readiness: " ++ readiness.show ++ "%"),
                    ]),
                ], class = surface_classes("context-zone context-zone-override"))
              }
            },
          ], class = "preview-grid"),
          div([
            ui_button("← Back", click = on_click("step2-back") { set_step(1) }),
            ui_button("Launch Release (Open Gate Modal)", variant = "primary", click = on_click("open-gate") { set_gate_open(True) }),
          ], class = "button-row wizard-actions"),
        ], class = "doc-stack")
      else
        ui_card("Deployment Complete", children = [
          ui_result(
            "success",
            "Release Launched: " ++ service_name,
            "Recorded in global Incident Ops activity log and emitted a success Toast via Portal_toast.",
            extra = div([
              ui_button("Open Incident Ops Console", variant = "primary", click = on_click("go-ops") { emit_route("lab-board") }),
              ui_button("Start Another Release", click = on_click("restart-wiz") {
                set_step(0)
                set_gate_open(False)
              }),
            ], class = "button-row")),
          ui_divider("Rollout Timeline"),
          ui_timeline([
            Timeline_item("T+00s", "Approval Gate Passed", "Confirmed via Portal_modal with readiness " ++ readiness.show ++ "%.", tone = "green"),
            Timeline_item("T+04s", "Manifest Published", "Shipped " ++ service_name ++ " to " ++ region ++ " (" ++ replicas.show ++ " replicas).", tone = "blue"),
            Timeline_item("T+12s", "Strategy Active", "Running " ++ strategy ++ (if auto_rollback then " with auto-rollback armed." else ".") , tone = "amber"),
          ]),
        ])

    val gate_modal = ui_modal(
      "wiz-launch-gate",
      open = gate_open,
      title = "Final Release Gate Approval",
      subtitle = "Confirming records the deployment in the global Ops Console and notifies via Toast.",
      on_close = fn() set_gate_open(False),
      body = fn() [
        ui_alert("Production Change", "Launching " ++ service_name ++ " (" ++ strategy ++ ", " ++ replicas.show ++ " replicas) in " ++ region ++ ".", tone = "warning"),
        ui_descriptions([
          Desc_item("Readiness", readiness.show ++ "%"),
          Desc_item("Auto-Rollback", if auto_rollback then "Enabled" else "Off"),
        ], columns = 2),
      ],
      footer = [
        ui_button("Cancel", click = on_click("gate-cancel") { if gate_open then set_gate_open(False) else () }),
        ui_button("Confirm & Launch", variant = "primary", click = on_click("gate-confirm") {
          if gate_open then {
            emit_directory(Record_deployment(service_name, strategy, replicas, region))
            set_gate_open(False)
            set_step(3)
          } else ()
        }),
      ])

    div([
      ui_breadcrumb(["Templates", "Release Engineering", "Deployment Wizard"]),
      div([
        div([
          h1("Release Deployment Wizard", class = "doc-title"),
          ui_tag("Steps + Context + Portal Gate", tone = "green"),
        ], class = "doc-title-row"),
        p("Multi-step stateful workflow combining validated inputs, radio/number/switch controls, local Theme/Density override, Portal approval modal, and global activity log sync.", class = "doc-subtitle"),
      ], class = "doc-header"),
      ui_card("", subtitle = "", children = [
        ui_steps(step, [
          Step_item("Basic Config", "Service & region"),
          Step_item("Strategy", "Replicas & safety"),
          Step_item("Review & Gate", "Context preview"),
          Step_item("Launched", "Timeline & result"),
        ]),
      ], class = "wizard-steps-card"),
      step_body,
      gate_modal,
    ], key = feature_key(), class = "doc-stack")
  }
