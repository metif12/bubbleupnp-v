module main

import os
import time

pub struct ViewState {
	pub mut:
		source string
		parent string
		title  string
}

@[heap]
pub struct BubbleApp {
	pub mut:
		library       Library
		devices       []Device
		visible_items []MediaItem
		item_rows     []ItemRow
		queue_rows    []QueueRow
		device_rows   []DeviceRow
		source_rows   []SourceRow
		nav_rows      []NavRow
		queue         PlayerQueue
		queue_items   []QueueEntry
		settings      Settings
		playback      PlaybackState
		history       []ViewState
		nav           string = 'browse'
		search_query  string
		import_path   string
		server        &LocalServer = unsafe { nil }
		search_results []MediaItem
		selected_item string
		status        string = 'Ready'
		renderer_id   string
		server_id     string
		volume        int = 50
		sort_mode     string = 'title'
		filter_kind   string = 'all'
		discovery_busy bool
		last_scan     string
		now_title     string = 'Nothing playing'
		now_subtitle  string
		clock         string
		progress_label string
		volume_label  string = '50%'
		queue_label   string
		sleep_label   string = 'Off'
		device_label  string = 'This device'
		breadcrumb    string = 'Library'
		item_count    int
		quality        string = 'Original'
		connected     bool
		playlist_name string
		show_details  bool
		settings_path string
		bg            string = '#F1F5F9'
		panel         string = '#FFFFFF'
		panel_alt     string = '#E2E8F0'
		text          string = '#0F172A'
		muted         string = '#64748B'
		accent_color  string = '#2563EB'
		border        string = '#CBD5E1'
		selected_bg   string = '#DBEAFE'
		good          string = '#15803D'
		bad           string = '#B91C1C'
}

pub fn new_app() &BubbleApp {
	mut app := &BubbleApp{}
	app.library = demo_library()
	app.queue = new_queue()
	app.settings = default_settings()
	app.settings_path = config_path()
	app.load_settings()
	app.renderer_id = ''
	app.server_id = ''
	app.apply_theme()
	app.refresh_views()
	app.update_status()
	return app
}

pub fn (mut app BubbleApp) apply_theme() {
	if app.settings.dark_theme {
		app.bg = '#0B1120'
		app.panel = '#111C33'
		app.panel_alt = '#1E293B'
		app.text = '#E2E8F0'
		app.muted = '#94A3B8'
		app.accent_color = '#60A5FA'
		app.border = '#334155'
		app.selected_bg = '#1E3A5F'
		app.good = '#4ADE80'
		app.bad = '#F87171'
	} else {
		app.bg = '#F1F5F9'
		app.panel = '#FFFFFF'
		app.panel_alt = '#E2E8F0'
		app.text = '#0F172A'
		app.muted = '#64748B'
		app.accent_color = '#2563EB'
		app.border = '#CBD5E1'
		app.selected_bg = '#DBEAFE'
		app.good = '#15803D'
		app.bad = '#B91C1C'
	}
}

pub fn config_path() string {
	dir := os.join_path(os.home_dir(), '.bubbleupnp-v')
	os.mkdir_all(dir) or {}
	return os.join_path(dir, 'settings.json')
}

// Settings are stored as simple `key=value` lines. This avoids depending on
// json2 (not present in the official V 0.5.2 release) or json (removed in the
// development compiler), so one source tree builds with both toolchains.
fn setting_bool(value string) bool {
	return value == 'true' || value == '1'
}

pub fn (mut app BubbleApp) load_settings() {
	data := os.read_file(app.settings_path) or { return }
	for line in data.split('\n') {
		parts := line.split('=')
		if parts.len < 2 {
			continue
		}
		key := parts[0].trim(' ')
		value := parts[1..].join('=').trim(' ')
		match key {
			'dark_theme' { app.settings.dark_theme = setting_bool(value) }
			'accent' { app.settings.accent = value }
			'auto_discover' { app.settings.auto_discover = setting_bool(value) }
			'discovery_seconds' { app.settings.discovery_seconds = value.int() }
			'renderer_mode' { app.settings.renderer_mode = setting_bool(value) }
			'server_mode' { app.settings.server_mode = setting_bool(value) }
			'mock_fallback' { app.settings.mock_fallback = setting_bool(value) }
			'transcode' { app.settings.transcode = setting_bool(value) }
			'theme_name' { app.settings.theme_name = value }
			'language' { app.settings.language = value }
			else {}
		}
	}
}

pub fn (mut app BubbleApp) save_settings() {
	s := app.settings
	lines := [
		'dark_theme=${s.dark_theme}',
		'accent=${s.accent}',
		'auto_discover=${s.auto_discover}',
		'discovery_seconds=${s.discovery_seconds}',
		'renderer_mode=${s.renderer_mode}',
		'server_mode=${s.server_mode}',
		'mock_fallback=${s.mock_fallback}',
		'transcode=${s.transcode}',
		'theme_name=${s.theme_name}',
		'language=${s.language}',
	]
	os.write_file(app.settings_path, lines.join('\n') + '\n') or {
		app.status = 'Could not save settings'
	}
}

pub fn (mut app BubbleApp) set_status(message string) {
	app.status = message
}

pub fn (mut app BubbleApp) update_status() {
	if app.devices.len == 0 {
		app.status = 'No DLNA devices found — showing demo library'
	} else {
		app.connected = true
		app.status = '${app.devices.len} device(s) found · renderer: ${app.renderer_name()}'
	}
}

pub fn (app BubbleApp) renderer_name() string {
	for device in app.devices {
		if device.udn == app.renderer_id {
			return device.name
		}
	}
	return 'This device'
}

pub fn (app BubbleApp) selected_device() ?Device {
	for device in app.devices {
		if device.udn == app.renderer_id {
			return device
		}
	}
	return none
}

pub fn (app BubbleApp) selected_server() ?Device {
	for device in app.devices {
		if device.udn == app.server_id {
			return device
		}
	}
	return none
}

pub fn (mut app BubbleApp) refresh_views() {
	app.queue_items = app.queue.items.clone()
	app.search_results = app.library.search(app.search_query)
	mut items := app.library.browse(app.current_parent())
	items = sort_items(items)
	if app.filter_kind != 'all' {
		mut filtered := []MediaItem{}
		for item in items {
			if item.kind == app.filter_kind || (app.filter_kind == 'folders' && item.container) {
				filtered << item
			}
		}
		items = filtered.clone()
	}
	app.visible_items = items
	app.sync_now_playing()
	app.rebuild_rows()
}

fn sort_items(items []MediaItem) []MediaItem {
	mut result := items.clone()
	for i in 1 .. result.len {
		mut j := i
		for j > 0 && result[j].display_title().to_lower() < result[j - 1].display_title().to_lower() {
			tmp := result[j]
			result[j] = result[j - 1]
			result[j - 1] = tmp
			j--
		}
	}
	return result
}

pub fn (mut app BubbleApp) current_parent() string {
	if app.history.len == 0 {
		return app.current_source()
	}
	return app.history.last().parent
}

pub fn (app BubbleApp) current_source() string {
	if app.history.len == 0 {
		return 'music'
	}
	return app.history.last().source
}

pub fn (app BubbleApp) current_title() string {
	if app.history.len == 0 {
		return 'Library'
	}
	return app.history.last().title
}

pub fn (app BubbleApp) can_go_up() bool {
	return app.history.len > 1
}

pub fn (mut app BubbleApp) go_home() {
	app.history.clear()
	app.nav = 'browse'
	app.search_query = ''
	app.refresh_views()
}

pub fn (mut app BubbleApp) open_source(source_id string) {
	mut root := 'music'
	mut title := 'Library'
	for source in app.library.sources {
		if source.id == source_id {
			root = source.root_id
			title = source.name
		}
	}
	app.history.clear()
	app.history << ViewState{ source: source_id, parent: root, title: title }
	app.nav = 'browse'
	app.refresh_views()
}

pub fn (mut app BubbleApp) open_item(id string) {
	item := app.library.items[id] or { return }
	if item.container {
		app.history << ViewState{
			source: app.current_source()
			parent: item.id
			title: item.display_title()
		}
		if app.history.len > 24 {
			app.history.delete(1)
		}
		app.refresh_views()
		return
	}
	app.selected_item = id
	app.play_item(id)
}

pub fn (mut app BubbleApp) go_up() {
	if app.history.len > 1 {
		app.history.delete(app.history.len - 1)
		app.refresh_views()
	}
}

pub fn (mut app BubbleApp) play_item(id string) {
	item := app.library.items[id] or { return }
	app.queue.clear()
	app.queue.add(item, app.renderer_id, app.current_title())
	app.queue.current = 0
	app.send_to_renderer(item)
	app.nav = 'now'
	app.sync_now_playing()
	app.set_status('Playing ${item.display_title()}')
}

pub fn (mut app BubbleApp) play_all() {
	mut items := []MediaItem{}
	app.library.flatten(app.current_parent(), mut items)
	if items.len == 0 {
		items = app.visible_items.clone()
	}
	app.queue.clear()
	app.queue.add_all(items, app.renderer_id, app.current_title())
	if app.queue.len() > 0 {
		app.queue.current = 0
		app.send_to_renderer(app.queue.items[0].item)
	}
	app.refresh_views()
	app.set_status('Playing ${app.queue.len()} item(s)')
}

pub fn (mut app BubbleApp) enqueue_item(id string) {
	item := app.library.items[id] or { return }
	app.queue.add(item, app.renderer_id, app.current_title())
	app.refresh_views()
	app.set_status('Added ${item.display_title()} to queue')
}

pub fn (mut app BubbleApp) enqueue_all() {
	mut items := []MediaItem{}
	app.library.flatten(app.current_parent(), mut items)
	app.queue.add_all(items, app.renderer_id, app.current_title())
	app.refresh_views()
	app.set_status('Added ${items.len} item(s) to queue')
}

pub fn (mut app BubbleApp) remove_queue_item(index int) {
	app.queue.remove(index)
	app.refresh_views()
}

pub fn (mut app BubbleApp) play_queue_index(index int) {
	if app.queue.play_at(index) {
		app.send_to_renderer(app.queue.items[index].item)
		app.sync_now_playing()
	}
}

pub fn (mut app BubbleApp) send_to_renderer(item MediaItem) {
	if renderer := app.selected_device() {
		if item.uri.len > 0 && (item.uri.starts_with('http://') || item.uri.starts_with('https://')) {
			metadata := didl_metadata(item)
			set_uri(renderer, item.uri, metadata) or {
				app.set_status('Renderer rejected URI: ${err.msg()}')
			}
			play(renderer) or {}
		} else {
			app.set_status('Local item queued: ${item.display_title()}')
		}
	} else {
		app.set_status('Local playback: ${item.display_title()}')
	}
}

pub fn (mut app BubbleApp) sync_now_playing() {
	if item := app.queue.current_item() {
		app.now_title = item.display_title()
		app.now_subtitle = item.subtitle()
		if app.playback.position > item.duration && item.duration > 0 {
			app.playback.position = 0
		}
	} else {
		app.now_title = 'Nothing playing'
		app.now_subtitle = 'Choose something from your library'
	}
}

pub fn (mut app BubbleApp) toggle_play() {
	if app.playback.state == state_playing {
		app.playback.state = state_paused
		if renderer := app.selected_device() {
			pause(renderer) or {}
		}
	} else {
		if app.queue.len() == 0 && app.visible_items.len > 0 {
			app.play_all()
		}
		app.playback.state = state_playing
		if renderer := app.selected_device() {
			play(renderer) or {}
		}
	}
	app.set_status(app.playback.state)
}

pub fn (mut app BubbleApp) stop() {
	app.playback.state = state_stopped
	if renderer := app.selected_device() {
		stop(renderer) or {}
	}
	app.set_status('Stopped')
}

pub fn (mut app BubbleApp) next() {
	if app.queue.next(false) {
		if item := app.queue.current_item() {
			app.send_to_renderer(item)
		}
	}
	app.refresh_views()
}

pub fn (mut app BubbleApp) previous() {
	if app.queue.previous() {
		if item := app.queue.current_item() {
			app.send_to_renderer(item)
		}
	}
	app.refresh_views()
}

pub fn (mut app BubbleApp) toggle_shuffle() {
	app.queue.shuffle = !app.queue.shuffle
	app.playback.shuffle = app.queue.shuffle
	app.set_status(if app.queue.shuffle { 'Shuffle on' } else { 'Shuffle off' })
}

pub fn (mut app BubbleApp) toggle_repeat() {
	if !app.queue.repeat_all && !app.queue.repeat_one {
		app.queue.repeat_all = true
		app.queue.repeat_one = false
	} else if app.queue.repeat_all {
		app.queue.repeat_all = false
		app.queue.repeat_one = true
	} else {
		app.queue.repeat_one = false
	}
	app.playback.repeat_all = app.queue.repeat_all
	app.playback.repeat_one = app.queue.repeat_one
	app.set_status(if app.queue.repeat_one { 'Repeat one' } else if app.queue.repeat_all { 'Repeat all' } else { 'Repeat off' })
}

pub fn (mut app BubbleApp) set_volume(value int) {
	app.volume = if value < 0 { 0 } else if value > 100 { 100 } else { value }
	if renderer := app.selected_device() {
		set_volume(renderer, app.volume) or {}
	}
}

pub fn (mut app BubbleApp) seek_to(seconds int) {
	app.playback.position = seconds
	if renderer := app.selected_device() {
		seek(renderer, seconds) or {}
	}
}

pub fn (mut app BubbleApp) set_sleep(minutes int) {
	app.queue.set_sleep(minutes)
	app.playback.sleep_minutes = minutes
	app.set_status(if minutes > 0 { 'Sleep timer: ${minutes} min' } else { 'Sleep timer off' })
}

pub fn (mut app BubbleApp) toggle_star(id string) {
	mut item := app.library.items[id] or { return }
	item.starred = !item.starred
	app.library.items[id] = item
	app.refresh_views()
}

pub fn (mut app BubbleApp) search_changed(value string) {
	app.search_query = value
	app.search_results = app.library.search(value)
}

pub fn (mut app BubbleApp) set_sort(mode string) {
	app.sort_mode = mode
	app.refresh_views()
}

pub fn (mut app BubbleApp) set_filter(kind string) {
	app.filter_kind = kind
	app.refresh_views()
}

pub fn (mut app BubbleApp) select_renderer(udn string) {
	app.renderer_id = udn
	app.update_status()
}

pub fn (mut app BubbleApp) select_server(udn string) {
	app.server_id = udn
	app.update_status()
}

pub fn (mut app BubbleApp) refresh_devices_from(result DiscoveryResult) {
	app.devices = result.devices
	app.discovery_busy = false
	app.last_scan = time.now().strftime('%H:%M:%S')
	if app.renderer_id.len == 0 {
		for device in app.devices {
			if device.role == role_renderer {
				app.renderer_id = device.udn
				break
			}
		}
	}
	if app.server_id.len == 0 {
		for device in app.devices {
			if device.role == role_server {
				app.server_id = device.udn
				break
			}
		}
	}
	app.update_status()
	app.rebuild_rows()
}

pub fn (mut app BubbleApp) browse_upnp(object_id string) {
	server := app.selected_server() or {
		app.set_status('No UPnP server selected')
		return
	}
	result := browse(server, object_id, 0, 200)
	if result.error.len > 0 {
		app.set_status('Browse failed: ${result.error}')
		return
	}
	for item in result.items {
		app.library.add(item)
	}
	app.history << ViewState{ source: server.udn, parent: object_id, title: object_id }
	app.refresh_views()
	app.set_status('Browsed ${result.items.len} item(s) from ${server.name}')
}

pub fn (mut app BubbleApp) toggle_theme() {
	app.settings.dark_theme = !app.settings.dark_theme
	app.apply_theme()
	app.save_settings()
}

pub fn (mut app BubbleApp) set_theme(name string) {
	app.settings.theme_name = name
	app.settings.dark_theme = name == 'dark'
	app.apply_theme()
	app.save_settings()
}

pub fn (mut app BubbleApp) toggle_setting(name string) {
	match name {
		'auto_discover' { app.settings.auto_discover = !app.settings.auto_discover }
		'renderer_mode' { app.settings.renderer_mode = !app.settings.renderer_mode }
		'server_mode' { app.settings.server_mode = !app.settings.server_mode }
		'mock_fallback' { app.settings.mock_fallback = !app.settings.mock_fallback }
		'transcode' { app.settings.transcode = !app.settings.transcode }
		else {}
	}
	app.save_settings()
}

pub fn (mut app BubbleApp) import_local(path string) {
	new_local_source(mut app.library, path)
	app.open_source('local')
	app.set_status('Imported local media')
}

pub fn (mut app BubbleApp) tick() {
	app.clock = time.now().strftime('%H:%M')
	left := app.queue.sleep_remaining()
	if app.queue.sleep_deadline > 0 && left == 0 {
		app.stop()
		app.queue.set_sleep(0)
		app.set_status('Sleep timer ended')
	}
	if app.playback.state == state_playing && app.queue.len() > 0 {
		if item := app.queue.current_item() {
			app.playback.duration = item.duration
			if app.playback.position < item.duration {
				app.playback.position++
			} else if app.queue.next(true) {
				if next_item := app.queue.current_item() {
					app.send_to_renderer(next_item)
				}
			}
		}
	}
	app.playback.sleep_left = left
	app.progress_label = '${format_clock(app.playback.position)} / ${format_clock(app.playback.duration)}'
	app.sync_now_playing()
	app.queue_items = app.queue.items.clone()
	app.rebuild_rows()
}
