module main

// Domain model for a cross-platform UPnP/DLNA controller.
// Kept deliberately dependency-free so it compiles on every ui2 backend.

pub const (
	kind_folder = 'folder'
	kind_music  = 'music'
	kind_video  = 'video'
	kind_photo  = 'photo'
	kind_radio  = 'radio'
	kind_playlist = 'playlist'

	role_server   = 'server'
	role_renderer = 'renderer'

	state_stopped = 'stopped'
	state_playing = 'playing'
	state_paused  = 'paused'
	state_transitioning = 'transitioning'
)

pub struct Service {
	pub mut:
		service_type string
		control_url  string
		event_url    string
		scpd_url     string
}

pub struct Device {
	pub mut:
		udn        string
		name       string
		role       string
		location   string
		host       string
		port       int
		model      string
		manufacturer string
		icon_url   string
		services   []Service
		online     bool
		selected   bool
}

pub fn (d Device) service(prefix string) ?Service {
	for s in d.services {
		if s.service_type.contains(prefix) {
			return s
		}
	}
	return none
}

pub struct MediaItem {
	pub mut:
		id        string
		parent_id string
		title     string
		artist    string
		album     string
		genre     string
		kind      string
		uri       string
		art_uri   string
		mime      string
		duration  int // seconds
		size      i64
		year      int
		track     int
		starred   bool
		container bool
}

pub fn (m MediaItem) display_title() string {
	if m.title.len > 0 {
		return m.title
	}
	return m.id
}

pub fn (m MediaItem) subtitle() string {
	mut parts := []string{}
	if m.artist.len > 0 {
		parts << m.artist
	}
	if m.album.len > 0 && m.album != m.artist {
		parts << m.album
	}
	if parts.len == 0 && m.genre.len > 0 {
		parts << m.genre
	}
	if m.container {
		parts << 'folder'
	}
	return parts.join(' — ')
}

pub fn (m MediaItem) duration_text() string {
	if m.duration <= 0 {
		return ''
	}
	minutes := m.duration / 60
	seconds := m.duration % 60
	return '${minutes}:${seconds:02d}'
}

pub struct QueueEntry {
	pub mut:
		item       MediaItem
		renderer   string
		played     bool
		added_from string
}

pub struct PlaybackState {
	pub mut:
		state         string = state_stopped
		renderer      string
		transport     string
		volume        int
		position      int
		duration      int
		shuffle       bool
		repeat_one    bool
		repeat_all    bool
		crossfade     int
		sleep_minutes int
		sleep_left    int
		current_index int
}

pub struct Settings {
	pub mut:
		dark_theme        bool
		accent            string
		auto_discover     bool
		discovery_seconds int
		renderer_mode     bool
		server_mode       bool
		mock_fallback     bool
		transcode         bool
		theme_name        string
		language          string
}

pub fn default_settings() Settings {
	return Settings{
		dark_theme: false
		accent: '#2563EB'
		auto_discover: true
		discovery_seconds: 3
		renderer_mode: false
		server_mode: false
		mock_fallback: true
		transcode: false
		theme_name: 'system'
		language: 'en'
	}
}
