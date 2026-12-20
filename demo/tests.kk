module demo/tests

import demo/tests/support
import demo/tests/basics
import demo/tests/boundarycases
import demo/tests/dialogcases
import demo/tests/searchcases
import demo/tests/statecases
import demo/tests/todocases
import demo/tests/labcases
import demo/tests/uicases
import demo/tests/workflowcases

pub fun demo_test_results() : <div> list<test_result>
  [
    component_render_test(),
    confirm_decline_test(),
    confirm_accept_test(),
    ambient_filter_test(),
    registered_input_handler_test(),
    registered_click_handler_test(),
    timer_simulation_test(),
    route_subroute_normalization_test(),
    route_bar_click_is_local_test(),
    app_feature_registry_test(),
    feature_component_key_test(),
    state_tree_test(),
    component_key_canonicalization_test(),
    ambient_feature_identity_test(),
    ordinary_component_lifecycle_test(),
    persistent_feature_lifecycle_test(),
    generic_state_codec_test(),
    replay_empty_payload_test(),
    runtime_snapshot_format_test(),
    effect_dependency_lifecycle_test(),
    effect_unmount_lifecycle_test(),
    effect_reset_and_persistence_test(),
    action_store_transition_test(),
    malformed_store_payload_test(),
    auto_hook_scope_test(),
    listener_registry_guard_test(),
    typed_action_listener_test(),
    todo_editor_store_protocol_test(),
    todo_editor_replay_session_test(),
    unified_action_observation_test(),
    vnode_click_payload_matches_route_test(),
    harness_cancel_edit_test(),
    harness_draft_input_test(),
    harness_multi_step_test(),
    app_runtime_preserves_child_store_test(),
    lab_local_routing_test(),
    lab_feature_key_action_isolation_test(),
    component_action_props_test(),
    add_task_focus_test(),
    start_edit_focus_test(),
    todo_edit_local_state_test(),
    todo_child_lifecycle_cleanup_test(),
    todo_edit_diff_test(),
    workflow_sync_test(),
    workflow_reply_test(),
    bridge_pending_test(),
    bridge_resolve_test(),
    bridge_refresh_keeps_visible_test(),
    bridge_stale_shell_ignored_test(),
    bridge_stale_detail_ignored_test(),
    bridge_interleaved_old_detail_ignored_test(),
    dialog_alert_open_test(),
    dialog_prompt_validation_test(),
    dialog_prompt_submit_test(),
    dialog_prompt_focus_effect_test(),
    dialog_overlay_uses_runtime_tree_test(),
    dialog_overlay_cleanup_test(),
    dialog_drawer_action_test(),
    search_auto_timer_armed_test(),
    search_auto_timer_starts_pending_test(),
    search_stale_auto_ignored_test(),
    search_pending_test(),
    search_resolve_before_timeout_test(),
    search_result_keeps_newer_input_test(),
    search_clear_input_resets_catalog_test(),
    search_cleared_query_ignores_late_result_test(),
    search_timeout_then_recover_test(),
    search_refresh_keeps_visible_test(),
    search_stale_timeout_ignored_test(),
    search_stale_result_ignored_test(),
    search_refresh_timeout_stale_visible_test(),
    search_refresh_timeout_then_recover_test(),
    search_auto_cancelled_by_submit_test(),
    search_pick_starts_pending_test(),
    use_local_snapshot_test(),
    cross_app_composability_test(),
    suspense_nested_isolation_test(),
    transition_suspense_stale_test(),
    ctl_abort_unwinds_hook_scope_test(),
    error_boundary_isolation_test(),
    context_override_test(),
    portal_lifts_to_root_test(),
    nested_portal_order_test(),
    isolate_portals_discards_on_ctl_abort_test(),
    ui_form_widgets_test(),
    crud_template_flow_test(),
    wizard_template_flow_test(),
    nested_modal_drawer_dom_order_test(),
    portal_keyed_sync_no_root_replace_test(),
    dialog_overlay_presence_preserves_content_test(),
    dialog_coroutine_two_step_resume_test(),
    dialog_coroutine_scripted_and_cancel_test(),
    async_coroutine_two_stage_and_mock_test(),
    async_coroutine_switch_latest_unwinds_finally_test(),
    coro_dialog_overlay_renders_portal_test(),
    textarea_value_patch_no_replace_test(),
    table_direct_tr_falls_back_to_replace_test(),
    inner_suspense_preserves_unvisited_child_state_test(),
    overlay_aria_and_exit_inert_test(),
    coro_prompt_initial_draft_and_exit_retention_test(),
    unmounted_presence_exit_completes_phase_test(),
    form_field_validation_aria_test(),
    cooperative_render_budget_test(),
    transaction_commit_and_rollback_test(),
    fragment_flattens_nested_children_test(),
    set_text_and_listener_attr_diff_test(),
    read_tracker_auto_memo_test(),
    resource_cache_suspense_async_loop_test(),
    use_ref_persists_in_memory_and_omits_snapshot_test(),
    keymap_host_collects_lifo_shortcuts_test(),
    with_form_aggregates_field_validation_test(),
    multi_shot_variant_matrix_test(),
  ]

pub fun dom_fx_test_result() : io test_result
  boundarycases/dom_fx_pure_interception_test()

pub fun presence_exit_test_result() : io test_result
  uicases/presence_exit_and_set_attr_patch_test()

pub fun presence_cancel_test_result() : io test_result
  uicases/presence_reopen_cancels_exit_timer_test()

pub fun effect_runtime_test_result() : io test_result
  statecases/effect_runtime_execution_test()
