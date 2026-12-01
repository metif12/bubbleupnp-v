module main

import ui2

const app_vml_source = $embed_file('app.vml').to_string()
const app_state = &BubbleApp{}

fn tick() {
	mut app := unsafe { app_state }
	app.tick()
	ui2.request_refresh()
	ui2.after(1.0, tick)
}

fn initial_scan() {
	mut app := unsafe { app_state }
	if app.settings.auto_discover {
		app.rescan()
	}
	ui2.after(0.3, poll_scan)
}

fn poll_scan() {
	mut app := unsafe { app_state }
	app.poll_scan()
	ui2.request_refresh()
	if app.discovery_busy {
		ui2.after(0.3, poll_scan)
	}
}

fn main() {
	unsafe {
		*app_state = *new_app()
	}
	ui2.after(1.0, tick)
	ui2.after(0.6, initial_scan)
	ui2.run_vml[&BubbleApp](
		source: app_vml_source
		model: app_state
		title: 'BubbleUPnP V — DLNA / Chromecast style controller'
		width: 1180
		height: 760
		min_width: 760
		min_height: 520
	) or { panic(err) }
}
