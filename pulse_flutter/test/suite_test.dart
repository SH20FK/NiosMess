import 'notifications/push_body_localization_test.dart'
    as push_body_localization;
import 'unit/direct_chat_selection_test.dart' as unit_direct_chat_selection;
import 'widgets/settings_redesign_system_profile_dialogs_test.dart'
    as settings_redesign_system_profile_dialogs_test;
import 'widgets/profile_polish_test.dart' as profile_polish;
import 'widgets/settings_redesign_test.dart' as settings_redesign_test;
import 'widgets/settings_redesign_personalization_test.dart'
    as settings_redesign_personalization_test;
import 'widgets/settings_redesign_profile_editor_test.dart'
    as settings_redesign_profile_editor_test;
import 'widgets/settings_redesign_security_test.dart'
    as settings_redesign_security_test;
import 'widgets/settings_redesign_system_test.dart'
    as settings_redesign_system_test;
import 'widgets/settings_redesign_system_dialogs_test.dart'
    as settings_redesign_system_dialogs_test;
import 'widgets/notification_settings_kinds_test.dart'
    as notification_settings_kinds;
import 'widgets/chat_productivity_test.dart' as chat_productivity;
import 'providers/feed_poll_vote_test.dart' as feed_poll_vote;
import 'services/encrypted_draft_sync_test.dart' as encrypted_draft_sync;
import 'unit/encrypted_draft_codec_test.dart' as encrypted_draft_codec;
import 'services/live_location_service_test.dart' as live_location;
import 'widgets/chat_extras_test.dart' as chat_extras;
import 'widgets/file_request_menu_test.dart' as file_request;
import 'widgets/m3_file_save_desktop_test.dart' as m3_file_save_desktop;
import 'widgets/sanitized_meta_chip_test.dart' as sanitized_meta_chip;
import 'providers/direct_bridge_provider_test.dart' as direct_bridge_provider;
import 'widgets/direct_bridge_badge_test.dart' as direct_bridge_badge;
import 'widgets/chat_search_facets_bar_test.dart' as chat_search_facets_bar;
import 'widgets/media_local_path_security_test.dart'
    as media_local_path_security;
import 'widgets/custom_emoji_forms_test.dart' as audit_emoji_forms;
import 'features/security/app_lock_lifecycle_test.dart' as audit_app_lock;
import 'providers/auth_lifecycle_race_test.dart' as audit_auth;
import 'core/account_draft_storage_test.dart' as audit_drafts;
import 'core/niosgram_local_store_test.dart' as niosgram_local_store;
import 'widgets/niosgram_draft_restore_test.dart' as niosgram_draft_restore;
import 'widgets/niosgram_layout_test.dart' as niosgram_layout;
import 'widgets/niosgram_share_test.dart' as niosgram_share;
import 'providers/chat_account_boundary_test.dart' as audit_accounts;
import 'providers/inbox_refresh_merge_test.dart' as audit_inbox_merge;
import 'providers/send_account_fence_test.dart' as audit_send_fence;
import 'providers/custom_emoji_lifecycle_test.dart' as audit_emoji_lifecycle;
import 'providers/niosgram_race_test.dart' as audit_feed_races;
import 'widgets/create_post_media_submission_test.dart' as audit_post_media;
import 'widgets/shared_feed_post_actions_test.dart' as audit_shared_post;
import 'widgets/post_comments_draft_test.dart' as audit_comments_draft;
import 'core/diagnostics/app_logger_privacy_test.dart' as audit_logs;
import 'unit/authenticated_media_origin_test.dart' as audit_media_origin;
import 'widgets/expression_picker_test.dart' as expression_picker;
import 'unit/expression_editing_test.dart' as expression_editing;
import 'widgets/settings_refresh_test.dart' as settings_refresh;
import 'widgets/feed_features_test.dart' as feed_features;
import 'unit/settings_registry_test.dart' as settings_registry_navigation;
import 'unit/settings_integrity_test.dart' as settings_integrity;
import 'unit/settings_persistence_test.dart' as settings_persistence;
import 'unit/settings_health_test.dart' as settings_health;
import 'unit/account_deletion_test.dart' as account_deletion;
import 'widgets/account_deletion_screen_test.dart' as account_deletion_screen;
import 'unit/password_reset_service_test.dart' as password_reset_service;
import 'widgets/settings_password_screen_test.dart' as password_reset_screen;
import 'providers/notification_preferences_test.dart'
    as notification_preferences;
import 'widgets/settings_group_radius_test.dart' as settings_group_radius;
import 'widgets/settings_performance_phase4_test.dart'
    as settings_performance_phase4;
import 'unit/comment_thread_test.dart' as comment_threads;
import 'widgets/comment_item_test.dart' as comment_items;
import 'providers/post_comments_provider_test.dart' as comment_provider;
import 'notifications/notification_reliability_test.dart'
    as notification_reliability;
import 'notifications/open_chat_notification_cancel_test.dart'
    as open_chat_notification_cancel;
import 'widgets/call_media_hub_test.dart' as call_media_hub;
import 'widgets/web_settings_paste_test.dart' as web_settings_paste;
import 'services/call_sender_quality_test.dart' as call_sender_quality;
import 'widgets/bot_keyboard_feedback_test.dart' as bot_keyboard_feedback;
import 'widgets/web_workspace_test.dart' as web_workspace;
import 'core/network/web_socket_reliability_test.dart' as transport_reliability;
import 'core/network/nios_core_net_test.dart' as nios_core_net;
import 'widgets/message_surface_test.dart' as message_surfaces;
import 'providers/inbox_reliability_test.dart' as inbox_reliability;
import 'unit/message_preview_text_test.dart' as message_previews;
import 'unit/nios_core_parity_test.dart' as nios_core_parity;
import 'unit/nios_core_storage_test.dart' as nios_core_storage;
import 'services/mesh_preferences_test.dart' as mesh_preferences;
import 'widgets/neutral_inbox_test.dart' as neutral_inbox;
import 'unit/interactive_message_test.dart' as interactive_messages;
import 'providers/interactive_provider_test.dart' as interactive_provider;
import 'widgets/interactive_messages_test.dart' as interactive_widgets;
import 'services/mesh_automatic_access_test.dart' as mesh_access;
import 'services/mesh_permission_race_test.dart' as mesh_permission_race;
import 'services/ordinary_automatic_keys_test.dart' as ordinary_automatic_keys;
import 'widgets/ordinary_key_actions_test.dart' as ordinary_key_actions;
import 'services/bluetooth_mesh_test.dart' as bluetooth_mesh;
import 'services/bluetooth_mesh_delivery_test.dart' as bluetooth_delivery;
import 'services/automatic_enrollment_test.dart' as automatic_enrollment;
import 'widgets/ordinary_e2ee_settings_test.dart' as ordinary_e2ee_settings;
import 'services/ordinary_e2ee_test.dart' as ordinary_e2ee;
import 'widgets/message_bold_text_test.dart' as message_bold_text;
import 'unit/report_evidence_submission_test.dart'
    as report_evidence_submission;
import 'settings_plus_navigation_test.dart' as settings_plus_navigation;
import 'unit/incoming_app_route_test.dart' as incoming_app_route;
import 'plus_activation_screen_test.dart' as plus_activation_screen;
import 'plus_purchase_options_test.dart' as plus_purchase_options;
import 'unit/app_url_launcher_test.dart' as app_url_launcher;
import 'unit/plus_activation_link_test.dart' as plus_activation_link;
// Unified test suite aggregator for rapid single-pass compilation in CI.
import 'package:flutter_test/flutter_test.dart';

import 'unit/performance_lifecycle_regression_test.dart' as perf_lifecycle;
import 'unit/perf_optimizations_test.dart' as perf_optimizations;
import 'unit/nios_engine_v2_test.dart' as nios_engine_v2;
import 'unit/permission_service_test.dart' as contextual_permissions;
import 'unit/background_service_serialization_test.dart'
    as background_service_serialization;
import 'unit/update_asset_integrity_test.dart' as update_asset_integrity;
import 'unit/ota_update_artifact_state_test.dart' as ota_update_artifact_state;
import 'unit/e2ee_streaming_file_cipher_test.dart'
    as e2ee_streaming_file_cipher;
import 'unit/history_retention_test.dart' as history_retention;
import 'unit/encrypted_history_archive_test.dart' as encrypted_history_archive;
import 'unit/hive_bootstrap_account_cache_test.dart' as hive_account_cache;
import 'widgets/message_layout_store_test.dart' as message_layout_store;
import 'widgets/message_layout_delta_test.dart' as message_layout_delta;
import 'widgets/group_sender_name_header_test.dart' as group_sender_name_header;
import 'widgets/group_sender_name_wiring_test.dart' as group_sender_name_wiring;
import 'widgets/group_message_avatar_test.dart' as group_message_avatar;
import 'core/animated_media_budget_test.dart' as animated_media_budget;
import 'core/e2ee_file_pipeline_test.dart' as e2ee_file_pipeline;
import 'core/media_file_cache_pipeline_test.dart' as media_file_cache_pipeline;
import 'core/background_stream_crypto_test.dart' as background_stream_crypto;
import 'services/nios_protocol_accounts_test.dart' as protocol_accounts;
import 'services/nios_protocol_enrollment_test.dart' as protocol_enrollment;
import 'services/secret_stream_service_test.dart' as secret_stream_service;
import 'services/secret_stream_chat_delivery_test.dart'
    as secret_stream_delivery;
import 'services/secret_storage_performance_test.dart'
    as secret_storage_performance;
import 'services/secret_attachment_file_store_test.dart'
    as secret_attachment_file_store;
import 'providers/secret_attachment_file_delivery_test.dart'
    as secret_attachment_file_delivery;
import 'services/secret_engine_optimization_test.dart'
    as secret_engine_optimization;
import 'providers/secret_coordinator_lifecycle_test.dart'
    as secret_coordinator_lifecycle;
import 'unit/frame_timing_monitor_percentiles_test.dart' as frame_percentiles;
import 'perf/ui_smoothness_regression_guard_test.dart' as perf_logic_guards;
import 'perf/chat_performance_benchmarks_test.dart'
    as chat_algorithm_regressions;
import 'bots_inline_query_test.dart' as bots_inline_query;
import 'calls_gateway_limits_test.dart' as calls_gateway_limits;
import 'chat_list_m1_test.dart' as chat_list_m1;
import 'double_ratchet_test.dart' as double_ratchet;
import 'e2ee_file_crypto_test.dart' as e2ee_file_crypto;
import 'e2ee_safety_words_test.dart' as e2ee_safety_words;
import 'services/secret_chat_delivery_test.dart' as secret_chat_delivery;
import 'services/call_signaling_connection_test.dart'
    as call_signaling_connection;
import 'services/call_negotiation_test.dart' as call_negotiation;
import 'providers/incoming_call_delivery_test.dart' as incoming_call_delivery;
import 'providers/call_session_tick_test.dart' as call_session_tick;
import 'services/secret_chat_e2ee_test.dart' as secret_chat_e2ee;
import 'widgets/secret_chat_ui_test.dart' as secret_chat_ui;
import 'widgets/m3_route_tab_switcher_test.dart' as route_tab_switcher;
import 'widgets/nav_power_saver_test.dart' as nav_power_saver;
import 'widgets/incremental_media_list_test.dart' as incremental_media_list;
import 'widgets/ws_cached_image_race_test.dart' as ws_cached_image_race;
import 'widgets/recording_motion_test.dart' as recording_motion;
import 'widgets/media_controls_redesign_test.dart' as media_controls_redesign;
import 'widgets/circle_recorder_design_test.dart' as circle_recorder_design;
import 'widgets/inbox_saved_search_test.dart' as inbox_saved_search;
import 'widgets/chat_input_bar_test.dart' as chat_input_motion;
import 'widgets/chat_detail_characterization_test.dart'
    as chat_detail_characterization;
import 'screens/chat_detail_smoke_test.dart' as screens_chat_detail_smoke;
import 'widgets/chat_message_sheets_test.dart' as chat_message_sheets;
import 'widgets/niosgram_video_test.dart' as niosgram_video;
import 'providers/ordinary_chat_realtime_test.dart' as ordinary_chat_realtime;
import 'widgets/appearance_palette_test.dart' as appearance_palette;
import 'widgets/app_modals_test.dart' as app_modals;
import 'widgets/app_startup_gate_test.dart' as app_startup_gate;
import 'widgets/app_toast_test.dart' as app_toast;
import 'unit/noto_emoji_test.dart' as noto_emoji;
import 'widgets/noto_message_emoji_test.dart' as noto_message_emoji;
import 'widgets/message_bubble_double_tap_reaction_test.dart'
    as message_bubble_double_tap_reaction;
import 'widgets/noto_picker_test.dart' as noto_picker;
import 'widgets/noto_visual_test.dart' as noto_visual;
import 'formatter_and_detector_test.dart' as formatter_and_detector;
import 'global_search_deep_links_test.dart' as global_search_deep_links;
import 'group_moderation_test.dart' as group_moderation;
import 'legal_viewer_screen_test.dart' as legal_viewer_screen;
import 'milestone2_adversarial_stress_test.dart'
    as milestone2_adversarial_stress;
import 'niosgram_media_reactions_test.dart' as niosgram_media_reactions;
import 'onboarding_screens_test.dart' as onboarding_screens;
import 'privacy_blocklist_test.dart' as privacy_blocklist;
import 'profile_schedule_badges_test.dart' as profile_schedule_badges;
import 'reports_support_spamblock_test.dart' as reports_support_spamblock;
import 'stickers_test.dart' as stickers;
import 'core/m3_spring_constants_test.dart' as core_m3_spring_constants;
import 'e2e/niosgram_and_settings_e2e_test.dart' as e2e_niosgram_and_settings;
import 'integration/e2e_auth_flow_test.dart' as integration_e2e_auth_flow;
import 'integration/e2e_cold_start_and_logout_test.dart'
    as integration_e2e_cold_start;
import 'screens/login_screen_test.dart' as screens_login_screen;
import 'screens/chat_message_presenter_test.dart' as chat_message_presenter;
import 'screens/chat_message_action_controller_test.dart'
    as chat_message_action_controller;
import 'screens/chat_ai_rewrite_controller_test.dart'
    as chat_ai_rewrite_controller;
import 'screens/chat_draft_controller_test.dart' as chat_draft_controller;
import 'screens/chat_composer_controller_test.dart' as chat_composer_controller;
import 'screens/chat_media_controller_test.dart' as chat_media_controller;
import 'screens/chat_send_controller_test.dart' as chat_send_controller;
import 'screens/chat_attachment_controller_test.dart'
    as chat_attachment_controller;
import 'screens/chat_screen_lifecycle_test.dart' as chat_screen_lifecycle;
import 'screens/register_screen_test.dart' as screens_register_screen;
import 'unit/adaptive_performance_engine_test.dart'
    as unit_adaptive_performance_engine;
import 'unit/app_update_service_test.dart' as unit_app_update_service;
import 'unit/chat_creation_flow_test.dart' as unit_chat_creation_flow;
import 'unit/chat_media_cache_test.dart' as unit_chat_media_cache;
import 'unit/chat_message_sorting_test.dart' as unit_chat_message_sorting;
import 'unit/device_hardware_recognition_test.dart'
    as unit_device_hardware_recognition;
import 'unit/docx_parser_test.dart' as unit_docx_parser;
import 'unit/feed_and_stickers_cache_test.dart' as unit_feed_and_stickers_cache;
import 'unit/gallery_optimization_and_caching_test.dart'
    as unit_gallery_optimization_and_caching;
import 'unit/list_virtualization_memory_test.dart'
    as unit_list_virtualization_memory;
import 'unit/oauth_service_test.dart' as unit_oauth_service;
import 'unit/shared_media_classification_test.dart'
    as unit_shared_media_classification;
import 'unit/smooth_text_streamer_test.dart' as unit_smooth_text_streamer;
import 'unit/sound_service_test.dart' as unit_sound_service;
import 'unit/sticker_formatter_test.dart' as unit_sticker_formatter;
import 'unit/public_media_contract_test.dart' as unit_public_media_contract;
import 'widgets/video_avatar_test.dart' as widgets_video_avatar;
import 'unit/morphing_brand_mark_test.dart' as unit_morphing_brand_mark;
import 'unit/moments_test.dart' as unit_moments;
import 'unit/tri_sync_test.dart' as unit_tri_sync;
import 'unit/nios_link_and_blob_store_test.dart'
    as unit_nios_link_and_blob_store;
import 'm3e_design_audit_test.dart' as m3e_design_audit;
import 'widgets/chat_list_header_and_performance_test.dart'
    as widgets_chat_list_header;
import 'widgets/create_post_screen_test.dart' as widgets_create_post_screen;
import 'widgets/niosgram_feed_m3_test.dart' as widgets_niosgram_feed_m3;
import 'widgets/public_profile_and_grouped_gallery_test.dart'
    as widgets_public_profile_gallery;
import 'unit/changelog_format_test.dart' as changelog_format;
import 'unit/foreground_state_reporter_test.dart' as foreground_state_reporter;
import 'widgets/settings_about_screen_test.dart'
    as widgets_settings_about_screen;
import 'widgets/settings_visual_regressions_test.dart'
    as widgets_settings_visual_regressions;
import 'widgets/settings_desktop_restructure_test.dart'
    as widgets_settings_desktop_restructure;
import 'widgets/settings_master_detail_test.dart'
    as widgets_settings_master_detail;
import 'widgets/settings_screens_m3_test.dart' as widgets_settings_screens_m3;
import 'widgets/settings_scroll_smoothness_test.dart'
    as widgets_settings_scroll_smoothness;
import 'widgets/settings_system_device_test.dart'
    as widgets_settings_system_device;
import 'widgets/tab_shared_axis_switcher_test.dart'
    as widgets_tab_shared_axis_switcher;
import 'widgets/vector_illustrations_test.dart' as widgets_vector_illustrations;
import 'unit/m3_motion_kit_unit_test.dart' as unit_m3_motion_kit;
import 'unit/m3_motion_test.dart' as unit_m3_motion;
import 'unit/call_tokens_test.dart' as unit_call_tokens;
import 'unit/m3_spring_curves_test.dart' as unit_m3_spring_curves;
import 'widgets/m3_motion_kit_test.dart' as widgets_m3_motion_kit;
import 'widgets/m3_modal_route_test.dart' as widgets_m3_modal_route;
import 'widgets/m3_page_transitions_test.dart' as widgets_m3_page_transitions;
import 'widgets/chat_viewport_test.dart' as widgets_chat_viewport;
import 'widgets/bubble_reaction_chip_test.dart' as widgets_bubble_reaction_chip;
import 'widgets/expression_panel_frame_test.dart'
    as widgets_expression_panel_frame;
import 'widgets/app_refresh_indicator_test.dart'
    as widgets_app_refresh_indicator;
import 'widgets/app_navigation_test.dart' as widgets_app_navigation;
import 'widgets/app_side_sheet_test.dart' as widgets_app_side_sheet;
import 'widgets/swipe_action_row_test.dart' as widgets_swipe_action_row;
import 'widgets/reorder_slide_test.dart' as widgets_reorder_slide;
import 'widgets/m3_entrance_test.dart' as widgets_m3_entrance;
import 'widgets/media_hero_test.dart' as media_hero_motion;
import 'widgets/swipe_reply_motion_test.dart' as swipe_reply_motion;
import 'widgets/theme_reveal_motion_test.dart' as theme_reveal_motion;
import 'widgets/touch_motion_test.dart' as touch_motion;
import 'widgets/chat_tile_inbox_regressions_test.dart'
    as chat_tile_inbox_regressions;
import 'widgets/wave_a_visual_tokens_test.dart' as wave_a_visual_tokens;
import 'widgets/app_bottom_nav_badge_test.dart' as app_bottom_nav_badge;
import 'widgets/inbox_inline_search_test.dart' as inbox_inline_search;
import 'widgets/inbox_presence_rebuild_test.dart' as inbox_presence_rebuild;
import 'providers/inbox_cold_start_test.dart' as inbox_cold_start;
import 'providers/chat_filter_persistence_test.dart' as chat_filter_persistence;
import 'widgets/chat_filter_bar_folders_test.dart'
    as widgets_chat_filter_bar_folders;
import 'widgets/chat_actions_modal_test.dart' as widgets_chat_actions_modal;
import 'widgets/inbox_selection_test.dart' as widgets_inbox_selection;
import 'widgets/inbox_state_ui_test.dart' as widgets_inbox_state_ui;
import 'providers/inbox_state_test.dart' as providers_inbox_state;
import 'core/app_text_scaler_test.dart' as core_app_text_scaler;
import 'unit/public_profile_registration_date_test.dart'
    as unit_public_profile_registration_date;
import 'unit/fullscreen_image_cache_eviction_test.dart'
    as fullscreen_image_cache_eviction;
import 'unit/calls_localization_guard_test.dart' as calls_localization_guard;
import 'core/call_history_service_test.dart' as call_history_service;
import 'core/screen_security_service_test.dart' as core_screen_security;
import 'unit/avatar_shape_test.dart' as unit_avatar_shape;
import 'widgets/avatar_shape_test.dart' as widgets_avatar_shape;
import 'providers/chat_leave_cache_purge_test.dart' as chat_leave_cache_purge;

import 'features/chats/create_group_test.dart' as features_create_group;
import 'features/chats/people_picker_states_test.dart'
    as features_people_picker_states;
import 'features/chats/inbox_rows_test.dart' as features_inbox_rows;
import 'widgets/main_shell_inbox_pane_test.dart'
    as widgets_main_shell_inbox_pane;
import 'unit/nios_core_e2ee_test.dart' as nios_core_e2ee;
import 'unit/high_refresh_rate_test.dart' as high_refresh_rate;

void main() {
  group('Motion regressions', () {
    media_hero_motion.main();
    swipe_reply_motion.main();
    theme_reveal_motion.main();
    touch_motion.main();
  });
  feed_features.main();
  group('feed_poll_vote', feed_poll_vote.main);
  comment_threads.main();
  comment_items.main();
  comment_provider.main();
  call_media_hub.main();
  group('Bluetooth encrypted fallback', () {
    mesh_preferences.main();
    mesh_access.main();
    mesh_permission_race.main();
    ordinary_automatic_keys.main();
    ordinary_key_actions.main();
    bluetooth_mesh.main();
    bluetooth_delivery.main();
  });
  ordinary_e2ee_settings.main();
  ordinary_e2ee.main();
  automatic_enrollment.main();
  message_bold_text.main();
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Aggregated Test Suite', () {
    group('notification_reliability', notification_reliability.main);
    group('open_chat_notification_cancel', open_chat_notification_cancel.main);
    group('app_startup_gate', app_startup_gate.main);
    group('app_toast', app_toast.main);
    group('noto_emoji', noto_emoji.main);
    group('noto_message_emoji', noto_message_emoji.main);
    group(
      'message_bubble_double_tap_reaction',
      message_bubble_double_tap_reaction.main,
    );
    group('noto_picker', noto_picker.main);
    group('noto_visual', noto_visual.main);
    group('protocol_accounts', protocol_accounts.main);
    group('protocol_enrollment', protocol_enrollment.main);
    group('background_stream_crypto', background_stream_crypto.main);
    group('secret_stream_service', secret_stream_service.main);
    group('secret_stream_delivery', secret_stream_delivery.main);
    // Core & Models
    core_m3_spring_constants.main();

    // Unit Tests
    changelog_format.main();
    foreground_state_reporter.main();
    unit_adaptive_performance_engine.main();
    unit_app_update_service.main();
    unit_chat_creation_flow.main();
    group('unit_chat_media_cache', unit_chat_media_cache.main);
    unit_chat_message_sorting.main();
    unit_device_hardware_recognition.main();
    unit_docx_parser.main();
    group('unit_feed_and_stickers_cache', unit_feed_and_stickers_cache.main);
    unit_gallery_optimization_and_caching.main();
    unit_list_virtualization_memory.main();
    unit_oauth_service.main();
    unit_shared_media_classification.main();
    unit_smooth_text_streamer.main();
    unit_sound_service.main();
    unit_sticker_formatter.main();
    unit_public_media_contract.main();
    unit_public_profile_registration_date.main();
    widgets_video_avatar.main();
    unit_morphing_brand_mark.main();
    unit_moments.main();
    unit_tri_sync.main();
    unit_nios_link_and_blob_store.main();
    unit_m3_motion_kit.main();
    unit_m3_motion.main();
    unit_call_tokens.main();
    unit_m3_spring_curves.main();

    // Performance lifecycle, storage and resource regressions. No device FPS assertions.
    group('perf_lifecycle', perf_lifecycle.main);
    group('contextual_permissions', contextual_permissions.main);
    group(
      'background_service_serialization',
      background_service_serialization.main,
    );
    group('update_asset_integrity', update_asset_integrity.main);
    group('ota_update_artifact_state', ota_update_artifact_state.main);
    group('e2ee_streaming_file_cipher', e2ee_streaming_file_cipher.main);
    group('history_retention', history_retention.main);
    group('encrypted_history_archive', encrypted_history_archive.main);
    group('hive_account_cache', hive_account_cache.main);
    group('message_layout_store', message_layout_store.main);
    group(
      'fullscreen_image_cache_eviction',
      fullscreen_image_cache_eviction.main,
    );
    group('message_layout_delta', message_layout_delta.main);
    group('group_sender_name_header', group_sender_name_header.main);
    group('group_sender_name_wiring', group_sender_name_wiring.main);
    group('group_message_avatar', group_message_avatar.main);
    group('animated_media_budget', animated_media_budget.main);
    group('e2ee_file_pipeline', e2ee_file_pipeline.main);
    group('media_file_cache_pipeline', media_file_cache_pipeline.main);
    group('secret_storage_performance', secret_storage_performance.main);
    group('secret_attachment_file_store', secret_attachment_file_store.main);
    group(
      'secret_attachment_file_delivery',
      secret_attachment_file_delivery.main,
    );
    group('secret_engine_optimization', secret_engine_optimization.main);
    group('secret_coordinator_lifecycle', secret_coordinator_lifecycle.main);
    group('frame_percentiles', frame_percentiles.main);
    group('perf_logic_guards', perf_logic_guards.main);
    group('chat_algorithm_regressions', chat_algorithm_regressions.main);

    // Protocol & Logic Suites
    group('Call connection regression', call_signaling_connection.main);
    group('Call negotiation regression', call_negotiation.main);
    group('call_history_service', call_history_service.main);
    group('calls_localization_guard', calls_localization_guard.main);
    bots_inline_query.main();
    calls_gateway_limits.main();
    double_ratchet.main();
    e2ee_file_crypto.main();
    nios_core_parity.main();
    nios_core_storage.main();
    e2ee_safety_words.main();
    secret_chat_delivery.main();
    secret_chat_e2ee.main();
    secret_chat_ui.main();
    route_tab_switcher.main();
    ordinary_chat_realtime.main();
    interactive_messages.main();
    interactive_provider.main();
    interactive_widgets.main();
    appearance_palette.main();
    app_modals.main();
    formatter_and_detector.main();
    global_search_deep_links.main();
    group_moderation.main();
    milestone2_adversarial_stress.main();
    niosgram_media_reactions.main();
    privacy_blocklist.main();
    profile_schedule_badges.main();
    reports_support_spamblock.main();
    stickers.main();

    incoming_app_route.main();
    app_url_launcher.main();
    plus_activation_link.main();
    plus_activation_screen.main();
    plus_purchase_options.main();
    settings_plus_navigation.main();
    report_evidence_submission.main();

    // Screen & UI Widget Tests
    group('Incoming call regression', incoming_call_delivery.main);
    group('Call session tick', call_session_tick.main);
    chat_list_m1.main();
    legal_viewer_screen.main();
    onboarding_screens.main();
    screens_login_screen.main();
    screens_register_screen.main();

    // Full-audit regressions keep each file's setup/teardown scoped.
    group('audit_emoji_forms', audit_emoji_forms.main);
    group('audit_app_lock', audit_app_lock.main);
    group('audit_auth', audit_auth.main);
    group('audit_drafts', audit_drafts.main);
    group('audit_accounts', audit_accounts.main);
    group('audit_inbox_merge', audit_inbox_merge.main);
    group('audit_send_fence', audit_send_fence.main);
    group('audit_emoji_lifecycle', audit_emoji_lifecycle.main);
    group('audit_feed_races', audit_feed_races.main);
    group('niosgram_local_store', niosgram_local_store.main);
    group('niosgram_draft_restore', niosgram_draft_restore.main);
    group('niosgram_layout', niosgram_layout.main);
    group('niosgram_share', niosgram_share.main);
    group('audit_post_media', audit_post_media.main);
    group('audit_shared_post', audit_shared_post.main);
    group('audit_comments_draft', audit_comments_draft.main);
    group('audit_logs', audit_logs.main);
    group('audit_media_origin', audit_media_origin.main);
    group('encrypted_draft_sync', encrypted_draft_sync.main);
    group('encrypted_draft_codec', encrypted_draft_codec.main);
    group('live_location', live_location.main);
    group('chat_extras', chat_extras.main);
    group('file_request', file_request.main);
    group('m3_file_save_desktop', m3_file_save_desktop.main);
    group('media_local_path_security', media_local_path_security.main);

    // Settings redesign: account safety, real filesystem cleanup and adaptive UI.
    group('settings_redesign_test', settings_redesign_test.main);
    group(
      'settings_redesign_personalization_test',
      settings_redesign_personalization_test.main,
    );
    group(
      'settings_redesign_profile_editor_test',
      settings_redesign_profile_editor_test.main,
    );
    group('profile modal and presence polish', profile_polish.main);
    group(
      'settings_redesign_security_test',
      settings_redesign_security_test.main,
    );
    group('settings_redesign_system_test', settings_redesign_system_test.main);
    group(
      'settings_redesign_system_dialogs_test',
      settings_redesign_system_dialogs_test.main,
    );

    group(
      'settings_redesign_system_profile_dialogs_test',
      settings_redesign_system_profile_dialogs_test.main,
    );

    // Widgets
    expression_picker.main();
    expression_editing.main();
    neutral_inbox.main();
    message_surfaces.main();
    bot_keyboard_feedback.main();
    web_settings_paste.main();
    call_sender_quality.main();
    web_workspace.main();
    transport_reliability.main();
    inbox_reliability.main();
    message_previews.main();
    m3e_design_audit.main();
    widgets_chat_list_header.main();
    widgets_create_post_screen.main();
    widgets_niosgram_feed_m3.main();
    widgets_public_profile_gallery.main();
    settings_refresh.main();
    settings_registry_navigation.main();
    settings_integrity.main();
    settings_persistence.main();
    settings_health.main();
    account_deletion.main();
    account_deletion_screen.main();
    password_reset_service.main();
    password_reset_screen.main();
    notification_preferences.main();
    notification_settings_kinds.main();
    settings_group_radius.main();
    settings_performance_phase4.main();
    chat_productivity.main();
    widgets_settings_about_screen.main();
    widgets_settings_visual_regressions.main();
    widgets_settings_desktop_restructure.main();
    widgets_settings_master_detail.main();
    widgets_settings_screens_m3.main();
    widgets_settings_scroll_smoothness.main();
    widgets_settings_system_device.main();
    widgets_tab_shared_axis_switcher.main();
    nav_power_saver.main();
    incremental_media_list.main();
    ws_cached_image_race.main();
    recording_motion.main();
    media_controls_redesign.main();
    circle_recorder_design.main();
    inbox_saved_search.main();
    chat_input_motion.main();
    group('chat_detail_characterization', chat_detail_characterization.main);
    group('chat_detail_smoke', screens_chat_detail_smoke.main);
    group('chat_message_sheets', chat_message_sheets.main);
    group('chat_message_presenter', chat_message_presenter.main);
    group('chat_ai_rewrite_controller', chat_ai_rewrite_controller.main);
    group('chat_draft_controller', chat_draft_controller.main);
    group('chat_composer_controller', chat_composer_controller.main);
    group(
      'chat_message_action_controller',
      chat_message_action_controller.main,
    );
    group('chat_media_controller', chat_media_controller.main);
    group('chat_send_controller', chat_send_controller.main);
    group('chat_attachment_controller', chat_attachment_controller.main);
    group('chat_screen_lifecycle', chat_screen_lifecycle.main);
    group('screen_security_service', core_screen_security.main);
    group('avatar_shape', unit_avatar_shape.main);
    group('avatar_shape_widget', widgets_avatar_shape.main);
    group('chat_leave_cache_purge', chat_leave_cache_purge.main);
    niosgram_video.main();
    widgets_vector_illustrations.main();
    widgets_m3_motion_kit.main();
    widgets_m3_modal_route.main();
    widgets_m3_page_transitions.main();
    widgets_chat_viewport.main();
    widgets_bubble_reaction_chip.main();
    widgets_expression_panel_frame.main();
    widgets_app_refresh_indicator.main();
    widgets_app_navigation.main();
    widgets_app_side_sheet.main();
    widgets_swipe_action_row.main();
    widgets_reorder_slide.main();
    widgets_m3_entrance.main();
    group('chat_tile_inbox_regressions', chat_tile_inbox_regressions.main);
    group('wave_a_visual_tokens', wave_a_visual_tokens.main);
    group('app_bottom_nav_badge', app_bottom_nav_badge.main);
    group('inbox_inline_search', inbox_inline_search.main);
    group('inbox_presence_rebuild', inbox_presence_rebuild.main);
    group('inbox_cold_start', inbox_cold_start.main);
    group('chat_filter_persistence', chat_filter_persistence.main);
    group('chat_filter_bar_folders', widgets_chat_filter_bar_folders.main);
    group('chat_actions_modal', widgets_chat_actions_modal.main);
    group('inbox_selection', widgets_inbox_selection.main);
    group('inbox_state_ui', widgets_inbox_state_ui.main);
    group('inbox_state', providers_inbox_state.main);
    group('app_text_scaler', core_app_text_scaler.main);
    group('main_shell_inbox_pane', widgets_main_shell_inbox_pane.main);
    group('create_group', features_create_group.main);
    group('people_picker_states', features_people_picker_states.main);
    group('inbox_rows', features_inbox_rows.main);

    group('push_body_localization', push_body_localization.main);
    group('direct_chat_selection', unit_direct_chat_selection.main);
    group('sanitized_meta_chip', sanitized_meta_chip.main);
    group('direct_bridge_provider', direct_bridge_provider.main);
    group('direct_bridge_badge', direct_bridge_badge.main);
    group('chat_search_facets_bar', chat_search_facets_bar.main);
    group('perf_optimizations', perf_optimizations.main);
    group('nios_engine_v2', nios_engine_v2.main);
    group('nios_core_net', nios_core_net.main);
    group('nios_core_e2ee', nios_core_e2ee.main);
    group('high_refresh_rate', high_refresh_rate.main);
    // End-to-End & Integration Suites
    e2e_niosgram_and_settings.main();
    integration_e2e_auth_flow.main();
    integration_e2e_cold_start.main();
  });
}
