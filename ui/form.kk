module ui/form

import explore/react

// Owner-free Ant Design-inspired data entry widgets. Every interactive control
// isolates its own listeners inside `component(...)` so sibling instances
// never collide in `listener_registry`.

pub struct select_option(value : string, label : string)

pub fun ui_switch<e::E>(
  switch_id : string,
  checked : bool,
  label : string,
  on_toggle : () -> react_event<e> ()
) : react<e> vnode
  component("ui-switch", switch_id) {
    val track_cls = if checked then "ui-switch-track ui-switch-on" else "ui-switch-track"
    div([
      button(
        "",
        key = "sw-btn-" ++ switch_id,
        class = track_cls,
        extra_attrs = [text_attr("role", "switch"), text_attr("aria-checked", if checked then "true" else "false")],
        click = on_click("toggle") { on_toggle() }),
      if label == "" then empty() else span(label, class = "ui-switch-label"),
    ], key = "ui-switch-" ++ switch_id, class = "ui-switch")
  }

pub fun ui_checkbox<e::E>(
  check_id : string,
  checked : bool,
  label : string,
  on_toggle : () -> react_event<e> ()
) : react<e> vnode
  component("ui-checkbox", check_id) {
    val box_cls = if checked then "ui-checkbox-box ui-checkbox-checked" else "ui-checkbox-box"
    button(
      if checked then "✓" else "",
      key = "cb-btn-" ++ check_id,
      class = box_cls,
      extra_attrs = [text_attr("role", "checkbox"), text_attr("aria-checked", if checked then "true" else "false")],
      click = on_click("toggle") { on_toggle() }).wrap_checkbox_label(check_id, label)
  }

fun wrap_checkbox_label(btn : vnode, check_id : string, label : string) : vnode
  div([
    btn,
    span(label, class = "ui-checkbox-label"),
  ], key = "ui-checkbox-" ++ check_id, class = "ui-checkbox")

pub fun ui_segmented<e::E>(
  seg_id : string,
  options : list<select_option>,
  value : string,
  on_change : (string) -> react_event<e> ()
) : react<e> vnode
  component("ui-segmented", seg_id) {
    div(
      map(options, fn(opt) {
        val opt_val = select_option/value(opt)
        val active = opt_val == value
        button(
          select_option/label(opt),
          key = "seg-" ++ opt_val,
          class = if active then "ui-seg-item ui-seg-active" else "ui-seg-item",
          click = on_click("seg-" ++ opt_val) { on_change(opt_val) })
      }),
      key = "ui-segmented-" ++ seg_id,
      class = "ui-segmented")
  }

pub fun ui_radio_group<e::E>(
  radio_id : string,
  options : list<select_option>,
  value : string,
  on_change : (string) -> react_event<e> ()
) : react<e> vnode
  component("ui-radio", radio_id) {
    div(
      map(options, fn(opt) {
        val opt_val = select_option/value(opt)
        val active = opt_val == value
        button(
          (if active then "◉  " else "○  ") ++ select_option/label(opt),
          key = "radio-" ++ opt_val,
          class = if active then "ui-radio-item ui-radio-active" else "ui-radio-item",
          click = on_click("radio-" ++ opt_val) { on_change(opt_val) })
      }),
      key = "ui-radio-" ++ radio_id,
      class = "ui-radio-group")
  }

pub fun ui_input_field<e::E>(
  field_id : string,
  label : string,
  value : string,
  placeholder : string = "",
  error : string = "",
  hint : string = "",
  on_change : (string) -> react_event<e> (),
  on_submit : () -> react_event<e> () = fn() ()
) : react<e> vnode
  component("ui-field", field_id) {
    val input_cls = if error != "" then "input ui-input-error" else "input"
    div([
      if label == "" then empty() else span(label, class = "ui-field-label"),
      input_text(
        value,
        key = "field-input-" ++ field_id,
        class = input_cls,
        placeholder = placeholder,
        input = on_input("change") fn(next_val) on_change(next_val),
        enter = on_enter("submit") { on_submit() }),
      if error != "" then span(error, class = "ui-field-error")
      else if hint != "" then span(hint, class = "ui-field-hint")
      else empty(),
    ], key = "ui-field-" ++ field_id, class = "ui-field")
  }

pub fun ui_textarea_field<e::E>(
  field_id : string,
  label : string,
  value : string,
  placeholder : string = "",
  rows : int = 3,
  error : string = "",
  on_change : (string) -> react_event<e> ()
) : react<e> vnode
  component("ui-textarea", field_id) {
    val cls = if error != "" then "input ui-textarea ui-input-error" else "input ui-textarea"
    div([
      if label == "" then empty() else span(label, class = "ui-field-label"),
      textarea(
        value,
        key = "ta-input-" ++ field_id,
        class = cls,
        rows = rows,
        placeholder = placeholder,
        input = on_input("change") fn(next_val) on_change(next_val)),
      if error != "" then span(error, class = "ui-field-error") else empty(),
    ], key = "ui-textarea-" ++ field_id, class = "ui-field")
  }

pub fun ui_input_number<e::E>(
  num_id : string,
  label : string,
  value : int,
  min_val : int = 0,
  max_val : int = 100,
  step : int = 1,
  on_change : (int) -> react_event<e> ()
) : react<e> vnode
  component("ui-number", num_id) {
    val dec_target = if value - step < min_val then min_val else value - step
    val inc_target = if value + step > max_val then max_val else value + step
    div([
      if label == "" then empty() else span(label, class = "ui-field-label"),
      div([
        button("-", key = "num-dec-" ++ num_id, class = "ui-btn ui-btn-default ui-btn-sm", click = on_click("dec") { on_change(dec_target) }),
        strong(value.show, class = "ui-number-value"),
        button("+", key = "num-inc-" ++ num_id, class = "ui-btn ui-btn-default ui-btn-sm", click = on_click("inc") { on_change(inc_target) }),
      ], class = "ui-number-controls"),
    ], key = "ui-number-" ++ num_id, class = "ui-field")
  }

pub fun ui_select<e::E>(
  select_id : string,
  options : list<select_option>,
  value : string,
  placeholder : string = "Select...",
  on_change : (string) -> react_event<e> ()
) : react<e> vnode
  component("ui-select", select_id) {
    val (is_open, set_open) = use_local("open", False)
    val presence = use_presence(is_open, duration_ms = 160)
    val current_label = match find(options, fn(opt) select_option/value(opt) == value)
      Just(found) -> select_option/label(found)
      Nothing -> placeholder
    val menu : vnode = if not(presence.mounted) then empty() else
      div(
        map(options, fn(opt) {
          val opt_val = select_option/value(opt)
          val selected = opt_val == value
          button(
            select_option/label(opt),
            key = "sel-opt-" ++ opt_val,
            class = if selected then "ui-select-option ui-select-option-active" else "ui-select-option",
            click = on_click("pick-" ++ opt_val) {
              set_open(False)
              on_change(opt_val)
            })
        }),
        key = "sel-menu-" ++ select_id,
        class = "ui-select-menu " ++ presence_class(presence.phase))
    div([
      button(
        current_label ++ (if is_open then "  ▴" else "  ▾"),
        key = "sel-trigger-" ++ select_id,
        class = if is_open then "ui-select-trigger ui-select-trigger-open" else "ui-select-trigger",
        click = on_click("toggle") { set_open(not(is_open)) }),
      menu,
    ], key = "ui-select-" ++ select_id, class = "ui-select")
  }
