module main

// ui2 HEAD requires a value model for run_vml. The pointer field keeps every
// VML read and event on the same heap state that timers and the scan worker
// mutate, so the UI stays live without a polling bridge.
pub struct AppModel {
	pub mut:
		state &BubbleApp = app_state
}

fn app_state_of(mut m AppModel) &BubbleApp {
	return unsafe { m.state }
}

pub fn (mut m AppModel) rescan() {
	mut s := app_state_of(mut m)
	s.rescan()
}

pub fn (mut m AppModel) toggle_theme() {
	mut s := app_state_of(mut m)
	s.toggle_theme()
}

pub fn (mut m AppModel) start_server() {
	mut s := app_state_of(mut m)
	s.start_server()
}

pub fn (mut m AppModel) import_local(path string) {
	mut s := app_state_of(mut m)
	s.import_local(path)
}

pub fn (mut m AppModel) set_nav(screen string) {
	mut s := app_state_of(mut m)
	s.set_nav(screen)
}

pub fn (mut m AppModel) open_source(id string) {
	mut s := app_state_of(mut m)
	s.open_source(id)
}

pub fn (mut m AppModel) set_filter(kind string) {
	mut s := app_state_of(mut m)
	s.set_filter(kind)
}

pub fn (mut m AppModel) go_up() {
	mut s := app_state_of(mut m)
	s.go_up()
}

pub fn (mut m AppModel) go_home() {
	mut s := app_state_of(mut m)
	s.go_home()
}

pub fn (mut m AppModel) play_all() {
	mut s := app_state_of(mut m)
	s.play_all()
}

pub fn (mut m AppModel) enqueue_all() {
	mut s := app_state_of(mut m)
	s.enqueue_all()
}

pub fn (mut m AppModel) open_current() {
	mut s := app_state_of(mut m)
	s.open_current()
}

pub fn (mut m AppModel) open_item(id string) {
	mut s := app_state_of(mut m)
	s.open_item(id)
}

pub fn (mut m AppModel) enqueue_item(id string) {
	mut s := app_state_of(mut m)
	s.enqueue_item(id)
}

pub fn (mut m AppModel) toggle_star(id string) {
	mut s := app_state_of(mut m)
	s.toggle_star(id)
}

pub fn (mut m AppModel) search_changed(value string) {
	mut s := app_state_of(mut m)
	s.search_changed(value)
}

pub fn (mut m AppModel) play_item(id string) {
	mut s := app_state_of(mut m)
	s.play_item(id)
}

pub fn (mut m AppModel) seek_delta(seconds int) {
	mut s := app_state_of(mut m)
	s.seek_delta(seconds)
}

pub fn (mut m AppModel) previous() {
	mut s := app_state_of(mut m)
	s.previous()
}

pub fn (mut m AppModel) toggle_play() {
	mut s := app_state_of(mut m)
	s.toggle_play()
}

pub fn (mut m AppModel) stop() {
	mut s := app_state_of(mut m)
	s.stop()
}

pub fn (mut m AppModel) next() {
	mut s := app_state_of(mut m)
	s.next()
}

pub fn (mut m AppModel) toggle_shuffle() {
	mut s := app_state_of(mut m)
	s.toggle_shuffle()
}

pub fn (mut m AppModel) toggle_repeat() {
	mut s := app_state_of(mut m)
	s.toggle_repeat()
}

pub fn (mut m AppModel) volume_delta(delta int) {
	mut s := app_state_of(mut m)
	s.volume_delta(delta)
}

pub fn (mut m AppModel) set_volume(value int) {
	mut s := app_state_of(mut m)
	s.set_volume(value)
}

pub fn (mut m AppModel) set_sleep(minutes int) {
	mut s := app_state_of(mut m)
	s.set_sleep(minutes)
}

pub fn (mut m AppModel) set_quality(value string) {
	mut s := app_state_of(mut m)
	s.set_quality(value)
}

pub fn (mut m AppModel) play_queue_index(index int) {
	mut s := app_state_of(mut m)
	s.play_queue_index(index)
}

pub fn (mut m AppModel) clear_queue() {
	mut s := app_state_of(mut m)
	s.clear_queue()
}

pub fn (mut m AppModel) remove_queue_item(index int) {
	mut s := app_state_of(mut m)
	s.remove_queue_item(index)
}

pub fn (mut m AppModel) select_renderer(id string) {
	mut s := app_state_of(mut m)
	s.select_renderer(id)
}

pub fn (mut m AppModel) select_server(id string) {
	mut s := app_state_of(mut m)
	s.select_server(id)
}

pub fn (mut m AppModel) set_theme(name string) {
	mut s := app_state_of(mut m)
	s.set_theme(name)
}

pub fn (mut m AppModel) set_discovery(seconds int) {
	mut s := app_state_of(mut m)
	s.set_discovery(seconds)
}

pub fn (mut m AppModel) toggle_setting(name string) {
	mut s := app_state_of(mut m)
	s.toggle_setting(name)
}

pub fn (mut m AppModel) copy_stream_url() {
	mut s := app_state_of(mut m)
	s.copy_stream_url()
}
