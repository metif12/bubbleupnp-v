module main

import net.http
import time

fn soap_escape(value string) string {
	return value.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;').replace('"', '&quot;').replace("'", '&apos;')
}

pub fn soap_call(device Device, service_prefix string, action string, args map[string]string) !string {
	service := device.service(service_prefix) or { return error('service ${service_prefix} not found') }
	if service.control_url.len == 0 {
		return error('empty control URL')
	}
	mut body := ''
	body += '<?xml version="1.0" encoding="utf-8"?>'
	body += '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
	body += '<s:Body><u:${action} xmlns:u="${service.service_type}">'
	for key, value in args {
		body += '<${key}>${soap_escape(value)}</${key}>'
	}
	body += '</u:${action}></s:Body></s:Envelope>'

	mut header := http.Header{}
	header.add_custom('Content-Type', 'text/xml; charset="utf-8"') or {}
	header.add_custom('SOAPACTION', '"${service.service_type}#${action}"') or {}
	response := http.fetch(
		method: .post
		url: service.control_url
		data: body
		header: header
		read_timeout: 8 * time.second
		write_timeout: 8 * time.second
		max_retries: 1
	) or { return error(err.msg()) }
	return response.body
}

pub fn soap_fault(response string) string {
	fault := tag_content(response, 'faultstring')
	if fault.len > 0 {
		return xml_unescape(fault)
	}
	return ''
}

fn arg(response string, name string) string {
	open := '<' + name + '>'
	start := response.index(open) or {
		start2 := response.index(open + ' ') or { return '' }
		start2
	}
	gt := index_from(response, '>', start) or { return '' }
	close := index_from(response, '</' + name + '>', gt) or { return '' }
	return xml_unescape(response[gt + 1..close].trim(' \r\n\t'))
}

pub fn parse_clock(value string) int {
	parts := value.trim(' \r\n\t').split(':')
	mut total := 0
	for part in parts {
		total = total * 60 + part.trim_left('0').int()
	}
	return total
}

pub fn attr_value(block string, name string) string {
	needle := name + '="'
	start := block.index(needle) or {
		start2 := block.index(name + "='") or { return '' }
		q := index_from(block, "'", start2 + name.len + 1) or { return '' }
		return block[start2 + name.len + 2..q]
	}
	quote_start := start + needle.len
	end := index_from(block, '"', quote_start) or { return '' }
	return xml_unescape(block[quote_start..end])
}

fn media_kind_from(class string, mime string) string {
	c := (class + ' ' + mime).to_lower()
	if c.contains('audio') || c.contains('music') || c.contains('track') {
		return kind_music
	}
	if c.contains('video') || c.contains('movie') || c.contains('episode') {
		return kind_video
	}
	if c.contains('image') || c.contains('photo') {
		return kind_photo
	}
	if c.contains('playlist') || c.contains('container') || c.contains('folder') {
		return kind_folder
	}
	return kind_music
}

pub fn parse_didl(xml string, parent_id string, device_udn string) []MediaItem {
	mut items := []MediaItem{cap: 32}
	mut rest := xml
	mut guard := 0
	for guard < 1000 {
		guard++
		item_at := rest.index('<item') or { -1 }
		container_at := rest.index('<container') or { -1 }
		if item_at < 0 && container_at < 0 {
			break
		}
		mut start := item_at
		if container_at >= 0 && (item_at < 0 || container_at < item_at) {
			start = container_at
		}
		is_container := start == container_at
		closing := if is_container { '</container>' } else { '</item>' }
		end := index_from(rest, closing, start) or { break }
		block := rest[start..end + closing.len]
		gt := block.index('>') or { break }
		open_tag := block[..gt]
		mut id := attr_value(open_tag, 'id')
		if id.len == 0 {
			id = '${device_udn}-${guard}'
		}
		class := tag_content(block, 'upnp:class')
		mut title := xml_unescape(attr_value(open_tag, 'title'))
		if title.len == 0 {
			title = tag_content(block, 'dc:title')
		}
		if title.len == 0 {
			title = tag_content(block, 'title')
		}
		res_idx := block.index('<res') or { -1 }
		mut uri := ''
		mut mime := ''
		mut size := i64(0)
		mut duration_text := ''
		if res_idx >= 0 {
			res_gt := index_from(block, '>', res_idx) or { res_idx }
			res_tag := block[res_idx..res_gt]
			uri = attr_value(res_tag, 'url')
			protocol := attr_value(res_tag, 'protocolInfo')
			parts := protocol.split(':')
			if parts.len >= 3 {
				mime = parts[2]
			} else if parts.len >= 4 {
				mime = parts[3]
			}
			size = attr_value(res_tag, 'size').i64()
			duration_text = attr_value(res_tag, 'duration')
			// DIDL-Lite 1.0 puts the URI in the url attribute; DIDL 2.0 puts
			// it in the element text and may put the duration there instead.
			content := tag_content(block, 'res')
			if content.starts_with('http://') || content.starts_with('https://') || content.starts_with('file:') || content.starts_with('rtsp:') {
				if uri.len == 0 {
					uri = content
				}
			} else if content.contains(':') && duration_text.len == 0 {
				duration_text = content
			}
		}
		kind := media_kind_from(class, mime)
		items << MediaItem{
			id: id
			parent_id: attr_value(open_tag, 'parentID')
			title: title
			artist: tag_content(block, 'dc:creator')
			album: tag_content(block, 'upnp:album')
			genre: tag_content(block, 'upnp:genre')
			kind: if is_container && kind != kind_music && kind != kind_video && kind != kind_photo { kind_folder } else { kind }
			uri: uri
			mime: mime
			duration: parse_clock(duration_text)
			size: size
			track: tag_content(block, 'upnp:originalTrackNumber').int()
			year: tag_content(block, 'dc:date').int()
			art_uri: xml_unescape(tag_content(block, 'upnp:albumArtURI'))
			container: is_container
		}
		rest = rest[end + closing.len..]
	}
	if parent_id.len > 0 {
		for i in 0 .. items.len {
			if items[i].parent_id.len == 0 {
				items[i].parent_id = parent_id
			}
		}
	}
	return items
}

pub struct BrowseResult {
	pub mut:
		items       []MediaItem
		total       int
		didl        string
		error       string
	}

pub fn browse(device Device, object_id string, start_index int, count int) BrowseResult {
	if !device.online {
		return BrowseResult{ error: 'device offline' }
	}
	args := {
		'ObjectID': object_id
		'BrowseFlag': 'BrowseDirectChildren'
		'Filter': '*'
		'StartingIndex': start_index.str()
		'RequestedCount': count.str()
		'SortCriteria': ''
	}
	response := soap_call(device, 'ContentDirectory', 'Browse', args) or {
		return BrowseResult{ error: err.msg() }
	}
	fault := soap_fault(response)
	if fault.len > 0 {
		return BrowseResult{ error: fault }
	}
	result := arg(response, 'Result')
	number := arg(response, 'TotalMatches')
	mut items := []MediaItem{}
	if result.len > 0 {
		items = parse_didl(result, object_id, device.udn)
	}
	return BrowseResult{ items: items, total: number.int(), didl: result }
}

pub struct TransportInfo {
	pub mut:
		state    string
		status   string
		speed    string
		uri      string
		position string
		duration string
		volume   int = -1
	}

pub fn transport_info(device Device) TransportInfo {
	mut info := TransportInfo{}
	response := soap_call(device, 'AVTransport', 'GetTransportInfo', map[string]string{}) or { return info }
	info.state = arg(response, 'CurrentTransportState')
	info.status = arg(response, 'CurrentTransportStatus')
	info.speed = arg(response, 'CurrentSpeed')
	pos := soap_call(device, 'AVTransport', 'GetPositionInfo', map[string]string{}) or { return info }
	info.uri = arg(pos, 'TrackURI')
	info.position = arg(pos, 'RelTime')
	info.duration = arg(pos, 'TrackDuration')
	vol := soap_call(device, 'RenderingControl', 'GetVolume', {
		'InstanceID': '0'
		'Channel': 'Master'
	}) or { return info }
	vol_text := arg(vol, 'CurrentVolume')
	if vol_text.len > 0 {
		info.volume = vol_text.int()
	}
	return info
}

pub fn avtransport(device Device, action string, args map[string]string) !string {
	mut full := { 'InstanceID': '0' }
	for key, value in args {
		full[key] = value
	}
	return soap_call(device, 'AVTransport', action, full)
}

pub fn play(device Device) !string {
	return avtransport(device, 'Play', { 'Speed': '1' })
}

pub fn pause(device Device) !string {
	return avtransport(device, 'Pause', map[string]string{})
}

pub fn stop(device Device) !string {
	return avtransport(device, 'Stop', map[string]string{})
}

pub fn next_track(device Device) !string {
	return avtransport(device, 'Next', map[string]string{})
}

pub fn previous_track(device Device) !string {
	return avtransport(device, 'Previous', map[string]string{})
}

pub fn set_uri(device Device, uri string, metadata string) !string {
	return avtransport(device, 'SetAVTransportURI', {
		'CurrentURI': uri
		'CurrentURIMetaData': metadata
	})
}

pub fn add_uri_to_queue(device Device, uri string, metadata string) !string {
	return avtransport(device, 'AddURIToQueue', {
		'EnqueuedURI': uri
		'EnqueuedURIMetaData': metadata
		'DesiredFirstTrackNumberEnqueued': '0'
		'EnqueueAsNext': '0'
	})
}

pub fn seek(device Device, seconds int) !string {
	hours := seconds / 3600
	minutes := (seconds % 3600) / 60
	secs := seconds % 60
	return avtransport(device, 'Seek', {
		'Unit': 'REL_TIME'
		'Target': '${hours}:${minutes:02d}:${secs:02d}'
	})
}

pub fn set_volume(device Device, volume int) !string {
	return soap_call(device, 'RenderingControl', 'SetVolume', {
		'InstanceID': '0'
		'Channel': 'Master'
		'DesiredVolume': volume.str()
	})
}

pub fn didl_metadata(item MediaItem) string {
	class := match item.kind {
		kind_video { 'object.item.videoItem.movie' }
		kind_photo { 'object.item.imageItem.photo' }
		else { 'object.item.audioItem.musicTrack' }
	}
	title := soap_escape(item.display_title())
	artist := soap_escape(item.artist)
	album := soap_escape(item.album)
	uri := soap_escape(item.uri)
	return '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" ' +
		'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/">' +
		'<item id="${soap_escape(item.id)}" parentID="${soap_escape(item.parent_id)}" restricted="1">' +
		'<dc:title>${title}</dc:title><dc:creator>${artist}</dc:creator><upnp:album>${album}</upnp:album>' +
		'<upnp:class>${class}</upnp:class><res protocolInfo="http-get:*:${soap_escape(item.mime)}:DLNA.ORG_OP=01">${uri}</res>' +
		'</item></DIDL-Lite>'
}
