"""Shuffle with fewer repeats: songs heard lately come later, and an artist
doesn't follow itself unless there's nobody else left."""
import collections
import heapq
import random
import time

import hum_core

LATELY = 14 * 24 * 60 * 60  # how long a play counts as recent


def last_heard(library, since):
    """When each song was last played, for plays after a moment."""
    return dict(library.db.execute(
        "SELECT track_id, MAX(played_at) FROM history WHERE played_at > ? GROUP BY track_id",
        (int(since),),
    ).fetchall())


def fewer_repeats(tracks, heard, after=None, now=None, rng=random):
    """A new order for tracks. heard says when songs were played, after is the song
    that plays before them."""
    now = now or time.time()

    def turn(track):
        # A song from an hour ago waits near the end, one from last week hardly.
        ago = max(0, now - heard.get(track["id"], 0))
        return rng.random() + max(0.0, 1 - ago / LATELY) * 1.5

    waiting = collections.defaultdict(collections.deque)
    for when, place in sorted((turn(t), i) for i, t in enumerate(tracks)):
        waiting[artist(tracks[place])].append((when, place))
    order, last = [], artist(after) if after else None
    # Artists by whose song is due first, and by who has the most songs left.
    due = [(songs[0], name) for name, songs in waiting.items()]
    most = [(-len(songs), name) for name, songs in waiting.items()]
    heapq.heapify(due)
    heapq.heapify(most)
    while due:
        while -most[0][0] != len(waiting[most[0][1]]):
            heapq.heappop(most)  # out of date
        count, name = most[0]
        if name == last or -count <= (len(tracks) - len(order)) // 2:
            first = heapq.heappop(due)
            if first[1] == last and due:
                first = heapq.heapreplace(due, first)
            name = first[1]
        else:  # or this artist's songs would end up in a row later
            due.remove((waiting[name][0], name))
            heapq.heapify(due)
        songs = waiting[name]
        order.append(tracks[songs.popleft()[1]])
        if songs:
            heapq.heappush(due, (songs[0], name))
            heapq.heappush(most, (-len(songs), name))
        last = name
    return order


def artist(track):
    return hum_core.first_artist(track["artist"]).casefold()
