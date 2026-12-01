module main

import rand

pub struct PlayerQueue {
	pub mut:
		items          []QueueEntry
		current        int
		shuffle        bool
		repeat_all     bool
		repeat_one     bool
		history        []int
		sleep_minutes  int
		sleep_deadline i64
}

pub fn new_queue() PlayerQueue {
	return PlayerQueue{ current: -1 }
}

pub fn (mut q PlayerQueue) clear() {
	q.items.clear()
	q.current = -1
	q.history.clear()
}

pub fn (mut q PlayerQueue) len() int {
	return q.items.len
}

pub fn (mut q PlayerQueue) add(item MediaItem, renderer string, from string) {
	q.items << QueueEntry{ item: item, renderer: renderer, added_from: from }
	if q.current < 0 {
		q.current = 0
	}
}

pub fn (mut q PlayerQueue) add_all(items []MediaItem, renderer string, from string) {
	for item in items {
		if !item.container && item.kind != kind_folder {
			q.add(item, renderer, from)
		}
	}
}

pub fn (mut q PlayerQueue) insert_at(index int, item MediaItem, renderer string) {
	if index < 0 || index > q.items.len {
		return
	}
	q.items.insert(index, QueueEntry{ item: item, renderer: renderer })
	if q.current < 0 {
		q.current = 0
	}
}

pub fn (mut q PlayerQueue) remove(index int) {
	if index < 0 || index >= q.items.len {
		return
	}
	q.items.delete(index)
	if q.items.len == 0 {
		q.current = -1
	} else if q.current >= q.items.len {
		q.current = q.items.len - 1
	}
}

pub fn (mut q PlayerQueue) move(from int, to int) {
	if from < 0 || from >= q.items.len || to < 0 || to >= q.items.len || from == to {
		return
	}
	entry := q.items[from]
	q.items.delete(from)
	q.items.insert(to, entry)
	if q.current == from {
		q.current = to
	}
}

pub fn (mut q PlayerQueue) current_item() ?MediaItem {
	if q.current >= 0 && q.current < q.items.len {
		return q.items[q.current].item
	}
	return none
}

pub fn (mut q PlayerQueue) play_at(index int) bool {
	if index < 0 || index >= q.items.len {
		return false
	}
	if q.current >= 0 {
		q.history << q.current
		if q.history.len > 100 {
			q.history.delete(0)
		}
	}
	q.current = index
	return true
}

fn random_index(len int, except int) int {
	if len <= 1 {
		return 0
	}
	for _ in 0 .. 16 {
		candidate := rand.intn(len) or { 0 }
		if candidate != except {
			return candidate
		}
	}
	return (except + 1) % len
}

pub fn (mut q PlayerQueue) next(auto bool) bool {
	if q.items.len == 0 {
		return false
	}
	if auto && q.repeat_one && q.current >= 0 {
		return q.play_at(q.current)
	}
	if q.shuffle {
		return q.play_at(random_index(q.items.len, q.current))
	}
	if q.current + 1 < q.items.len {
		return q.play_at(q.current + 1)
	}
	if q.repeat_all {
		return q.play_at(0)
	}
	return false
}

pub fn (mut q PlayerQueue) previous() bool {
	if q.items.len == 0 {
		return false
	}
	if q.history.len > 0 {
		last := q.history.pop()
		q.current = last
		return true
	}
	if q.current > 0 {
		return q.play_at(q.current - 1)
	}
	return q.play_at(q.items.len - 1)
}

pub fn (mut q PlayerQueue) set_sleep(minutes int) {
	q.sleep_minutes = minutes
	q.sleep_deadline = if minutes > 0 { timestamp_now() + i64(minutes) * 60 } else { 0 }
}

pub fn (q PlayerQueue) sleep_remaining() int {
	if q.sleep_deadline == 0 {
		return 0
	}
	left := q.sleep_deadline - timestamp_now()
	if left <= 0 {
		return 0
	}
	return int(left / 60) + 1
}

pub fn (q PlayerQueue) summary() string {
	if q.items.len == 0 {
		return 'Queue is empty'
	}
	current := if q.current >= 0 { q.current + 1 } else { 0 }
	mut flags := []string{}
	if q.shuffle {
		flags << 'shuffle'
	}
	if q.repeat_all {
		flags << 'repeat'
	}
	if q.repeat_one {
		flags << 'repeat one'
	}
	suffix := if flags.len > 0 { ' · ' + flags.join(', ') } else { '' }
	return '${current}/${q.items.len}${suffix}'
}
