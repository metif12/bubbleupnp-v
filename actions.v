module main

import os

pub fn (mut app BubbleApp) set_nav(screen string) {
	app.nav = screen
	app.refresh_views()
}

pub fn (mut app BubbleApp) open_current() {
	item := app.queue.current_item() or {
		app.set_status('Nothing playing')
		return
	}
	if item.uri.starts_with('http://') || item.uri.starts_with('https://') {
		if open_external(item.uri) {
			app.set_status('Opened in system player: ${item.display_title()}')
		} else {
			app.set_status('Could not open external player')
		}
		return
	}
	if os.exists(item.uri) {
		if app.server != unsafe { nil } {
			url := app.server.media_url(item)
			if open_external(url) {
				app.set_status('Streaming locally: ${item.display_title()}')
				return
			}
		}
		if open_local_file(item.uri) {
			app.set_status('Opened in system player: ${item.display_title()}')
			return
		}
	}
	app.set_status('No player available for this item')
}

pub fn (mut app BubbleApp) start_server() {
	if app.server == unsafe { nil } {
		app.server = &LocalServer{}
	}
	app.server.start(&app.library)
	app.set_status('Local media server on port ${app.server.port}')
}

pub fn (mut app BubbleApp) copy_stream_url() {
	if item := app.queue.current_item() {
		if app.server != unsafe { nil } {
			app.set_status(app.server.media_url(item))
		}
	}
}

pub fn (mut app BubbleApp) clear_queue() {
	app.queue.clear()
	app.refresh_views()
	app.set_status('Queue cleared')
}

pub fn (mut app BubbleApp) set_discovery(seconds int) {
	app.settings.discovery_seconds = seconds
	app.save_settings()
	app.set_status('Discovery interval: ${seconds}s')
}

pub fn (mut app BubbleApp) volume_delta(delta int) {
	app.set_volume(app.volume + delta)
}

pub fn (mut app BubbleApp) seek_delta(seconds int) {
	app.seek_to(app.playback.position + seconds)
}

pub fn (mut app BubbleApp) set_quality(value string) {
	app.quality = value
	app.set_status('Quality: ${value}')
}
