module demo/testspanel

import demo/tests/support
import ui/components
import explore/react

fun test_row(item : test_result) : vnode
  val name = test_result/name(item)
  val detail = test_result/detail(item)
  val ok = test_result/passed(item)
  tr([
    td([ui_tag(if ok then "PASS" else "FAIL", tone = if ok then "green" else "red")]),
    td_text(name, class = "mono"),
    td_text(detail, class = "table-detail"),
  ], key = name)

pub fun tests_panel(results : list<test_result>, recent_actions : list<string> = Nil) : <div> vnode
  val passed = length(filter(results, fn(item) test_result/passed(item)))
  val total = length(results)
  val failed = total - passed
  val actions_body = if is-empty(recent_actions) then
      ui_empty_state("No actions captured yet", "Interact with any button, tab, or form to watch typed action envelopes appear here.")
    else
      ul(map-indexed(recent_actions, fn(index, line) li_text(line, key = "obs-" ++ index.show, class = "activity-item mono")), class = "activity-list")
  div([
    div([
      h1("Diagnostics & Runtime Checks", class = "doc-title"),
      p("Pure in-process Koka test suite paired with the live observed action stream.", class = "doc-subtitle"),
    ], class = "doc-header"),
    div([
      ui_stat("Total Checks", total.show),
      ui_stat("Passed", passed.show, tone = "success"),
      ui_stat("Failed", failed.show, tone = if failed > 0 then "danger" else "default"),
      ui_stat("Observed Actions", length(recent_actions).show, tone = "primary", hint = "latest 24 intents"),
    ], class = "stats-row"),
    ui_card(
      "Live Observed Action Stream",
      subtitle = "Every typed domain & store action emits an action_envelope automatically.",
      key = "action-stream-card",
      children = [actions_body]),
    ui_card(
      "In-Process Test Results",
      subtitle = passed.show ++ " / " ++ total.show ++ " passed without a browser DOM.",
      key = "tests-table-card",
      children = [
        div([
          table_el([
            thead([
              tr([
                th("Status"),
                th("Test Case"),
                th("Details"),
              ]),
            ]),
            tbody(map(results, test_row)),
          ], class = "ui-table"),
        ], class = "table-scroll"),
      ]),
  ], key = "tests", class = "doc-stack")
