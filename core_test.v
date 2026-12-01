module main

fn test_parse_clock() {
	assert parse_clock('0:03:21') == 201
	assert parse_clock('1:02:03') == 3723
	assert parse_clock('') == 0
}

fn test_ssdp_response() {
	valid := 'HTTP/1.1 200 OK\r\nCACHE-CONTROL: max-age=1800\r\nST: urn:schemas-upnp-org:device:MediaServer:1\r\nLOCATION: http://192.168.1.20:8080/desc.xml\r\nUSN: uuid:abc::urn:schemas-upnp-org:device:MediaServer:1\r\n\r\n'
	headers := parse_ssdp_response(valid) or {
		assert false
		return
	}
	assert headers['location'] == 'http://192.168.1.20:8080/desc.xml'
	assert headers['st'].contains('MediaServer')
	assert parse_ssdp_response('HTTP/1.1 404 Not Found\r\n\r\n') == none
}

fn test_device_description() {
	xml := '<?xml version="1.0"?><root><device><friendlyName>Living Room TV</friendlyName><UDN>uuid:tv-1</UDN><modelName>Smart TV</modelName><iconUrl>/icon.png</iconUrl><serviceList><service><serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType><controlURL>/upnp/control/avtransport</controlURL><eventSubURL>/upnp/event/avtransport</eventSubURL><SCPDURL>/avtransport.xml</SCPDURL></service></serviceList></device></root>'
	device := parse_device_description('http://192.168.1.30:80/desc.xml', xml)
	assert device.name == 'Living Room TV'
	assert device.udn == 'uuid:tv-1'
	assert device.services.len == 1
	assert device.services[0].control_url == 'http://192.168.1.30:80/upnp/control/avtransport'
	assert device.icon_url == 'http://192.168.1.30:80/icon.png'
}

fn test_parse_didl() {
	didl := '<DIDL-Lite xmlns:dc="http://purl.org/dc/elements/1.1/"><container id="folder-1" parentID="0" restricted="1"><dc:title>Albums</dc:title><upnp:class>object.container</upnp:class></container><item id="song-1" parentID="folder-1" restricted="1"><dc:title>Nightbloom</dc:title><dc:creator>Aurora Fields</dc:creator><upnp:album>Slow River</upnp:album><upnp:class>object.item.audioItem.musicTrack</upnp:class><res duration="0:04:12" size="12345" protocolInfo="http-get:*:audio/mpeg:DLNA.ORG_OP=01">http://192.168.1.20/song.mp3</res></item></DIDL-Lite>'
	items := parse_didl(didl, '0', 'uuid:server')
	assert items.len == 2
	assert items[0].container
	assert items[0].title == 'Albums'
	assert items[1].title == 'Nightbloom'
	assert items[1].artist == 'Aurora Fields'
	assert items[1].kind == kind_music
	assert items[1].duration == 252
	assert items[1].uri == 'http://192.168.1.20/song.mp3'
}

fn test_demo_library() {
	lib := demo_library()
	root := lib.browse('music')
	assert root.len == 4
	matches := lib.search('nightbloom')
	assert matches.len > 0
	assert matches[0].title == 'Nightbloom'
	tracks := lib.browse('artist-0-a1')
	assert tracks.len > 0
}

fn test_queue_behaviour() {
	mut q := new_queue()
	for i in 0 .. 3 {
		q.add(MediaItem{ id: 'item-${i}', title: 'Track ${i}' }, 'renderer-1', 'test')
	}
	assert q.len() == 3
	assert q.current == 0
	assert q.next(false)
	assert q.current == 1
	assert q.previous()
	assert q.current == 0
	q.remove(1)
	assert q.len() == 2
	q.set_sleep(15)
	assert q.sleep_remaining() > 0
	q.set_sleep(0)
	assert q.sleep_remaining() == 0
}

fn test_app_shell() {
	mut app := new_app()
	assert app.visible_items.len == 4
	assert app.item_rows.len == 4
	assert app.nav_rows.len == 5
	assert app.source_rows.len == 5
	app.set_filter('music')
	assert app.visible_items.len == 4
	app.set_filter('video')
	assert app.visible_items.len == 0
	app.set_filter('all')
	app.open_source('radio')
	assert app.visible_items.len == 4
	app.set_nav('now')
	assert app.nav == 'now'
}
