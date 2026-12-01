module main

import os

// open_external hands a URI to the platform's default media player.
// No native codec dependency, so the same source builds on every ui2 backend.
pub fn open_external(uri string) bool {
	if uri.len == 0 {
		return false
	}
	$if windows {
		return os.exec(['cmd', '/c', 'start', '', uri]).exit_code == 0
	} $else $if macos {
		return os.exec(['open', uri]).exit_code == 0
	} $else {
		return os.exec(['xdg-open', uri]).exit_code == 0
	}
}

pub fn open_local_file(path string) bool {
	if !os.exists(path) {
		return false
	}
	return open_external(path)
}
