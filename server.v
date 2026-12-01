module main

import net
import os
import sync

pub const local_server_port = 18888

pub struct LocalServer {
	pub mut:
		running bool
		port    int = local_server_port
		library &Library = unsafe { nil }
		mutex   &sync.Mutex = sync.new_mutex()
	}

pub fn (mut server LocalServer) start(lib &Library) {
	server.library = lib
	if server.running {
		return
	}
	server.running = true
	spawn server.serve()
}

fn http_header(status string, content_type string, length int, extra string) string {
	return 'HTTP/1.1 ${status}\r\n' +
		'Content-Type: ${content_type}\r\n' +
		'Content-Length: ${length}\r\n' +
		'Accept-Ranges: bytes\r\n' +
		extra +
		'Connection: close\r\n' +
		'\r\n'
}

fn mime_for(path string) string {
	name := path.to_lower()
	if name.ends_with('.mp3') || name.ends_with('.aac') || name.ends_with('.m4a') {
		return 'audio/mpeg'
	}
	if name.ends_with('.flac') {
		return 'audio/flac'
	}
	if name.ends_with('.ogg') || name.ends_with('.opus') {
		return 'audio/ogg'
	}
	if name.ends_with('.wav') {
		return 'audio/wav'
	}
	if name.ends_with('.mp4') || name.ends_with('.m4v') {
		return 'video/mp4'
	}
	if name.ends_with('.mkv') {
		return 'video/x-matroska'
	}
	if name.ends_with('.webm') {
		return 'video/webm'
	}
	if name.ends_with('.png') {
		return 'image/png'
	}
	return 'image/jpeg'
}

fn (mut server LocalServer) handle(mut conn &net.TcpConn) {
	mut buf := []u8{len: 16384}
	n := conn.read(mut buf) or { return }
	if n <= 0 {
		return
	}
	request := buf[..n].bytestr()
	lines := request.split('\r\n')
	if lines.len == 0 {
		return
	}
	request_line := lines[0]
	parts := request_line.split(' ')
	if parts.len < 2 {
		return
	}
	target := parts[1]
	qmark := target.index('?') or { target.len }
	path := target[..qmark]
	server.mutex.lock()
	defer {
		server.mutex.unlock()
	}
	mut range_header := ''
	for line in lines[1..] {
		if line.to_lower().starts_with('range:') {
			range_header = line
		}
	}

	if path == '/' || path == '/status' {
		body := 'BubbleUPnP-V local media server OK'
		conn.write_string(http_header('200 OK', 'text/plain', body.len, '') + body) or {}
		return
	}
	if path == '/description.xml' {
		uuid := 'bubbleupnp-v-${server.port}'
		xml := '<?xml version="1.0"?>' +
			'<root xmlns="urn:schemas-upnp-org:device-1-0"><specVersion><major>1</major><minor>0</minor></specVersion>' +
			'<device><deviceType>urn:schemas-upnp-org:device:MediaServer:1</deviceType>' +
			'<friendlyName>BubbleUPnP V Server</friendlyName><manufacturer>Vlang</manufacturer>' +
			'<modelName>BubbleUPnP V</modelName><UDN>uuid:${uuid}</UDN>' +
			'<serviceList><service><serviceType>urn:schemas-upnp-org:service:ContentDirectory:1</serviceType>' +
			'<serviceId>urn:upnp-org:serviceId:ContentDirectory</serviceId>' +
			'<SCPDURL>/cd.xml</SCPDURL><controlURL>/cd/control</controlURL><eventSubURL>/cd/event</eventSubURL>' +
			'</service></serviceList></device></root>'
		conn.write_string(http_header('200 OK', 'text/xml', xml.len, '') + xml) or {}
		return
	}

	if path.starts_with('/media/') {
		id := path[7..]
		item := server.library.items[id] or {
			notfound := 'Not found'
			conn.write_string(http_header('404 Not Found', 'text/plain', notfound.len, '') + notfound) or {}
			return
		}
		file_path := item.uri
		data := os.read_bytes(file_path) or {
			missing := 'Media file unavailable'
			conn.write_string(http_header('404 Not Found', 'text/plain', missing.len, '') + missing) or {}
			return
		}
		content_type := if item.mime.len > 0 { item.mime } else { mime_for(file_path) }
		if range_header.len > 0 && range_header.contains('bytes=') {
			eq := range_header.index('bytes=') or { 0 }
			spec := range_header[eq + 6..]
			dash := spec.index('-') or { spec.len }
			mut start := spec[..dash].i64()
			mut end := if dash < spec.len { spec[dash + 1..].i64() } else { data.len - 1 }
			if start < 0 {
				start = 0
			}
			if end >= data.len {
				end = data.len - 1
			}
			if start <= end && end < data.len {
				length := int(end - start + 1)
				extra := 'Content-Range: bytes ${start}-${end}/${data.len}\r\n'
				conn.write_string(http_header('206 Partial Content', content_type, length, extra)) or {}
				conn.write(data[start..end + 1]) or {}
				return
			}
		}
		conn.write_string(http_header('200 OK', content_type, data.len, '')) or {}
		conn.write(data) or {}
		return
	}

	missing := 'Unknown path'
	conn.write_string(http_header('404 Not Found', 'text/plain', missing.len, '') + missing) or {}
}

fn (mut server LocalServer) serve() {
	mut listener := net.listen_tcp(.ip, '0.0.0.0:${server.port}', net.ListenOptions{}) or {
		server.running = false
		return
	}
	defer {
		listener.close() or {}
	}
	for {
		mut conn := listener.accept() or { break }
		spawn server.handle(mut conn)
	}
}

pub fn (server LocalServer) media_url(item MediaItem) string {
	return 'http://127.0.0.1:${server.port}/media/${item.id}'
}
