module examples/first_component/component

import explore/react

pub type disclosure_action
  Toggle_disclosure

pub val disclosure_action_codec : action_codec<disclosure_action> = Action_codec(
  schema = "example/disclosure-action",
  version = 1,
  decode = fn(version, payload) {
    if version == 1 && payload == "toggle" then Just(Toggle_disclosure) else Nothing
  },
  encode = fn(_action) "toggle")

pub val disclosure_store : store_spec<bool,disclosure_action> = snapshot_store(
  name = "open",
  state_codec = bool/state_codec,
  action_codec = disclosure_action_codec,
  reduce = fn(open, _action) not(open))

// Completely owner-free: this exact component runs standalone in Node AND
// embeds directly inside the full browser showcase app with zero adapters.
pub fun disclosure_panel<e::E>(key : string = "panel") : react<e> vnode
  feature_root("first-component", key) {
    val (open, dispatch) = use_store(disclosure_store, initial = False)
    section([
      h2("A first Respo component", class = "ui-card-title"),
      p(if open then "State: open" else "State: closed", class = "demo-box-desc"),
      button(
        if open then "Hide answer" else "Show answer",
        class = "ui-btn ui-btn-primary",
        click = on_click("toggle-disclosure") { dispatch(Toggle_disclosure) }),
      if open then p("This answer is rendered from typed component state.", class = "ui-note-callout") else empty(),
    ], key = feature_key(), class = "first-component")
  }
