module library/route

pub type route_action
  Navigate(route_name : string)

pub fun normalize_route(route_name : string) : string
  if route_name == "components" || route_name == "components-general" then "components-general"
  else if route_name == "components-forms" then "components-forms"
  else if route_name == "components-display" then "components-display"
  else if route_name == "components-state" then "components-state"
  else if route_name == "components-overlays" || route_name == "effects-dialogs" then "components-overlays"
  else if route_name == "effects" || route_name == "effects-suspense" || route_name == "lab-bridge" then "effects-suspense"
  else if route_name == "effects-error" then "effects-error"
  else if route_name == "effects-context" || route_name == "effects-core" then "effects-context"
  else if route_name == "effects-lifecycle" || route_name == "effects-workflow" || route_name == "effects-state" || route_name == "effects-timer" then "effects-lifecycle"
  else if route_name == "template-crud" then "template-crud"
  else if route_name == "template-wizard" then "template-wizard"
  else if route_name == "templates" || route_name == "todo" then "todo"
  else if route_name == "lab" || route_name == "lab-board" then "lab-board"
  else if route_name == "lab-search" then "lab-search"
  else if route_name == "checks" then "checks"
  else "overview"

pub fun route_section(route_name : string) : string
  val r = normalize_route(route_name)
  if r == "components-general" || r == "components-forms" || r == "components-display" || r == "components-state" || r == "components-overlays" then "components"
  else if r == "effects-suspense" || r == "effects-error" || r == "effects-context" || r == "effects-lifecycle" then "effects"
  else if r == "template-crud" || r == "template-wizard" || r == "todo" || r == "lab-board" || r == "lab-search" then "templates"
  else if r == "checks" then "checks"
  else "overview"

pub fun route_is_lab(route_name : string) : bool
  val r = normalize_route(route_name)
  r == "lab-board" || r == "lab-search"

pub fun route_is_effects(route_name : string) : bool
  route_section(route_name) == "effects"

pub fun route_is_components(route_name : string) : bool
  route_section(route_name) == "components"

pub fun route_is_templates(route_name : string) : bool
  route_section(route_name) == "templates"

pub fun route_action_payload(action : route_action) : string
  match action
    Navigate(route_name) -> "route-" ++ route_name

pub fun route_action_target(action : route_action) : string
  match action
    Navigate(route_name) -> route_name

pub fun decode_route_action(payload : string) : maybe<route_action>
  if payload == route_action_payload(Navigate("overview")) then Just(Navigate("overview"))
  else if payload == route_action_payload(Navigate("components")) then Just(Navigate("components"))
  else if payload == route_action_payload(Navigate("components-general")) then Just(Navigate("components-general"))
  else if payload == route_action_payload(Navigate("components-forms")) then Just(Navigate("components-forms"))
  else if payload == route_action_payload(Navigate("components-display")) then Just(Navigate("components-display"))
  else if payload == route_action_payload(Navigate("components-state")) then Just(Navigate("components-state"))
  else if payload == route_action_payload(Navigate("components-overlays")) then Just(Navigate("components-overlays"))
  else if payload == route_action_payload(Navigate("effects")) then Just(Navigate("effects"))
  else if payload == route_action_payload(Navigate("effects-suspense")) then Just(Navigate("effects-suspense"))
  else if payload == route_action_payload(Navigate("effects-error")) then Just(Navigate("effects-error"))
  else if payload == route_action_payload(Navigate("effects-context")) then Just(Navigate("effects-context"))
  else if payload == route_action_payload(Navigate("effects-lifecycle")) then Just(Navigate("effects-lifecycle"))
  else if payload == route_action_payload(Navigate("effects-core")) then Just(Navigate("effects-core"))
  else if payload == route_action_payload(Navigate("effects-dialogs")) then Just(Navigate("effects-dialogs"))
  else if payload == route_action_payload(Navigate("effects-workflow")) then Just(Navigate("effects-workflow"))
  else if payload == route_action_payload(Navigate("effects-state")) then Just(Navigate("effects-state"))
  else if payload == route_action_payload(Navigate("effects-timer")) then Just(Navigate("effects-timer"))
  else if payload == route_action_payload(Navigate("templates")) then Just(Navigate("templates"))
  else if payload == route_action_payload(Navigate("template-crud")) then Just(Navigate("template-crud"))
  else if payload == route_action_payload(Navigate("template-wizard")) then Just(Navigate("template-wizard"))
  else if payload == route_action_payload(Navigate("todo")) then Just(Navigate("todo"))
  else if payload == route_action_payload(Navigate("lab")) then Just(Navigate("lab"))
  else if payload == route_action_payload(Navigate("lab-board")) then Just(Navigate("lab-board"))
  else if payload == route_action_payload(Navigate("lab-search")) then Just(Navigate("lab-search"))
  else if payload == route_action_payload(Navigate("lab-bridge")) then Just(Navigate("lab-bridge"))
  else if payload == route_action_payload(Navigate("checks")) then Just(Navigate("checks"))
  else Nothing
