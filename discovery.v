module main

struct ScanState {
	mut:
		result  DiscoveryResult
		done    bool
		running bool
}

const scan_state = &ScanState{}

fn do_scan(seconds int) {
	result := discover(seconds)
	mut scan := unsafe { scan_state }
	scan.result = result
	scan.done = true
	scan.running = false
}

pub fn (mut app BubbleApp) rescan() {
	mut scan := unsafe { scan_state }
	if scan.running {
		app.set_status('Scan already in progress')
		return
	}
	scan.done = false
	scan.running = true
	app.discovery_busy = true
	app.set_status('Scanning for DLNA devices...')
	spawn do_scan(app.settings.discovery_seconds)
}

pub fn (mut app BubbleApp) poll_scan() {
	mut scan := unsafe { scan_state }
	if !scan.done {
		return
	}
	scan.done = false
	app.refresh_devices_from(scan.result)
	if scan.result.errors.len > 0 {
		app.set_status('Scan complete: ${scan.result.errors[0]}')
	} else {
		app.set_status('Scan complete at ${app.last_scan}')
	}
}
