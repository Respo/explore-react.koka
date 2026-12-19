module demo/runtimeframe

import demo/model
import explore/react/action
import explore/react/state

pub struct runtime_frame(owner : model, runtime_tree : list<state_entry>)

pub fun current_runtime_frame(owner : model, runtime_tree : list<state_entry>) : runtime_frame
  Runtime_frame(owner, runtime_tree)

pub fun run_app_store<a,e::E>(initial : model, action : () -> <app_store|e> a) : e (a, model)
  var current := initial
  with return(result) (result, current)
  with handler
    fun read_model() current
    fun write_model(next) current := next
  action()

pub fun run_runtime_action_observed<e::E>(
  frame : runtime_frame,
  action : () -> <action_observation,app_store,local_state_read,local_state_write,div|e> ()
) : <div|e> (runtime_frame, list<action_envelope>)
  val (((_unit, next_owner), next_tree), actions) =
    capture_actions(fn() {
      run_local_action(runtime_frame/runtime_tree(frame), fn() {
        run_app_store(runtime_frame/owner(frame), action)
      })
    })
  (Runtime_frame(next_owner, next_tree), actions)

pub fun run_runtime_action<e::E>(
  frame : runtime_frame,
  action : () -> <action_observation,app_store,local_state_read,local_state_write,div|e> ()
) : <div|e> runtime_frame
  discard_actions(fn() {
    val ((_unit, next_owner), next_tree) =
      run_local_action(runtime_frame/runtime_tree(frame), fn() {
        run_app_store(runtime_frame/owner(frame), action)
      })
    Runtime_frame(next_owner, next_tree)
  })

pub fun run_runtime_render<a,e::E>(
  frame : runtime_frame,
  render : (model) -> <component_runtime,div> (a, list<scheduled_effect>, event_registry<e>)
) : <div> (runtime_frame, a, list<scheduled_effect>, event_registry<e>)
  val (rendered, next_tree) = with_component_runtime(runtime_frame/runtime_tree(frame), fn() render(runtime_frame/owner(frame)))
  val (result, effects, registry) = rendered
  val lifecycle_effects = reconcile_effect_transitions(runtime_frame/runtime_tree(frame), next_tree, effects)
  (Runtime_frame(runtime_frame/owner(frame), next_tree), result, lifecycle_effects, registry)
