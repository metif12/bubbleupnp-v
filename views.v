module main

pub struct ItemRow {
	pub:
		id       string
		title    string
		subtitle string
		meta     string
		glyph    string
		selected bool
		accent   bool
}

pub struct QueueRow {
	pub:
		id       string
		title    string
		subtitle string
		meta     string
		playing  bool
}

pub struct DeviceRow {
	pub:
		id       string
		name     string
		subtitle string
		role     string
		selected bool
		online   bool
	}

pub struct SourceRow {
	pub:
		id       string
		name     string
		glyph    string
		selected bool
	}

pub struct NavRow {
	pub:
		id       string
		name     string
		glyph    string
		selected bool
	}

pub fn glyph_for(kind string, container bool) string {
	if container {
		return '>'
	}
	return match kind {
		kind_music { '*' }
		kind_video { 'V' }
		kind_photo { 'P' }
		kind_radio { 'R' }
		else { '.' }
	}
}

pub fn (mut app BubbleApp) rebuild_rows() {
	app.breadcrumb = '${app.current_title()}  ·  ${app.visible_items.len} items'
	app.item_count = app.visible_items.len
	app.queue_label = app.queue.summary()
	app.device_label = app.renderer_name()
	app.volume_label = '${app.volume}%'
	left := app.queue.sleep_remaining()
	app.sleep_label = if left > 0 { '${left} min' } else { 'Off' }
	app.item_rows.clear()
	for item in app.visible_items {
		app.item_rows << ItemRow{
			id: item.id
			title: item.display_title()
			subtitle: item.subtitle()
			meta: if item.container { '${app.library.children_of(item.id)} items' } else { item.duration_text() }
			glyph: glyph_for(item.kind, item.container)
			selected: item.id == app.selected_item
			accent: item.kind == kind_radio || item.starred
		}
	}

	app.queue_rows.clear()
	for qi, entry in app.queue.items {
		app.queue_rows << QueueRow{
			id: entry.item.id
			title: entry.item.display_title()
			subtitle: entry.item.subtitle()
			meta: '${qi + 1}'
			playing: qi == app.queue.current
		}
	}

	app.device_rows.clear()
	for device in app.devices {
		is_renderer := device.udn == app.renderer_id
		is_server := device.udn == app.server_id
		app.device_rows << DeviceRow{
			id: device.udn
			name: device.name
			subtitle: device.model
			role: device.role
			selected: is_renderer || is_server
			online: device.online
		}
	}

	app.source_rows.clear()
	for source in app.library.sources {
		app.source_rows << SourceRow{
			id: source.id
			name: source.name
			glyph: match source.kind {
				'local' { 'L' }
				'upnp' { 'U' }
				else { 'M' }
			}
			selected: source.id == app.current_source()
		}
	}

	app.nav_rows.clear()
	nav_items := [
		['browse', 'Browse', '>'],
		['now', 'Now Playing', 'M'],
		['queue', 'Queue', '='],
		['devices', 'Devices', 'D'],
		['settings', 'Settings', 'S'],
	]
	for entry in nav_items {
		app.nav_rows << NavRow{
			id: entry[0]
			name: entry[1]
			glyph: entry[2]
			selected: entry[0] == app.nav
		}
	}
}
