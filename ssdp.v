module main

import net
import time
import net.http

const ssdp_multicast = '239.255.255.250:1900'
const ssdp_targets = [
	'urn:schemas-upnp-org:device:MediaServer:1',
	'urn:schemas-upnp-org:device:MediaRenderer:1',
	'upnp:rootdevice',
]

pub struct DiscoveryResult {
	pub mut:
		devices  []Device
		errors   []string
		send_ok  bool
		received int
}

fn msearch(st string, mx int) string {
	return 'M-SEARCH * HTTP/1.1\r\n' +
		'HOST: ${ssdp_multicast}\r\n' +
		'MAN: "ssdp:discover"\r\n' +
		'MX: ${mx}\r\n' +
		'ST: ${st}\r\n' +
		'\r\n'
}

pub fn index_from(s string, needle string, from int) ?int {
	if from < 0 || from >= s.len {
		return none
	}
	pos := s[from..].index(needle) or { return none }
	return from + pos
}

pub fn parse_ssdp_response(response string) ?map[string]string {
	lines := response.replace('\r\n', '\n').split('\n')
	if lines.len == 0 || !lines[0].to_upper().contains('200') {
		return none
	}
	mut result := map[string]string{}
	for line in lines[1..] {
		idx := line.index(':') or { continue }
		key := line[..idx].trim(' \r\n\t').to_lower()
		if key.len > 0 {
			result[key] = line[idx + 1..].trim(' \r\n\t')
		}
	}
	if result['location'].len == 0 {
		return none
	}
	return result
}

// discover performs a real SSDP M-SEARCH and resolves each unique device
// description. Failures are collected in the result instead of aborting, so
// the UI can fall back to demo data on restricted networks.
pub fn discover(seconds int) DiscoveryResult {
	mut out := DiscoveryResult{}
	mut conn := net.listen_udp('0.0.0.0:0') or {
		out.errors << 'UDP bind failed: ${err}'
		return out
	}
	defer {
		conn.close() or {}
	}
	conn.set_multicast_ttl(4) or {}
	conn.set_multicast_loop(true) or {}
	addrs := net.resolve_addrs(ssdp_multicast, .ip, .udp) or {
		out.errors << 'SSDP address resolution failed: ${err}'
		return out
	}
	if addrs.len == 0 {
		out.errors << 'SSDP address resolution returned no address'
		return out
	}

	for target in ssdp_targets {
		conn.write_to_string(addrs[0], msearch(target, 1)) or {
			out.errors << 'M-SEARCH send failed: ${err}'
			continue
		}
		out.send_ok = true
	}

	timeout := if seconds < 1 { 1 } else { seconds }
	conn.set_read_timeout(timeout * time.second)
	mut seen := map[string]bool{}
	deadline := time.now().unix() + i64(timeout + 1)
	for time.now().unix() < deadline {
		mut buf := []u8{len: 8192}
		read, _ := conn.read(mut buf) or { break }
		if read <= 8 {
			continue
		}
		out.received++
		text := buf[..read].bytestr()
		headers := parse_ssdp_response(text) or { continue }
		location := headers['location']
		usn := headers['usn']
		st := headers['st'].to_lower()
		key := if usn.len > 0 { usn } else { location }
		if seen[key] {
			continue
		}
		seen[key] = true
		mut device := fetch_description(location)
		device.role = if st.contains('mediaserver') || st.contains('contentdirectory') { role_server } else { role_renderer }
		if device.name.len == 0 {
			device.name = short_host(location)
		}
		device.location = location
		device.host = host_of(location)
		device.port = port_of(location)
		device.online = true
		out.devices << device
	}
	return out
}

pub fn short_host(location string) string {
	host := host_of(location)
	parts := host.split('.')
	return if parts.len > 0 { parts[0] } else { host }
}

pub fn host_of(location string) string {
	rest := location.replace('http://', '').replace('https://', '')
	idx := rest.index('/') or { rest.len }
	mut end := rest.index(':') or { idx }
	if end > idx {
		end = idx
	}
	return rest[..end]
}

pub fn port_of(location string) int {
	rest := location.replace('http://', '').replace('https://', '')
	end := rest.index('/') or { rest.len }
	authority := rest[..end]
	colon := authority.index(':') or { return 80 }
	port := authority[colon + 1..].int()
	return if port > 0 { port } else { 80 }
}

pub fn base_url(location string) string {
	idx := index_from(location, '/', 8) or { return location }
	return location[..idx]
}

pub fn resolve_url(base string, reference string) string {
	if reference.starts_with('http://') || reference.starts_with('https://') {
		return reference
	}
	trimmed := reference.trim_left('/')
	if base.ends_with('/') {
		return base + trimmed
	}
	return base + '/' + trimmed
}

fn tag_content(xml string, tag string) string {
	mut from := 0
	for _ in 0 .. 8 {
		start := index_from(xml, '<' + tag, from) or { return '' }
		gt := index_from(xml, '>', start) or { return '' }
		if gt > 0 && xml[gt - 1..gt] == '/' {
			return ''
		}
		close := index_from(xml, '</' + tag + '>', gt) or { return '' }
		value := xml[gt + 1..close].trim(' \r\n\t')
		if value.len == 0 {
			from = close + tag.len + 3
			continue
		}
		return value
	}
	return ''
}

fn xml_unescape(value string) string {
	return value.replace('&lt;', '<').replace('&gt;', '>').replace('&quot;', '"').replace('&apos;', "'").replace('&amp;', '&')
}

pub fn parse_device_description(location string, xml string) Device {
	mut device := Device{ location: location }
	device.udn = xml_unescape(tag_content(xml, 'UDN'))
	device.name = xml_unescape(tag_content(xml, 'friendlyName'))
	device.model = xml_unescape(tag_content(xml, 'modelName'))
	device.manufacturer = xml_unescape(tag_content(xml, 'manufacturer'))
	device.icon_url = xml_unescape(tag_content(xml, 'iconUrl'))
	base := base_url(location)
	if device.icon_url.len > 0 {
		device.icon_url = resolve_url(base, device.icon_url)
	}
	mut rest := xml
	mut guard := 0
	for guard < 32 {
		guard++
		begin := rest.index('<service>') or {
			rest.index('<service ') or { break }
		}
		end := rest.index('</service>') or { break }
		if end <= begin {
			break
		}
		block := rest[begin..end]
		service_type := xml_unescape(tag_content(block, 'serviceType'))
		if service_type.len > 0 {
			device.services << Service{
				service_type: service_type
				control_url: resolve_url(base, xml_unescape(tag_content(block, 'controlURL')))
				event_url: resolve_url(base, xml_unescape(tag_content(block, 'eventSubURL')))
				scpd_url: resolve_url(base, xml_unescape(tag_content(block, 'SCPDURL')))
			}
		}
		rest = rest[end + 10..]
	}
	return device
}

pub fn fetch_description(location string) Device {
	response := http.get(location) or { return Device{ location: location } }
	if response.status_code != 200 {
		return Device{ location: location }
	}
	return parse_device_description(location, response.body)
}
