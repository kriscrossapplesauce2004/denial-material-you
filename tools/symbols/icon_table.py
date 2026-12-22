"""Which Material Symbol stands for which of Flutter's old Material Icons.

An icon that isn't named here keeps its own name and is drawn outlined, as
Android 16 draws everything that isn't on, selected or playing.
"""

# Old name -> symbol, where the names differ or Android picked another drawing.
RENAMED = {
    '3d_rotation': '3d_rotation',
    'threed_rotation': '3d_rotation',
    'battery_0_bar': 'battery_android_0',
    'battery_1_bar': 'battery_android_1',
    'battery_2_bar': 'battery_android_2',
    'battery_3_bar': 'battery_android_3',
    'battery_4_bar': 'battery_android_4',
    'battery_5_bar': 'battery_android_5',
    'battery_6_bar': 'battery_android_6',
    'battery_alert': 'battery_android_alert',
    'battery_charging_full': 'battery_android_bolt',
    'battery_full': 'battery_android_full',
    'battery_saver': 'battery_android_plus',
    'battery_std': 'battery_android_full',
    'battery_unknown': 'battery_android_question',
    'brightness_medium': 'brightness_6',
    'emoji_flags': 'flag',
    'error_outline': 'error',
    'file_download': 'download',
    'file_upload': 'upload',
    'help_outline': 'help',
    'info_outline': 'info',
    'insert_drive_file': 'draft',
    'keyboard_alt': 'keyboard',
    'keyboard_capslock': 'keyboard_capslock',
    'lock_outline': 'lock',
    'mic_none': 'mic',
    'notifications_none': 'notifications',
    'outlined_flag': 'flag',
    'phone_android': 'mobile',
    'phone_iphone': 'mobile',
    'phonelink_erase': 'mobile_cancel',
    'place': 'location_on',
    'screen_lock_portrait': 'mobile_rotate_lock',
    'screen_lock_rotation': 'mobile_rotate_lock',
    'screen_rotation': 'mobile_rotate',
    'smartphone': 'mobile',
    'star_border': 'star',
    'vibration': 'mobile_vibrate',
    'warning_amber': 'warning',
}

# Drawn filled when the old name was the plain or the rounded one: transport
# and call buttons, volume, batteries, and marks that say something is set.
# Their _outlined and _outline variants stay outlined.
FILLED = set('''
    android auto_awesome battery_alert battery_charging_full battery_unknown
    bolt call call_end check_box check_circle circle fast_forward fast_rewind
    favorite folder movie notifications_active pause person play_arrow
    play_circle push_pin send skip_next skip_previous star stop stop_circle
    verified volume_down volume_mute volume_off volume_up
'''.split())

# Where one old icon had two jobs. The first rule that fits wins:
# (file, text shortly before the icon or '', old names or None for all,
#  symbol or None for the usual one, filled or None for the usual look)
PLACES = [
    # The recording switch has a symbol of its own in Android.
    ('quick_settings_panel.dart', '', {'radio_button_checked'}, 'screen_record', None),
    ('notification_center.dart', '', {'radio_button_checked'}, 'screen_record', None),
    ('qs_catalog.dart', '', {'radio_button_checked'}, 'screen_record', None),
    # Charging only so far, for the battery's health.
    ('quick_tile_detail_surface.dart', '', {'battery_saver'}, 'battery_android_shield', None),
    ('qs_tile_page.dart', '', {'battery_saver'}, 'battery_android_shield', None),
    # Shift is an arrow with a stem, not the arrow key.
    ('shell_osk_panel.dart', '_OskControl.shift,', {'keyboard_arrow_up'}, 'shift', False),
    ('shell_osk_panel.dart', '', {'keyboard_capslock'}, 'shift_lock', True),
    ('shell_osk_panel.dart', '', {'send'}, 'send', True),
    # The button to a desktop that is already showing.
    ('shelf.dart', 'desktopVisible', {'desktop_windows'}, None, True),
    # Do not disturb in a status bar is only there while it is on.
    ('status_pill.dart', '', {'do_not_disturb_on'}, None, True),
    ('notification_panel.dart', '', {'do_not_disturb_on'}, None, True),
    ('phone_shade.dart', '', {'do_not_disturb_on'}, None, True),
    # The padlock of a lock screen, as opposed to a button that locks.
    ('lock_screen_background.dart', '', {'lock'}, None, True),
    ('lock_screen_pane.dart', '', {'lock', 'lock_open'}, None, True),
    ('lock_pin_stage.dart', '', {'lock'}, None, True),
    ('fingerprint_mark.dart', '', {'lock'}, None, True),
    ('lock_authentication_panels.dart', '', {'lock'}, None, True),
    ('user_verification_sheet.dart', '', {'lock'}, None, True),
    # App icons and file kinds are solid shapes on a color or in one.
    ('google_icon_pack.dart', '', None, None, True),
    ('desktop_icons.dart', 'DesktopFileKind.', None, None, True),
    ('desktop_icons.dart', 'const Color(', {'insert_drive_file'}, None, True),
    ('desktop_icons.dart', '_ => (', {'insert_drive_file'}, None, True),
]

# Turned around in languages written from right to left, as in Flutter.
MIRRORED = set('''
    arrow_back arrow_forward backspace call_received chevron_left
    chevron_right first_page help input keyboard_backspace keyboard_tab
    label last_page list mobile_screen_share open_in_new queue_music redo
    reply screen_share send sort trending_up undo view_list view_quilt
'''.split())

# Not used yet, but likely next: they are in the font so that the script can
# take them without building it again.
SPARE = '''
    account_circle add_circle alarm archive arrow_circle_up arrow_drop_up
    arrow_upward aspect_ratio audio_file backspace battery_android_0
    battery_android_shield bug_report build cached calendar_today
    calendar_month camera cancel cast cast_connected check_circle
    check_indeterminate_small chat collections_bookmark
    content_cut contrast crop dangerous data_usage date_range delete_forever
    delete_sweep devices display_settings done done_all download
    downloading drag_handle draw east edit_note email event expand
    favorite file_open filter_list first_page flashlight_off flight
    format_size forward_10 gif_box gps_fixed group hd home
    hourglass_empty hub ink_pen input invert_colors joystick keyboard_hide
    keyboard_backspace keep label laptop last_page library_music lightbulb
    list location_off lock_clock lyrics magnification_large mail manage_accounts
    maximize menu menu_open mobile_cast mobile_off mobile_screen_share
    mode_night motion_photos_on my_location new_releases nfc
    night_sight_auto nightlight no_accounts notification_important
    offline_bolt overview_key pan_tool pending phone picture_in_picture
    photo_camera photo_library pip policy preview print queue_music
    recent_actors redo repeat repeat_one replay replay_10 reply report
    rotate_left rotate_right router save save_as screen_share screenshot
    sd_card sentiment_satisfied settings_ethernet settings_input_component
    share shopping_cart shuffle signal_wifi_off south splitscreen
    splitscreen_left splitscreen_right star subtitles subdirectory_arrow_left
    support swap_vert swipe system_update tablet text_fields thumb_up
    timelapse title toggle_on touchpad_mouse translate trending_up
    undo update upload videocam videocam_off view_agenda view_list view_module
    accessibility animation back_hand blur_off border_all bookmark
    broadcast_on_home cell_tower celebration clear color_lens colorize
    contacts cookie copy_all dns do_not_touch electric_bolt exit_to_app
    face format_bold format_italic format_list_bulleted format_quote
    format_underlined front_hand gesture gif grade gradient grid_on grid_off
    height hearing keyboard_command_key keyboard_double_arrow_left
    keyboard_double_arrow_right keyboard_voice layers_clear line_weight
    link_off local_cafe local_fire_department lock_reset loop
    mode_fan mouse mark_chat_read mark_chat_unread more music_video
    near_me numbers open_in_browser pageview pan_zoom pause_circle pets
    phone_disabled phone_forwarded phone_in_talk phonelink photo pinch
    phonelink_lock phonelink_off phonelink_setup playlist_play power
    power_off question_mark rectangle reorder rounded_corner route
    screen_search_desktop sensors sentiment_dissatisfied
    sentiment_very_satisfied short_text snooze spellcheck swipe_down
    swipe_left swipe_right swipe_up switch_left switch_right tag
    text_decrease text_increase timer_off tonality toc touch_app
    transform tungsten vertical_align_bottom vertical_align_center
    vertical_align_top vertical_split video_library view_column view_comfy
    view_day view_headline view_sidebar water_drop web whatshot width
    wrap_text
    voice_chat volume_mute vpn_key vpn_lock watch west wifi_tethering
    window work zoom_in zoom_out
'''.split()
