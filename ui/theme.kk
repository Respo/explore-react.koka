module ui/theme

import explore/react

// Theme and density modeled directly with Koka's dynamic `effect val`.
// Components read `current_theme` / `current_density` without prop-drilling,
// and any subtree can override them locally via `with_theme` / `with_density`.

pub type theme_mode
  Theme_light
  Theme_slate

pub type ui_density
  Density_comfortable
  Density_compact

pub effect val current_theme : theme_mode
pub effect val current_density : ui_density

pub fun theme_name(mode : theme_mode) : string
  match mode
    Theme_light -> "light"
    Theme_slate -> "slate"

pub fun density_name(d : ui_density) : string
  match d
    Density_comfortable -> "comfortable"
    Density_compact -> "compact"

pub fun parse_theme_mode(name : string) : theme_mode
  if name == "slate" then Theme_slate else Theme_light

pub fun parse_density_mode(name : string) : ui_density
  if name == "compact" then Density_compact else Density_comfortable

pub fun with_theme<a,e::E>(mode : theme_mode, action : () -> <current_theme|e> a) : e a
  with val current_theme = mode
  action()

pub fun with_density<a,e::E>(d : ui_density, action : () -> <current_density|e> a) : e a
  with val current_density = d
  action()

pub fun theme_class(mode : theme_mode) : string
  "theme-" ++ theme_name(mode)

pub fun density_class(d : ui_density) : string
  "density-" ++ density_name(d)

pub fun surface_classes(base : string) : <current_theme,current_density> string
  base ++ " " ++ theme_class(current_theme) ++ " " ++ density_class(current_density)
