module main

import os
import time

pub struct MediaSource {
	pub mut:
		id      string
		name    string
		kind    string // demo, local, upnp, cloud
		root_id string
		enabled bool = true
		device  string
}

@[heap]
pub struct Library {
	pub mut:
		sources  []MediaSource
		items    map[string]MediaItem
		children map[string][]string
}

pub fn (mut lib Library) add(item MediaItem) {
	lib.items[item.id] = item
	parent := if item.parent_id.len == 0 { 'root' } else { item.parent_id }
	ids := lib.children[parent]
	for existing in ids {
		if existing == item.id {
			return
		}
	}
	lib.children[parent] << item.id
}

pub fn (lib Library) get(id string) ?MediaItem {
	return lib.items[id] or { none }
}

pub fn (lib Library) browse(parent_id string) []MediaItem {
	mut result := []MediaItem{cap: 32}
	for id in lib.children[parent_id] {
		if item := lib.items[id] {
			result << item
		}
	}
	return result
}

pub fn (lib Library) children_of(id string) int {
	return lib.children[id].len
}

pub fn (lib Library) path_to(id string) []MediaItem {
	mut path := []MediaItem{}
	mut cursor := id
	mut guard := 0
	for guard < 32 {
		guard++
		item := lib.items[cursor] or { break }
		path.insert(0, item)
		if item.parent_id.len == 0 || item.parent_id == 'root' || item.parent_id == cursor {
			break
		}
		cursor = item.parent_id
	}
	return path
}

pub fn (lib Library) search(query string) []MediaItem {
	needle := query.trim(' ').to_lower()
	if needle.len == 0 {
		return []MediaItem{}
	}
	mut result := []MediaItem{cap: 64}
	for _, item in lib.items {
		 haystack := '${item.title} ${item.artist} ${item.album} ${item.genre}'.to_lower()
		if haystack.contains(needle) {
			result << item
			if result.len >= 200 {
				break
			}
		}
	}
	return result
}

pub fn (lib Library) flatten(parent_id string, mut out []MediaItem) {
	for id in lib.children[parent_id] {
		if item := lib.items[id] {
			if item.container {
				lib.flatten(item.id, mut out)
			} else {
				out << item
			}
		}
	}
}

fn demo_track(mut lib Library, parent string, index int, title string, artist string, album string, genre string, year int) string {
	id := '${parent}-t${index}'
	lib.add(MediaItem{
		id: id
		parent_id: parent
		title: title
		artist: artist
		album: album
		genre: genre
		kind: kind_music
		uri: 'https://demo.local/music/${artist.replace(' ', '_')}/${title.replace(' ', '_')}.mp3'
		mime: 'audio/mpeg'
		duration: 150 + (index * 17) % 260
		year: year
		track: index
		art_uri: 'demo://art/${album.replace(' ', '_')}'
	})
	return id
}

fn demo_album(mut lib Library, parent string, index int, artist string, title string, genre string, year int, tracks []string) {
	id := '${parent}-a${index}'
	lib.add(MediaItem{
		id: id
		parent_id: parent
		title: title
		artist: artist
		genre: genre
		kind: kind_music
		uri: 'demo://album/${id}'
		container: true
		year: year
		art_uri: 'demo://art/${title.replace(' ', '_')}'
	})
	for ti, name in tracks {
		demo_track(mut lib, id, ti + 1, name, artist, title, genre, year)
	}
}

// demo_library builds a deterministic offline library so the app is usable
// even when no UPnP devices are present (the mock fallback).
pub fn demo_library() Library {
	mut lib := Library{}
	lib.sources = [
		MediaSource{ id: 'demo-music', name: 'Demo Music', kind: 'demo', root_id: 'music' },
		MediaSource{ id: 'demo-video', name: 'Demo Videos', kind: 'demo', root_id: 'video' },
		MediaSource{ id: 'demo-photo', name: 'Demo Photos', kind: 'demo', root_id: 'photo' },
		MediaSource{ id: 'radio', name: 'Internet Radio', kind: 'demo', root_id: 'radio' },
		MediaSource{ id: 'playlists', name: 'Playlists', kind: 'demo', root_id: 'playlists' },
	]

	lib.add(MediaItem{ id: 'music', title: 'Music', kind: kind_folder, container: true, uri: 'demo://music' })
	lib.add(MediaItem{ id: 'video', title: 'Videos', kind: kind_folder, container: true, uri: 'demo://video' })
	lib.add(MediaItem{ id: 'photo', title: 'Photos', kind: kind_folder, container: true, uri: 'demo://photo' })
	lib.add(MediaItem{ id: 'radio', title: 'Internet Radio', kind: kind_folder, container: true, uri: 'demo://radio' })
	lib.add(MediaItem{ id: 'playlists', title: 'Playlists', kind: kind_folder, container: true, uri: 'demo://playlists' })

	artists := [
		['Aurora Fields', 'Nightbloom', 'Songs: First Light, Paper Moons, Slow River, Ember, Glasshouse, Afterglow'],
		['The Quiet Signal', 'Static Garden', 'Songs: Antenna, Blue Static, Low Tide, Copper Wire, Night Shift, Signal Fade'],
		['Mira Sol', 'Warm Horizon', 'Songs: Sunward, Late Summer, Amber, Open Road, Two Coasts, Homeward'],
		['Northbound', 'Cold Light', 'Songs: Frostline, Northern, Icebreak, Whiteout, Aurora, Return'],
	]
	for ai, entry in artists {
		artist := entry[0]
		album := entry[1]
		songs := entry[2].replace('Songs: ', '').split(', ')
		artist_id := 'artist-${ai}'
		lib.add(MediaItem{
			id: artist_id
			parent_id: 'music'
			title: artist
			artist: artist
			kind: kind_music
			uri: 'demo://artist/${ai}'
			container: true
			art_uri: 'demo://art/${artist.replace(' ', '_')}'
		})
		demo_album(mut lib, artist_id, 1, artist, album, ['Indie', 'Ambient'][ai % 2], 2018 + ai, songs)
		second := '${album} (Live)'
		demo_album(mut lib, artist_id, 2, artist, second, ['Live', 'Indie'][ai % 2], 2021 + ai, [songs[0], songs[2], songs[4], songs[1]])
	}

	videos := [
		['Coastal Drive', 'Travel', '742'],
		['Kitchen Session', 'Music', '318'],
		['City at Night', 'Travel', '525'],
		['Workshop: Woodworking', 'How-to', '1120'],
	]
	vid_folders := ['Travel', 'Music', 'How-to']
	for fi, folder in vid_folders {
		fid := 'video-${fi}'
		lib.add(MediaItem{
			id: fid
			parent_id: 'video'
			title: folder
			kind: kind_folder
			container: true
			uri: 'demo://video/${folder.replace(' ', '_')}'
		})
	}
	for vi, entry in videos {
		duration := entry[2].int()
		lib.add(MediaItem{
			id: 'video-${vi}'
			parent_id: 'video-${vid_folders.index(entry[1])}'
			title: entry[0]
			genre: entry[1]
			kind: kind_video
			uri: 'https://demo.local/video/${vi}.mp4'
			mime: 'video/mp4'
			duration: duration
			art_uri: 'demo://thumb/video-${vi}'
		})
	}

	photo_albums := [['Summer 2025', 'Holiday'], ['Family', 'People'], ['Sketches', 'Art']]
	for pi, entry in photo_albums {
		aid := 'photoalbum-${pi}'
		lib.add(MediaItem{
			id: aid
			parent_id: 'photo'
			title: entry[0]
			genre: entry[1]
			kind: kind_folder
			container: true
			uri: 'demo://photos/${pi}'
		})
		for j in 0 .. 6 {
			lib.add(MediaItem{
				id: '${aid}-p${j}'
				parent_id: aid
				title: '${entry[0]} ${j + 1}'
				genre: entry[1]
				kind: kind_photo
				uri: 'demo://photos/${pi}/${j}.jpg'
				mime: 'image/jpeg'
				art_uri: 'demo://thumb/${aid}-p${j}'
			})
		}
	}

	stations := [
		['BBC Radio 2', 'https://stream.example/radio2.mp3', 'Music'],
		['Jazz24', 'https://stream.example/jazz24.mp3', 'Jazz'],
		['Classic FM', 'https://stream.example/classicfm.mp3', 'Classical'],
		['SomaFM Groove Salad', 'https://stream.example/groovesalad.mp3', 'Ambient'],
	]
	for ri, entry in stations {
		lib.add(MediaItem{
			id: 'radio-${ri}'
			parent_id: 'radio'
			title: entry[0]
			genre: entry[2]
			kind: kind_radio
			uri: entry[1]
			mime: 'audio/mpeg'
		})
	}

	playlist_names := ['Favourites', 'Road Trip', 'Quiet Evenings']
	for pi, name in playlist_names {
		pid := 'playlist-${pi}'
		lib.add(MediaItem{
			id: pid
			parent_id: 'playlists'
			title: name
			kind: kind_playlist
			container: true
			uri: 'demo://playlist/${pi}'
		})
		for ti in 1 .. 5 {
			lib.children[pid] << 'artist-0-a1-t${ti}'
		}
	}
	return lib
}

fn media_kind(path string) string {
	name := path.to_lower()
	if name.ends_with('.mp3') || name.ends_with('.flac') || name.ends_with('.wav') || name.ends_with('.m4a') || name.ends_with('.ogg') || name.ends_with('.aac') || name.ends_with('.opus') {
		return kind_music
	}
	if name.ends_with('.mp4') || name.ends_with('.mkv') || name.ends_with('.avi') || name.ends_with('.mov') || name.ends_with('.webm') || name.ends_with('.m4v') {
		return kind_video
	}
	if name.ends_with('.jpg') || name.ends_with('.jpeg') || name.ends_with('.png') || name.ends_with('.gif') || name.ends_with('.webp') || name.ends_with('.heic') {
		return kind_photo
	}
	return ''
}

pub fn scan_local(mut lib Library, root string, max_files int) int {
	if !os.is_dir(root) {
		return 0
	}
	mut count := 0
	mut stack := [root]
	mut guard := 0
	for stack.len > 0 && guard < 5000 && count < max_files {
		guard++
		dir := stack.pop()
		entries := os.ls(dir) or { continue }
		for entry in entries {
			full := os.join_path(dir, entry)
			if os.is_dir(full) {
				stack << full
				continue
			}
			kind := media_kind(full)
			if kind.len == 0 {
				continue
			}
			clean := os.file_name(full)
			id := 'local-${count}'
			lib.add(MediaItem{
				id: id
				parent_id: 'local'
				title: clean
				kind: kind
				uri: full
				mime: match kind {
					kind_music { 'audio/mpeg' }
					kind_video { 'video/mp4' }
					else { 'image/jpeg' }
				}
				size: os.file_size(full)
			})
			count++
		}
	}
	return count
}

pub fn new_local_source(mut lib Library, path string) {
	mut exists := false
	for source in lib.sources {
		if source.id == 'local' {
			exists = true
		}
	}
	if !exists {
		lib.sources << MediaSource{ id: 'local', name: 'Local media: ' + path, kind: 'local', root_id: 'local' }
		lib.add(MediaItem{ id: 'local', title: 'Local media', kind: kind_folder, container: true, uri: path })
	}
	scan_local(mut lib, path, 2000)
}

pub fn format_bytes(bytes i64) string {
	if bytes < 1024 {
		return '${bytes} B'
	}
	if bytes < 1024 * 1024 {
		return '${bytes / 1024} KB'
	}
	return '${bytes / (1024 * 1024)} MB'
}

pub fn format_clock(seconds int) string {
	s := if seconds < 0 { 0 } else { seconds }
	return '${s / 60}:${s % 60:02d}'
}

pub fn timestamp_now() i64 {
	return time.now().unix()
}
